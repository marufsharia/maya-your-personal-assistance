/// R4: High-Performance Storage Layer
///
/// SQLite-backed clipboard history using rusqlite (bundled).
/// Exposes insert / query / clear operations used by the FFI layer.
use rusqlite::{params, Connection, Result as SqlResult};
use std::path::PathBuf;
use std::sync::Mutex;

use once_cell::sync::Lazy;

use super::models::ClipboardItem;

// ── Schema ────────────────────────────────────────────────────────────────────

const SCHEMA: &str = "
CREATE TABLE IF NOT EXISTS clipboard_history (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    content       TEXT    NOT NULL,
    content_type  TEXT    NOT NULL DEFAULT 'text',
    category      TEXT    NOT NULL DEFAULT 'Personal',
    is_sensitive  INTEGER NOT NULL DEFAULT 0,
    char_count    INTEGER NOT NULL DEFAULT 0,
    source        TEXT    NOT NULL DEFAULT 'system',
    timestamp_ms  INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_timestamp ON clipboard_history (timestamp_ms DESC);
CREATE INDEX IF NOT EXISTS idx_content_type ON clipboard_history (content_type);
CREATE INDEX IF NOT EXISTS idx_category ON clipboard_history (category);
";

// ── Database wrapper ──────────────────────────────────────────────────────────

pub struct Database {
    conn: Mutex<Connection>,
}

impl Database {
    /// Open (or create) the database at `path`.
    pub fn open(path: &PathBuf) -> SqlResult<Self> {
        let conn = Connection::open(path)?;
        // Performance pragmas
        conn.execute_batch("PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;")?;
        conn.execute_batch(SCHEMA)?;
        Ok(Self { conn: Mutex::new(conn) })
    }

    /// Open an in-memory database (useful for tests).
    pub fn open_in_memory() -> SqlResult<Self> {
        let conn = Connection::open_in_memory()?;
        conn.execute_batch(SCHEMA)?;
        Ok(Self { conn: Mutex::new(conn) })
    }

    /// Insert a clipboard item. Returns the new row id.
    pub fn insert(&self, item: &ClipboardItem) -> SqlResult<i64> {
        let conn = self.conn.lock().unwrap();
        conn.execute(
            "INSERT INTO clipboard_history
             (content, content_type, category, is_sensitive, char_count, source, timestamp_ms)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)",
            params![
                item.content,
                item.content_type,
                item.category,
                item.is_sensitive as i32,
                item.char_count as i64,
                item.source,
                item.timestamp_ms,
            ],
        )?;
        Ok(conn.last_insert_rowid())
    }

    /// Query the most recent `limit` items, optionally filtered by a search term.
    pub fn query(&self, limit: usize, search: Option<&str>) -> SqlResult<Vec<ClipboardItem>> {
        let conn = self.conn.lock().unwrap();
        let rows = if let Some(term) = search {
            let pattern = format!("%{}%", term);
            let mut stmt = conn.prepare(
                "SELECT id, content, content_type, category, is_sensitive, char_count, source, timestamp_ms
                 FROM clipboard_history
                 WHERE content LIKE ?1
                 ORDER BY timestamp_ms DESC
                 LIMIT ?2",
            )?;
            let result = stmt.query_map(params![pattern, limit as i64], row_to_item)?
                .collect::<SqlResult<Vec<_>>>()?;
            result
        } else {
            let mut stmt = conn.prepare(
                "SELECT id, content, content_type, category, is_sensitive, char_count, source, timestamp_ms
                 FROM clipboard_history
                 ORDER BY timestamp_ms DESC
                 LIMIT ?1",
            )?;
            let result = stmt.query_map(params![limit as i64], row_to_item)?
                .collect::<SqlResult<Vec<_>>>()?;
            result
        };
        Ok(rows)
    }

    /// Delete all rows from the history table.
    pub fn clear(&self) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        conn.execute("DELETE FROM clipboard_history", [])
    }

    /// Total number of stored items.
    pub fn count(&self) -> SqlResult<i64> {
        let conn = self.conn.lock().unwrap();
        conn.query_row("SELECT COUNT(*) FROM clipboard_history", [], |r| r.get(0))
    }
}

fn row_to_item(row: &rusqlite::Row<'_>) -> SqlResult<ClipboardItem> {
    Ok(ClipboardItem {
        id: row.get(0)?,
        content: row.get(1)?,
        content_type: row.get(2)?,
        category: row.get(3)?,
        is_sensitive: row.get::<_, i32>(4)? != 0,
        char_count: row.get::<_, i64>(5)? as usize,
        source: row.get(6)?,
        timestamp_ms: row.get(7)?,
    })
}

// ── Global singleton ──────────────────────────────────────────────────────────

static GLOBAL_DB: Lazy<Mutex<Option<Database>>> = Lazy::new(|| Mutex::new(None));

/// Initialise the global database at the given path.
/// Must be called before any other `db_*` functions.
pub fn db_init(path: &PathBuf) -> SqlResult<()> {
    let db = Database::open(path)?;
    *GLOBAL_DB.lock().unwrap() = Some(db);
    Ok(())
}

/// Initialise the global database in memory (for tests / fallback).
pub fn db_init_memory() -> SqlResult<()> {
    let db = Database::open_in_memory()?;
    *GLOBAL_DB.lock().unwrap() = Some(db);
    Ok(())
}

pub fn with_db<F, T>(f: F) -> Option<T>
where
    F: FnOnce(&Database) -> T,
{
    let guard = GLOBAL_DB.lock().unwrap();
    guard.as_ref().map(f)
}

// ── Tests ─────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn ts() -> i64 {
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_millis() as i64
    }

    fn make_item(content: &str) -> ClipboardItem {
        ClipboardItem {
            id: 0,
            content: content.to_string(),
            content_type: "text".to_string(),
            category: "Personal".to_string(),
            is_sensitive: false,
            char_count: content.len(),
            source: "test".to_string(),
            timestamp_ms: ts(),
        }
    }

    #[test]
    fn test_insert_and_query() {
        let db = Database::open_in_memory().unwrap();
        db.insert(&make_item("hello world")).unwrap();
        db.insert(&make_item("foo bar")).unwrap();

        let rows = db.query(10, None).unwrap();
        assert_eq!(rows.len(), 2);
    }

    #[test]
    fn test_search() {
        let db = Database::open_in_memory().unwrap();
        db.insert(&make_item("hello world")).unwrap();
        db.insert(&make_item("foo bar")).unwrap();

        let rows = db.query(10, Some("hello")).unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].content, "hello world");
    }

    #[test]
    fn test_clear() {
        let db = Database::open_in_memory().unwrap();
        db.insert(&make_item("a")).unwrap();
        db.insert(&make_item("b")).unwrap();
        db.clear().unwrap();
        assert_eq!(db.count().unwrap(), 0);
    }

    #[test]
    fn test_limit() {
        let db = Database::open_in_memory().unwrap();
        for i in 0..20 {
            db.insert(&make_item(&format!("item {}", i))).unwrap();
        }
        let rows = db.query(5, None).unwrap();
        assert_eq!(rows.len(), 5);
    }
}
