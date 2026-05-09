/// R2: Clipboard Listener Engine
///
/// Monitors the system clipboard in a background thread using Win32
/// WM_CLIPBOARDUPDATE messages (Windows) or polling (other platforms).
/// Maintains an in-memory history buffer with duplicate filtering.
use std::collections::VecDeque;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Arc;
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use once_cell::sync::Lazy;
use parking_lot::Mutex;

use crate::clipboard::formatter::{normalize_text, build_metadata};

pub const MAX_HISTORY: usize = 500;

// ── Entry ────────────────────────────────────────────────────────────────────

#[derive(Debug, Clone)]
pub struct ClipboardEntry {
    pub id: u64,
    pub content: String,
    pub content_type: String,
    pub category: String,
    pub is_sensitive: bool,
    pub char_count: usize,
    pub source: String,
    pub timestamp_ms: u64,
}

impl ClipboardEntry {
    pub fn new(content: String, source: &str) -> Self {
        let content = normalize_text(&content);
        let meta = build_metadata(&content);
        let char_count = content.chars().count();
        let timestamp_ms = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_millis() as u64;

        Self {
            id: 0,
            content,
            content_type: meta.content_type,
            category: meta.category,
            is_sensitive: meta.is_sensitive,
            char_count,
            source: source.to_string(),
            timestamp_ms,
        }
    }
}

// ── Monitor ──────────────────────────────────────────────────────────────────

pub struct ClipboardMonitor {
    running: Arc<AtomicBool>,
    next_id: Arc<AtomicU64>,
    history: Arc<Mutex<VecDeque<ClipboardEntry>>>,
    last_hash: Arc<Mutex<Option<u64>>>,
}

impl ClipboardMonitor {
    pub fn new() -> Self {
        Self {
            running: Arc::new(AtomicBool::new(false)),
            next_id: Arc::new(AtomicU64::new(1)),
            history: Arc::new(Mutex::new(VecDeque::with_capacity(MAX_HISTORY))),
            last_hash: Arc::new(Mutex::new(None)),
        }
    }

    /// Start background clipboard monitoring thread.
    pub fn start(&self) {
        if self.running.swap(true, Ordering::SeqCst) {
            return; // already running
        }

        let running = Arc::clone(&self.running);
        let next_id = Arc::clone(&self.next_id);
        let history = Arc::clone(&self.history);
        let last_hash = Arc::clone(&self.last_hash);

        thread::spawn(move || {
            #[cfg(windows)]
            run_windows_listener(running, next_id, history, last_hash);

            #[cfg(not(windows))]
            run_poll_listener(running, next_id, history, last_hash);
        });
    }

    pub fn stop(&self) {
        self.running.store(false, Ordering::SeqCst);
    }

    pub fn is_running(&self) -> bool {
        self.running.load(Ordering::SeqCst)
    }

    pub fn get_history(&self, limit: usize) -> Vec<ClipboardEntry> {
        let guard = self.history.lock();
        guard.iter().rev().take(limit).cloned().collect()
    }

    pub fn clear_history(&self) {
        self.history.lock().clear();
        *self.last_hash.lock() = None;
    }

    /// Push an entry from outside (e.g. tests or manual injection).
    pub fn push_entry(&self, mut entry: ClipboardEntry) {
        let id = self.next_id.fetch_add(1, Ordering::SeqCst);
        entry.id = id;
        let mut guard = self.history.lock();
        if guard.len() >= MAX_HISTORY {
            guard.pop_front();
        }
        guard.push_back(entry);
    }
}

impl Default for ClipboardMonitor {
    fn default() -> Self {
        Self::new()
    }
}

// ── Global singleton ─────────────────────────────────────────────────────────

pub static GLOBAL_MONITOR: Lazy<ClipboardMonitor> =
    Lazy::new(ClipboardMonitor::new);

// ── Platform implementations ─────────────────────────────────────────────────

/// Simple hash to detect duplicate clipboard content.
fn content_hash(s: &str) -> u64 {
    use std::hash::{Hash, Hasher};
    struct FnvHasher(u64);
    impl Hasher for FnvHasher {
        fn finish(&self) -> u64 { self.0 }
        fn write(&mut self, bytes: &[u8]) {
            for &b in bytes {
                self.0 ^= b as u64;
                self.0 = self.0.wrapping_mul(0x100000001b3);
            }
        }
    }
    impl FnvHasher {
        fn new() -> Self { Self(0xcbf29ce484222325) }
    }
    let mut h = FnvHasher::new();
    s.hash(&mut h);
    h.finish()
}

fn push_if_new(
    text: String,
    source: &str,
    next_id: &Arc<AtomicU64>,
    history: &Arc<Mutex<VecDeque<ClipboardEntry>>>,
    last_hash: &Arc<Mutex<Option<u64>>>,
) {
    let trimmed = text.trim().to_string();
    if trimmed.is_empty() {
        return;
    }
    let hash = content_hash(&trimmed);
    {
        let mut lh = last_hash.lock();
        if *lh == Some(hash) {
            return; // duplicate
        }
        *lh = Some(hash);
    }
    let mut entry = ClipboardEntry::new(trimmed, source);
    let id = next_id.fetch_add(1, Ordering::SeqCst);
    entry.id = id;

    let mut guard = history.lock();
    if guard.len() >= MAX_HISTORY {
        guard.pop_front();
    }
    guard.push_back(entry);
}

// ── Windows implementation ────────────────────────────────────────────────────

#[cfg(windows)]
fn run_windows_listener(
    running: Arc<AtomicBool>,
    next_id: Arc<AtomicU64>,
    history: Arc<Mutex<VecDeque<ClipboardEntry>>>,
    last_hash: Arc<Mutex<Option<u64>>>,
) {
    use windows::Win32::Foundation::{HWND, LPARAM, LRESULT, WPARAM};
    use windows::Win32::System::DataExchange::{
        AddClipboardFormatListener, RemoveClipboardFormatListener,
    };
    use windows::Win32::System::LibraryLoader::GetModuleHandleW;
    use windows::Win32::UI::WindowsAndMessaging::{
        CreateWindowExW, DefWindowProcW, DestroyWindow, DispatchMessageW,
        PeekMessageW, PM_REMOVE, PostQuitMessage, RegisterClassW,
        TranslateMessage, WINDOW_EX_STYLE, WINDOW_STYLE, WNDCLASSW, MSG,
        WM_CLIPBOARDUPDATE, WM_DESTROY,
    };
    use windows::core::PCWSTR;

    // Thread-local state for the window proc
    thread_local! {
        static THREAD_STATE: std::cell::RefCell<Option<(
            Arc<AtomicBool>,
            Arc<AtomicU64>,
            Arc<Mutex<VecDeque<ClipboardEntry>>>,
            Arc<Mutex<Option<u64>>>,
        )>> = std::cell::RefCell::new(None);
    }

    THREAD_STATE.with(|s| {
        *s.borrow_mut() = Some((
            Arc::clone(&running),
            Arc::clone(&next_id),
            Arc::clone(&history),
            Arc::clone(&last_hash),
        ));
    });

    unsafe extern "system" fn wnd_proc(
        hwnd: HWND,
        msg: u32,
        wparam: WPARAM,
        lparam: LPARAM,
    ) -> LRESULT {
        match msg {
            WM_CLIPBOARDUPDATE => {
                THREAD_STATE.with(|s| {
                    if let Some((_, ref next_id, ref history, ref last_hash)) =
                        *s.borrow()
                    {
                        if let Some(text) = read_clipboard_text() {
                            push_if_new(text, "system", next_id, history, last_hash);
                        }
                    }
                });
                LRESULT(0)
            }
            WM_DESTROY => {
                PostQuitMessage(0);
                LRESULT(0)
            }
            _ => DefWindowProcW(hwnd, msg, wparam, lparam),
        }
    }

    unsafe {
        let hinstance = GetModuleHandleW(None).unwrap_or_default();
        let class_name: Vec<u16> = "MayaClipWatcher\0".encode_utf16().collect();

        let wc = WNDCLASSW {
            lpfnWndProc: Some(wnd_proc),
            hInstance: hinstance.into(),
            lpszClassName: PCWSTR(class_name.as_ptr()),
            ..Default::default()
        };
        RegisterClassW(&wc);

        let hwnd = match CreateWindowExW(
            WINDOW_EX_STYLE::default(),
            PCWSTR(class_name.as_ptr()),
            PCWSTR::null(),
            WINDOW_STYLE::default(),
            0, 0, 0, 0,
            None,
            None,
            hinstance,
            None,
        ) {
            Ok(h) => h,
            Err(_) => return,
        };

        let _ = AddClipboardFormatListener(hwnd);

        let mut msg = MSG::default();
        loop {
            // Check if we should stop
            let still_running = THREAD_STATE.with(|s| {
                s.borrow()
                    .as_ref()
                    .map(|(r, _, _, _)| r.load(Ordering::SeqCst))
                    .unwrap_or(false)
            });
            if !still_running {
                break;
            }

            if PeekMessageW(&mut msg, None, 0, 0, PM_REMOVE).as_bool() {
                let _ = TranslateMessage(&msg);
                DispatchMessageW(&msg);
            } else {
                thread::sleep(Duration::from_millis(50));
            }
        }

        let _ = RemoveClipboardFormatListener(hwnd);
        let _ = DestroyWindow(hwnd);
    }
}

#[cfg(windows)]
fn read_clipboard_text() -> Option<String> {
    use windows::Win32::System::DataExchange::{CloseClipboard, GetClipboardData, OpenClipboard};
    use windows::Win32::System::Memory::{GlobalLock, GlobalUnlock};
    use windows::Win32::Foundation::HGLOBAL;

    unsafe {
        if OpenClipboard(None).is_err() {
            return None;
        }
        // CF_UNICODETEXT = 13
        let result = GetClipboardData(13).ok().and_then(|handle| {
            let hglobal = HGLOBAL(handle.0 as _);
            let raw_ptr = GlobalLock(hglobal) as *const u16;
            if raw_ptr.is_null() {
                return None;
            }
            let len = (0..).take_while(|&i| *raw_ptr.add(i) != 0).count();
            let text = String::from_utf16_lossy(std::slice::from_raw_parts(raw_ptr, len));
            let _ = GlobalUnlock(hglobal);
            Some(text)
        });
        let _ = CloseClipboard();
        result
    }
}

// ── Fallback polling (non-Windows) ───────────────────────────────────────────

#[cfg(not(windows))]
fn run_poll_listener(
    running: Arc<AtomicBool>,
    next_id: Arc<AtomicU64>,
    history: Arc<Mutex<VecDeque<ClipboardEntry>>>,
    last_hash: Arc<Mutex<Option<u64>>>,
) {
    // On non-Windows platforms we rely on Flutter's Clipboard service to push
    // entries via the FFI. This loop just keeps the thread alive so start/stop
    // semantics are consistent.
    while running.load(Ordering::SeqCst) {
        thread::sleep(Duration::from_millis(200));
    }
    let _ = (next_id, history, last_hash); // suppress unused warnings
}

// ── Tests ─────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_push_deduplication() {
        let monitor = ClipboardMonitor::new();
        monitor.push_entry(ClipboardEntry::new("hello".to_string(), "test"));
        monitor.push_entry(ClipboardEntry::new("hello".to_string(), "test"));
        // Both are pushed via push_entry (no hash check there); dedup is in push_if_new
        assert_eq!(monitor.get_history(10).len(), 2);
    }

    #[test]
    fn test_push_if_new_deduplication() {
        let next_id = Arc::new(AtomicU64::new(1));
        let history = Arc::new(Mutex::new(VecDeque::new()));
        let last_hash = Arc::new(Mutex::new(None));

        push_if_new("hello".to_string(), "test", &next_id, &history, &last_hash);
        push_if_new("hello".to_string(), "test", &next_id, &history, &last_hash);
        push_if_new("world".to_string(), "test", &next_id, &history, &last_hash);

        assert_eq!(history.lock().len(), 2);
    }

    #[test]
    fn test_max_history_trim() {
        let monitor = ClipboardMonitor::new();
        for i in 0..MAX_HISTORY + 10 {
            monitor.push_entry(ClipboardEntry::new(format!("item {}", i), "test"));
        }
        assert_eq!(monitor.get_history(MAX_HISTORY + 100).len(), MAX_HISTORY);
    }

    #[test]
    fn test_start_stop() {
        let monitor = ClipboardMonitor::new();
        assert!(!monitor.is_running());
        monitor.start();
        assert!(monitor.is_running());
        monitor.stop();
        assert!(!monitor.is_running());
    }
}
