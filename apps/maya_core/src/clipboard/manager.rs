/// ClipboardManager coordinates the listener and storage layers.
/// It bridges new clipboard events from the in-memory monitor into SQLite.
use crate::clipboard::listener::GLOBAL_MONITOR;
use crate::storage::db::with_db;
use crate::storage::models::ClipboardItem;

pub struct ClipboardManager;

impl ClipboardManager {
    /// Flush all in-memory history entries into the SQLite database.
    /// Useful for persisting the buffer on app suspend/close.
    pub fn flush_to_db() {
        let entries = GLOBAL_MONITOR.get_history(500);
        for entry in entries {
            let item = ClipboardItem {
                id: 0,
                content: entry.content.clone(),
                content_type: entry.content_type.clone(),
                category: entry.category.clone(),
                is_sensitive: entry.is_sensitive,
                char_count: entry.char_count,
                source: entry.source.clone(),
                timestamp_ms: entry.timestamp_ms as i64,
            };
            with_db(|db| { let _ = db.insert(&item); });
        }
    }
}
