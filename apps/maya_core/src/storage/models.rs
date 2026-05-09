/// Storage models for clipboard history.
#[derive(Debug, Clone)]
pub struct ClipboardItem {
    pub id: i64,
    pub content: String,
    pub content_type: String,
    pub category: String,
    pub is_sensitive: bool,
    pub char_count: usize,
    pub source: String,
    pub timestamp_ms: i64,
}
