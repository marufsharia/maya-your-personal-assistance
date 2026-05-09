/// R3: Clipboard Processing Engine
///
/// Detects content type (URL, email, phone, code, text), normalises raw
/// clipboard text, and attaches metadata (category, sensitivity flag).
use regex_lite::Regex;
use once_cell::sync::Lazy;

// ── Compiled patterns (compiled once) ────────────────────────────────────────

static RE_URL: Lazy<Regex> = Lazy::new(|| {
    Regex::new(r"(?i)^(https?://|ftp://|www\.)\S+").unwrap()
});

static RE_EMAIL: Lazy<Regex> = Lazy::new(|| {
    Regex::new(r"(?i)^[\w\-.+]+@[\w\-.]+\.[A-Za-z]{2,}$").unwrap()
});

static RE_PHONE: Lazy<Regex> = Lazy::new(|| {
    Regex::new(r"^\+?[\d\s\-().]{7,20}$").unwrap()
});

static RE_CODE: Lazy<Regex> = Lazy::new(|| {
    Regex::new(
        r"(?i)(class\s+\w+|function\s+\w+|\bfn\s+\w+|\bpub\s+fn\b|=>|\bimport\s+|\bconst\s+|\blet\s+|\bvar\s+|\bdef\s+\w+|SELECT\s+\*|<\/?\w+>|\{[\s\S]*\})"
    ).unwrap()
});

static RE_SENSITIVE: Lazy<Vec<Regex>> = Lazy::new(|| {
    vec![
        Regex::new(r"\b\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4}\b").unwrap(), // credit card
        Regex::new(r"\b\d{6}\b").unwrap(),                                        // OTP
        Regex::new(r"(?i)(password|otp|cvv|secret|token|api[_\-]?key|auth|bearer|private[_\-]?key)").unwrap(),
        Regex::new(r"[A-Za-z0-9+/]{32,}={0,2}").unwrap(),                        // base64 secret
    ]
});

// ── Public types ──────────────────────────────────────────────────────────────

#[derive(Debug, Clone)]
pub struct EntryMetadata {
    pub content_type: String,
    pub category: String,
    pub is_sensitive: bool,
}

// ── Public API ────────────────────────────────────────────────────────────────

/// Detect the content type of a clipboard string.
pub fn detect_type(text: &str) -> &'static str {
    let t = text.trim();
    if RE_URL.is_match(t) {
        return "url";
    }
    if RE_EMAIL.is_match(t) {
        return "email";
    }
    if RE_PHONE.is_match(t) {
        return "phone";
    }
    if RE_CODE.is_match(t) {
        return "code";
    }
    "text"
}

/// Normalise clipboard text: trim, collapse internal whitespace runs.
pub fn normalize_text(text: &str) -> String {
    // Trim leading/trailing whitespace
    let trimmed = text.trim();
    // Collapse runs of spaces/tabs (but preserve newlines for code)
    let mut result = String::with_capacity(trimmed.len());
    let mut prev_space = false;
    for ch in trimmed.chars() {
        if ch == ' ' || ch == '\t' {
            if !prev_space {
                result.push(' ');
            }
            prev_space = true;
        } else {
            prev_space = false;
            result.push(ch);
        }
    }
    result
}

/// Build full metadata for a clipboard entry.
pub fn build_metadata(text: &str) -> EntryMetadata {
    let content_type = detect_type(text).to_string();
    let category = infer_category(&content_type);
    let is_sensitive = detect_sensitive(text);
    EntryMetadata { content_type, category, is_sensitive }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

fn infer_category(content_type: &str) -> String {
    match content_type {
        "url" | "email" => "Work".to_string(),
        "code" => "Code".to_string(),
        "phone" => "Personal".to_string(),
        _ => "Personal".to_string(),
    }
}

fn detect_sensitive(text: &str) -> bool {
    RE_SENSITIVE.iter().any(|re| re.is_match(text))
}

// ── Tests ─────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_detect_url() {
        assert_eq!(detect_type("https://example.com/path?q=1"), "url");
        assert_eq!(detect_type("http://foo.bar"), "url");
        assert_eq!(detect_type("www.google.com"), "url");
    }

    #[test]
    fn test_detect_email() {
        assert_eq!(detect_type("user@example.com"), "email");
        assert_eq!(detect_type("first.last+tag@sub.domain.org"), "email");
    }

    #[test]
    fn test_detect_phone() {
        assert_eq!(detect_type("+1 800 555 1234"), "phone");
        assert_eq!(detect_type("(555) 123-4567"), "phone");
    }

    #[test]
    fn test_detect_code() {
        assert_eq!(detect_type("fn main() { println!(\"hi\"); }"), "code");
        assert_eq!(detect_type("const x = () => 42;"), "code");
        assert_eq!(detect_type("SELECT * FROM users"), "code");
    }

    #[test]
    fn test_detect_text() {
        assert_eq!(detect_type("just a plain sentence"), "text");
    }

    #[test]
    fn test_normalize_whitespace() {
        assert_eq!(normalize_text("  hello   world  "), "hello world");
        assert_eq!(normalize_text("\thello\t\tworld\t"), "hello world");
    }

    #[test]
    fn test_sensitive_credit_card() {
        assert!(detect_sensitive("4111 1111 1111 1111"));
        assert!(detect_sensitive("4111-1111-1111-1111"));
    }

    #[test]
    fn test_sensitive_password_keyword() {
        assert!(detect_sensitive("my password is hunter2"));
        assert!(detect_sensitive("api_key=abc123"));
    }

    #[test]
    fn test_not_sensitive() {
        assert!(!detect_sensitive("just a normal sentence about nothing"));
    }

    #[test]
    fn test_build_metadata_url() {
        let meta = build_metadata("https://github.com");
        assert_eq!(meta.content_type, "url");
        assert_eq!(meta.category, "Work");
        assert!(!meta.is_sensitive);
    }
}
