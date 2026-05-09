/// Maya Core — Native Engine
///
/// Implements R1–R5:
///   R1  Basic FFI bridge (health, json roundtrip)
///   R2  Clipboard listener (Win32 WM_CLIPBOARDUPDATE + history buffer)
///   R3  Clipboard processing (type detection, normalisation, metadata)
///   R4  SQLite storage (insert / query / clear via rusqlite)
///   R5  Global hotkeys + background service (Ctrl+Space etc.)
use std::ffi::{CStr, CString, c_char};
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

pub mod api;
pub mod automation;
pub mod clipboard;
pub mod config;
pub mod hotkey;
pub mod os_control;
pub mod security;
pub mod storage;
pub mod typing;
pub mod utils;
pub mod smart_keyboard;

use clipboard::listener::GLOBAL_MONITOR;
use clipboard::formatter::build_metadata;
use hotkey::GLOBAL_HOTKEY_SERVICE;
use storage::db::{db_init, db_init_memory, with_db};
use storage::models::ClipboardItem;

// ── Helpers ───────────────────────────────────────────────────────────────────

fn to_c_string(s: String) -> *mut c_char {
    CString::new(s)
        .unwrap_or_else(|_| CString::new("{}").unwrap())
        .into_raw()
}

fn json_escape(s: &str) -> String {
    s.replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace('\n', "\\n")
        .replace('\r', "\\r")
        .replace('\t', "\\t")
}

fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as i64
}

// ─────────────────────────────────────────────────────────────────────────────
// R1: Basic Native Bridge
// ─────────────────────────────────────────────────────────────────────────────

/// Returns a JSON health payload: `{"status":"ok","service":"maya_core"}`.
#[no_mangle]
pub extern "C" fn maya_health() -> *mut c_char {
    to_c_string(r#"{"status":"ok","service":"maya_core","version":"0.1.0"}"#.to_string())
}

/// Echo function for FFI roundtrip testing.
/// Accepts a UTF-8 C string and returns `{"echo":"<input>"}`.
#[no_mangle]
pub extern "C" fn maya_echo(input: *const c_char) -> *mut c_char {
    let text = if input.is_null() {
        String::new()
    } else {
        unsafe { CStr::from_ptr(input) }
            .to_str()
            .unwrap_or("")
            .to_string()
    };
    to_c_string(format!(r#"{{"echo":"{}"}}"#, json_escape(&text)))
}

/// Free a C string previously returned by any `maya_*` function.
#[no_mangle]
pub extern "C" fn maya_string_free(ptr: *mut c_char) {
    if ptr.is_null() {
        return;
    }
    // SAFETY: ptr was produced by CString::into_raw in this library.
    unsafe { drop(CString::from_raw(ptr)) };
}

// ─────────────────────────────────────────────────────────────────────────────
// R2: Clipboard Listener
// ─────────────────────────────────────────────────────────────────────────────

/// Start the background clipboard listener.
/// Returns 1 on success, 0 if already running.
#[no_mangle]
pub extern "C" fn maya_start_listener() -> u8 {
    GLOBAL_MONITOR.start();
    1
}

/// Stop the background clipboard listener.
#[no_mangle]
pub extern "C" fn maya_stop_listener() -> u8 {
    GLOBAL_MONITOR.stop();
    1
}

/// Returns 1 if the listener is currently running, 0 otherwise.
#[no_mangle]
pub extern "C" fn maya_listener_status() -> u8 {
    GLOBAL_MONITOR.is_running() as u8
}

/// Returns the latest `limit` clipboard entries as a JSON array.
/// Each element: `{"id":…,"content":"…","type":"…","category":"…","is_sensitive":…,"char_count":…,"source":"…","timestamp_ms":…}`
#[no_mangle]
pub extern "C" fn maya_get_latest_items(limit: u32) -> *mut c_char {
    let items = GLOBAL_MONITOR.get_history(limit as usize);
    let json = items
        .iter()
        .map(|e| {
            format!(
                r#"{{"id":{},"content":"{}","type":"{}","category":"{}","is_sensitive":{},"char_count":{},"source":"{}","timestamp_ms":{}}}"#,
                e.id,
                json_escape(&e.content),
                json_escape(&e.content_type),
                json_escape(&e.category),
                e.is_sensitive,
                e.char_count,
                json_escape(&e.source),
                e.timestamp_ms,
            )
        })
        .collect::<Vec<_>>()
        .join(",");
    to_c_string(format!("[{}]", json))
}

/// Clear the in-memory clipboard history buffer.
#[no_mangle]
pub extern "C" fn maya_clear_history() {
    GLOBAL_MONITOR.clear_history();
}

// ─────────────────────────────────────────────────────────────────────────────
// R3: Clipboard Processing — exposed via FFI
// ─────────────────────────────────────────────────────────────────────────────

/// Process a raw clipboard string and return enriched JSON metadata.
/// Input: UTF-8 C string.
/// Output: `{"content":"…","type":"…","category":"…","is_sensitive":…,"char_count":…}`
#[no_mangle]
pub extern "C" fn maya_process_text(input: *const c_char) -> *mut c_char {
    let text = if input.is_null() {
        return to_c_string(r#"{"error":"null input"}"#.to_string());
    } else {
        unsafe { CStr::from_ptr(input) }
            .to_str()
            .unwrap_or("")
            .to_string()
    };

    let normalized = clipboard::formatter::normalize_text(&text);
    let meta = build_metadata(&normalized);
    let char_count = normalized.chars().count();

    to_c_string(format!(
        r#"{{"content":"{}","type":"{}","category":"{}","is_sensitive":{},"char_count":{}}}"#,
        json_escape(&normalized),
        json_escape(&meta.content_type),
        json_escape(&meta.category),
        meta.is_sensitive,
        char_count,
    ))
}

// ─────────────────────────────────────────────────────────────────────────────
// R4: Storage Layer
// ─────────────────────────────────────────────────────────────────────────────

/// Initialise the SQLite database at the given file path (UTF-8 C string).
/// Pass NULL to use an in-memory database.
/// Returns 1 on success, 0 on failure.
#[no_mangle]
pub extern "C" fn maya_db_init(path: *const c_char) -> u8 {
    let result = if path.is_null() {
        db_init_memory()
    } else {
        let p = unsafe { CStr::from_ptr(path) }
            .to_str()
            .unwrap_or("maya_clipboard.db");
        db_init(&PathBuf::from(p))
    };
    result.is_ok() as u8
}

/// Persist a clipboard entry to SQLite.
/// `json_entry` must be a UTF-8 JSON object with at least `content` field.
/// Returns the new row id, or 0 on failure.
#[no_mangle]
pub extern "C" fn maya_db_add(json_entry: *const c_char) -> i64 {
    if json_entry.is_null() {
        return 0;
    }
    let raw = unsafe { CStr::from_ptr(json_entry) }
        .to_str()
        .unwrap_or("");

    // Parse minimal fields from JSON using serde_json
    let v: serde_json::Value = match serde_json::from_str(raw) {
        Ok(v) => v,
        Err(_) => return 0,
    };

    let content = v["content"].as_str().unwrap_or("").to_string();
    if content.is_empty() {
        return 0;
    }
    let meta = build_metadata(&content);

    let item = ClipboardItem {
        id: 0,
        content: content.clone(),
        content_type: v["type"].as_str().unwrap_or(&meta.content_type).to_string(),
        category: v["category"].as_str().unwrap_or(&meta.category).to_string(),
        is_sensitive: v["is_sensitive"].as_bool().unwrap_or(meta.is_sensitive),
        char_count: content.chars().count(),
        source: v["source"].as_str().unwrap_or("ffi").to_string(),
        timestamp_ms: v["timestamp_ms"].as_i64().unwrap_or_else(now_ms),
    };

    with_db(|db| db.insert(&item).unwrap_or(0)).unwrap_or(0)
}

/// Query clipboard history from SQLite.
/// `limit`: max rows. `search_term`: UTF-8 C string or NULL for no filter.
/// Returns a JSON array string.
#[no_mangle]
pub extern "C" fn maya_db_get(limit: u32, search_term: *const c_char) -> *mut c_char {
    let search = if search_term.is_null() {
        None
    } else {
        let s = unsafe { CStr::from_ptr(search_term) }
            .to_str()
            .unwrap_or("");
        if s.is_empty() { None } else { Some(s.to_string()) }
    };

    let items = with_db(|db| {
        db.query(limit as usize, search.as_deref()).unwrap_or_default()
    })
    .unwrap_or_default();

    let json = items
        .iter()
        .map(|item| {
            format!(
                r#"{{"id":{},"content":"{}","type":"{}","category":"{}","is_sensitive":{},"char_count":{},"source":"{}","timestamp_ms":{}}}"#,
                item.id,
                json_escape(&item.content),
                json_escape(&item.content_type),
                json_escape(&item.category),
                item.is_sensitive,
                item.char_count,
                json_escape(&item.source),
                item.timestamp_ms,
            )
        })
        .collect::<Vec<_>>()
        .join(",");

    to_c_string(format!("[{}]", json))
}

/// Clear all clipboard history from SQLite.
/// Returns number of deleted rows, or -1 on error.
#[no_mangle]
pub extern "C" fn maya_db_clear() -> i64 {
    with_db(|db| db.clear().map(|n| n as i64).unwrap_or(-1)).unwrap_or(-1)
}

// ─────────────────────────────────────────────────────────────────────────────
// R5: Global Hotkeys + Background Service
// ─────────────────────────────────────────────────────────────────────────────

/// Start the global hotkey background service.
/// Returns 1 on success.
#[no_mangle]
pub extern "C" fn maya_hotkey_start() -> u8 {
    GLOBAL_HOTKEY_SERVICE.start();
    1
}

/// Stop the global hotkey background service.
#[no_mangle]
pub extern "C" fn maya_hotkey_stop() -> u8 {
    GLOBAL_HOTKEY_SERVICE.stop();
    1
}

/// Returns 1 if the hotkey service is running, 0 otherwise.
#[no_mangle]
pub extern "C" fn maya_hotkey_status() -> u8 {
    GLOBAL_HOTKEY_SERVICE.is_running() as u8
}

/// Poll for the next pending hotkey event.
/// Returns a UTF-8 C string with the action name (e.g. "show_maya"),
/// or an empty string if no event is pending.
/// Caller must free the returned pointer with `maya_string_free`.
#[no_mangle]
pub extern "C" fn maya_hotkey_poll() -> *mut c_char {
    let action = GLOBAL_HOTKEY_SERVICE
        .pop_event()
        .map(|a| a.as_str().to_string())
        .unwrap_or_default();
    to_c_string(action)
}

// ─────────────────────────────────────────────────────────────────────────────
// Voice Typing Injection (Phase V3)
// ─────────────────────────────────────────────────────────────────────────────

pub use typing::{maya_type_text, maya_get_focused_window};

// ─────────────────────────────────────────────────────────────────────────────
// OS Control Bridge
// ─────────────────────────────────────────────────────────────────────────────

pub use os_control::{
    maya_launch_app,
    maya_kill_process,
    maya_run_command,
    maya_list_windows,
    maya_focus_window,
    maya_minimize_window,
    maya_maximize_window,
    maya_close_window,
    maya_get_running_processes,
    maya_get_volume,
    maya_set_volume,
    maya_get_system_info,
};

// ─────────────────────────────────────────────────────────────────────────────
// Smart Keyboard Bridge
// ─────────────────────────────────────────────────────────────────────────────

pub use smart_keyboard::{
    smart_keyboard_send_input,
    smart_keyboard_get_active_window_title,
    smart_keyboard_send_ctrl_shortcut,
};

// ─────────────────────────────────────────────────────────────────────────────
// Rust Window Bridge (Windows only)
// ─────────────────────────────────────────────────────────────────────────────

#[cfg(windows)]
mod rust_window_bridge {
    use std::ffi::CStr;
    use std::os::raw::c_char;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::thread;

    use crate::smart_keyboard::input_injection;
    use windows::core::PCWSTR;
    use windows::Win32::Foundation::{HINSTANCE, HWND, LPARAM, LRESULT, WPARAM};
    use windows::Win32::Graphics::Gdi::{COLOR_WINDOW, GetSysColorBrush};
    use windows::Win32::System::LibraryLoader::GetModuleHandleW;
    use windows::Win32::UI::WindowsAndMessaging::{
        CreateWindowExW, CS_HREDRAW, CS_VREDRAW, CW_USEDEFAULT, DefWindowProcW, DestroyWindow,
        DispatchMessageW, GetMessageW, GetWindowLongPtrW, HICON, HMENU, IDC_ARROW,
        LoadCursorW, MSG, PostMessageW, PostQuitMessage, RegisterClassExW, SetWindowLongPtrW,
        SetWindowTextW, TranslateMessage, WINDOW_EX_STYLE, WINDOW_STYLE, WNDCLASSEXW, WM_APP,
        WM_COMMAND, WM_COPYDATA, WM_CREATE, WM_DESTROY, WM_NCCREATE, WM_NCDESTROY, WS_CHILD,
        WS_OVERLAPPEDWINDOW, WS_VISIBLE, BS_PUSHBUTTON, GWLP_USERDATA,
    };
    use windows::Win32::System::DataExchange::COPYDATASTRUCT;

    static WINDOW_HWND: AtomicUsize = AtomicUsize::new(0);

    const WM_MAYA_RUST_DATA: u32 = WM_APP + 1;

    const WINDOW_CLASS_NAME: &str = "MayaRustKeyboardWindowClass";
    const BTN_H: i32 = 40;
    const GAP: i32 = 4;
    const MARGIN_X: i32 = 10;
    const MARGIN_Y: i32 = 56;
    const ID_BASE: i32 = 2000;

    #[derive(Clone)]
    enum ButtonAction {
        Text(String),
        Backspace,
        Enter,
        Tab,
        Space,
        Shift,
        Caps,
        Ctrl,
        Alt,
        Symbols,
    }

    struct ControlSpec {
        id: i32,
        label: String,
        action: ButtonAction,
        width: i32,
    }

    struct KeyboardWindowState {
        hwnd: HWND,
        hinstance: HINSTANCE,
        shift: bool,
        caps: bool,
        ctrl: bool,
        alt: bool,
        symbols: bool,
        controls: Vec<ControlSpec>,
        child_windows: Vec<HWND>,
        next_id: i32,
    }

    impl KeyboardWindowState {
        fn new(hinstance: HINSTANCE) -> Self {
            Self {
                hwnd: HWND(std::ptr::null_mut()),
                hinstance,
                shift: false,
                caps: false,
                ctrl: false,
                alt: false,
                symbols: false,
                controls: Vec::new(),
                child_windows: Vec::new(),
                next_id: ID_BASE,
            }
        }

        fn alloc_id(&mut self) -> i32 {
            let id = self.next_id;
            self.next_id += 1;
            id
        }

        fn window_title(&self) -> String {
            let mut flags = Vec::new();
            if self.shift { flags.push("SHIFT"); }
            if self.caps { flags.push("CAPS"); }
            if self.ctrl { flags.push("CTRL"); }
            if self.alt { flags.push("ALT"); }
            if self.symbols { flags.push("SYM"); }
            if flags.is_empty() {
                "Maya Rust Keyboard".to_string()
            } else {
                format!("Maya Rust Keyboard [{}]", flags.join(" "))
            }
        }

        fn rebuild(&mut self) {
            self.controls.clear();
            self.next_id = ID_BASE;
            build_layout(self);
            destroy_children(&mut self.child_windows);
            create_controls(self);
            update_title(self);
        }

        fn find_action(&self, id: i32) -> Option<ButtonAction> {
            self.controls.iter().find(|c| c.id == id).map(|c| c.action.clone())
        }
    }

    fn update_title(state: &KeyboardWindowState) {
        let title = wide(&state.window_title());
        unsafe {
            let _ = SetWindowTextW(state.hwnd, PCWSTR(title.as_ptr()));
        }
    }

    fn destroy_children(children: &mut Vec<HWND>) {
        for hwnd in children.drain(..) {
            unsafe {
                let _ = DestroyWindow(hwnd);
            }
        }
    }

    fn push_row(
        state: &mut KeyboardWindowState,
        rows: &mut Vec<Vec<ControlSpec>>,
        defs: Vec<(String, ButtonAction, i32)>,
    ) {
        let mut row = Vec::new();
        for (label, action, width) in defs {
            row.push(ControlSpec {
                id: state.alloc_id(),
                label,
                action,
                width,
            });
        }
        rows.push(row);
    }

    fn build_layout(state: &mut KeyboardWindowState) {
        let mut rows: Vec<Vec<ControlSpec>> = Vec::new();

        if state.symbols {
            push_row(state, &mut rows, vec![
                ("!".into(), ButtonAction::Text("!".into()), 52),
                ("@".into(), ButtonAction::Text("@".into()), 52),
                ("#".into(), ButtonAction::Text("#".into()), 52),
                ("$".into(), ButtonAction::Text("$".into()), 52),
                ("%".into(), ButtonAction::Text("%".into()), 52),
                ("^".into(), ButtonAction::Text("^".into()), 52),
                ("&".into(), ButtonAction::Text("&".into()), 52),
                ("*".into(), ButtonAction::Text("*".into()), 52),
                ("(".into(), ButtonAction::Text("(".into()), 52),
                (")".into(), ButtonAction::Text(")".into()), 52),
                ("-".into(), ButtonAction::Text("-".into()), 52),
                ("+".into(), ButtonAction::Text("+".into()), 52),
            ]);
            push_row(state, &mut rows, vec![
                ("~".into(), ButtonAction::Text("~".into()), 52),
                ("`".into(), ButtonAction::Text("`".into()), 52),
                ("[".into(), ButtonAction::Text("[".into()), 52),
                ("]".into(), ButtonAction::Text("]".into()), 52),
                ("{".into(), ButtonAction::Text("{".into()), 52),
                ("}".into(), ButtonAction::Text("}".into()), 52),
                (";".into(), ButtonAction::Text(";".into()), 52),
                (":".into(), ButtonAction::Text(":".into()), 52),
                ("'".into(), ButtonAction::Text("'".into()), 52),
                ("\"".into(), ButtonAction::Text("\"".into()), 52),
                (",".into(), ButtonAction::Text(",".into()), 52),
                (".".into(), ButtonAction::Text(".".into()), 52),
                ("/".into(), ButtonAction::Text("/".into()), 52),
            ]);
            push_row(state, &mut rows, vec![
                ("<".into(), ButtonAction::Text("<".into()), 52),
                (">".into(), ButtonAction::Text(">".into()), 52),
                ("?".into(), ButtonAction::Text("?".into()), 52),
                ("_".into(), ButtonAction::Text("_".into()), 52),
                ("|".into(), ButtonAction::Text("|".into()), 52),
                ("Tab".into(), ButtonAction::Tab, 72),
                ("Back".into(), ButtonAction::Backspace, 72),
                ("Enter".into(), ButtonAction::Enter, 78),
            ]);
        } else {
            push_row(state, &mut rows, vec![
                ("1".into(), ButtonAction::Text("1".into()), 52),
                ("2".into(), ButtonAction::Text("2".into()), 52),
                ("3".into(), ButtonAction::Text("3".into()), 52),
                ("4".into(), ButtonAction::Text("4".into()), 52),
                ("5".into(), ButtonAction::Text("5".into()), 52),
                ("6".into(), ButtonAction::Text("6".into()), 52),
                ("7".into(), ButtonAction::Text("7".into()), 52),
                ("8".into(), ButtonAction::Text("8".into()), 52),
                ("9".into(), ButtonAction::Text("9".into()), 52),
                ("0".into(), ButtonAction::Text("0".into()), 52),
                ("-".into(), ButtonAction::Text("-".into()), 52),
                ("=".into(), ButtonAction::Text("=".into()), 52),
            ]);
            push_row(state, &mut rows, vec![
                ((if state.shift || state.caps { "Q" } else { "q" }).into(), ButtonAction::Text(if state.shift || state.caps { "Q" } else { "q" }.into()), 52),
                ((if state.shift || state.caps { "W" } else { "w" }).into(), ButtonAction::Text(if state.shift || state.caps { "W" } else { "w" }.into()), 52),
                ((if state.shift || state.caps { "E" } else { "e" }).into(), ButtonAction::Text(if state.shift || state.caps { "E" } else { "e" }.into()), 52),
                ((if state.shift || state.caps { "R" } else { "r" }).into(), ButtonAction::Text(if state.shift || state.caps { "R" } else { "r" }.into()), 52),
                ((if state.shift || state.caps { "T" } else { "t" }).into(), ButtonAction::Text(if state.shift || state.caps { "T" } else { "t" }.into()), 52),
                ((if state.shift || state.caps { "Y" } else { "y" }).into(), ButtonAction::Text(if state.shift || state.caps { "Y" } else { "y" }.into()), 52),
                ((if state.shift || state.caps { "U" } else { "u" }).into(), ButtonAction::Text(if state.shift || state.caps { "U" } else { "u" }.into()), 52),
                ((if state.shift || state.caps { "I" } else { "i" }).into(), ButtonAction::Text(if state.shift || state.caps { "I" } else { "i" }.into()), 52),
                ((if state.shift || state.caps { "O" } else { "o" }).into(), ButtonAction::Text(if state.shift || state.caps { "O" } else { "o" }.into()), 52),
                ((if state.shift || state.caps { "P" } else { "p" }).into(), ButtonAction::Text(if state.shift || state.caps { "P" } else { "p" }.into()), 52),
            ]);
            push_row(state, &mut rows, vec![
                ((if state.shift || state.caps { "A" } else { "a" }).into(), ButtonAction::Text(if state.shift || state.caps { "A" } else { "a" }.into()), 52),
                ((if state.shift || state.caps { "S" } else { "s" }).into(), ButtonAction::Text(if state.shift || state.caps { "S" } else { "s" }.into()), 52),
                ((if state.shift || state.caps { "D" } else { "d" }).into(), ButtonAction::Text(if state.shift || state.caps { "D" } else { "d" }.into()), 52),
                ((if state.shift || state.caps { "F" } else { "f" }).into(), ButtonAction::Text(if state.shift || state.caps { "F" } else { "f" }.into()), 52),
                ((if state.shift || state.caps { "G" } else { "g" }).into(), ButtonAction::Text(if state.shift || state.caps { "G" } else { "g" }.into()), 52),
                ((if state.shift || state.caps { "H" } else { "h" }).into(), ButtonAction::Text(if state.shift || state.caps { "H" } else { "h" }.into()), 52),
                ((if state.shift || state.caps { "J" } else { "j" }).into(), ButtonAction::Text(if state.shift || state.caps { "J" } else { "j" }.into()), 52),
                ((if state.shift || state.caps { "K" } else { "k" }).into(), ButtonAction::Text(if state.shift || state.caps { "K" } else { "k" }.into()), 52),
                ((if state.shift || state.caps { "L" } else { "l" }).into(), ButtonAction::Text(if state.shift || state.caps { "L" } else { "l" }.into()), 52),
            ]);
            push_row(state, &mut rows, vec![
                ((if state.shift || state.caps { "Z" } else { "z" }).into(), ButtonAction::Text(if state.shift || state.caps { "Z" } else { "z" }.into()), 52),
                ((if state.shift || state.caps { "X" } else { "x" }).into(), ButtonAction::Text(if state.shift || state.caps { "X" } else { "x" }.into()), 52),
                ((if state.shift || state.caps { "C" } else { "c" }).into(), ButtonAction::Text(if state.shift || state.caps { "C" } else { "c" }.into()), 52),
                ((if state.shift || state.caps { "V" } else { "v" }).into(), ButtonAction::Text(if state.shift || state.caps { "V" } else { "v" }.into()), 52),
                ((if state.shift || state.caps { "B" } else { "b" }).into(), ButtonAction::Text(if state.shift || state.caps { "B" } else { "b" }.into()), 52),
                ((if state.shift || state.caps { "N" } else { "n" }).into(), ButtonAction::Text(if state.shift || state.caps { "N" } else { "n" }.into()), 52),
                ((if state.shift || state.caps { "M" } else { "m" }).into(), ButtonAction::Text(if state.shift || state.caps { "M" } else { "m" }.into()), 52),
            ]);
        }

        let shift_label = if state.shift { "Shift*" } else { "Shift" };
        let caps_label = if state.caps { "Caps*" } else { "Caps" };
        let ctrl_label = if state.ctrl { "Ctrl*" } else { "Ctrl" };
        let alt_label = if state.alt { "Alt*" } else { "Alt" };
        let sym_label = if state.symbols { "Alpha" } else { "Sym" };

        push_row(state, &mut rows, vec![
            (shift_label.into(), ButtonAction::Shift, 70),
            (caps_label.into(), ButtonAction::Caps, 70),
            (ctrl_label.into(), ButtonAction::Ctrl, 70),
            (alt_label.into(), ButtonAction::Alt, 70),
            (sym_label.into(), ButtonAction::Symbols, 70),
            ("Space".into(), ButtonAction::Space, 220),
            ("Back".into(), ButtonAction::Backspace, 72),
            ("Enter".into(), ButtonAction::Enter, 78),
        ]);

        state.controls = rows.into_iter().flatten().collect();
    }

    fn create_controls(state: &mut KeyboardWindowState) {
        let mut y = MARGIN_Y;
        let row_sizes: Vec<usize> = if state.symbols {
            vec![12, 13, 8, 8]
        } else {
            vec![12, 10, 9, 7, 8]
        };

        let mut index = 0usize;
        for row_len in row_sizes {
            let mut x = MARGIN_X;
            for _ in 0..row_len {
                if index >= state.controls.len() { break; }
                let spec = &state.controls[index];
                if let Some(hwnd) = create_button(state.hwnd, state.hinstance, spec, x, y) {
                    state.child_windows.push(hwnd);
                }
                x += spec.width + GAP;
                index += 1;
            }
            y += BTN_H + GAP;
        }
    }

    fn create_button(
        parent: HWND,
        hinstance: HINSTANCE,
        spec: &ControlSpec,
        x: i32,
        y: i32,
    ) -> Option<HWND> {
        let text = wide(&spec.label);
        let class = wide("BUTTON");
        let hwnd = unsafe {
            CreateWindowExW(
                WINDOW_EX_STYLE(0),
                PCWSTR(class.as_ptr()),
                PCWSTR(text.as_ptr()),
                WINDOW_STYLE(WS_CHILD.0 | WS_VISIBLE.0 | BS_PUSHBUTTON as u32),
                x,
                y,
                spec.width,
                BTN_H,
                parent,
                HMENU(spec.id as *mut _),
                hinstance,
                None,
            )
        };
        match hwnd {
            Ok(hwnd) if !hwnd.0.is_null() => Some(hwnd),
            _ => None,
        }
    }

    fn state_mut(hwnd: HWND) -> Option<&'static mut KeyboardWindowState> {
        let ptr = unsafe { GetWindowLongPtrW(hwnd, GWLP_USERDATA) as *mut KeyboardWindowState };
        if ptr.is_null() {
            None
        } else {
            Some(unsafe { &mut *ptr })
        }
    }

    fn vk_for_char(ch: char) -> Option<u32> {
        match ch {
            'A'..='Z' | 'a'..='z' => Some(ch.to_ascii_uppercase() as u32),
            '0'..='9' => Some(ch as u32),
            _ => None,
        }
    }

    fn handle_action(state: &mut KeyboardWindowState, action: ButtonAction) {
        match action {
            ButtonAction::Text(text) => {
                if state.ctrl && text.len() == 1 {
                    if let Some(vk) = vk_for_char(text.chars().next().unwrap()) {
                        unsafe { let _ = input_injection::inject_ctrl_shortcut(vk); }
                        return;
                    }
                }
                unsafe { let _ = input_injection::inject_text(&text, 0); }
                if state.shift && !state.caps { state.shift = false; }
            }
            ButtonAction::Backspace => unsafe { let _ = input_injection::delete_last_char(); },
            ButtonAction::Enter => unsafe { let _ = input_injection::press_enter(); },
            ButtonAction::Tab => unsafe { let _ = input_injection::press_tab(); },
            ButtonAction::Space => unsafe { let _ = input_injection::inject_text(" ", 0); },
            ButtonAction::Shift => {
                if state.shift && !state.caps {
                    state.caps = true;
                } else if state.caps {
                    state.caps = false;
                    state.shift = false;
                } else {
                    state.shift = true;
                }
            }
            ButtonAction::Caps => state.caps = !state.caps,
            ButtonAction::Ctrl => state.ctrl = !state.ctrl,
            ButtonAction::Alt => state.alt = !state.alt,
            ButtonAction::Symbols => state.symbols = !state.symbols,
        }
    }

    fn wide(s: &str) -> Vec<u16> {
        s.encode_utf16().chain(std::iter::once(0)).collect()
    }

    unsafe extern "system" fn wndproc(
        hwnd: HWND,
        msg: u32,
        wparam: WPARAM,
        lparam: LPARAM,
    ) -> LRESULT {
        match msg {
            WM_NCCREATE => {
                let createstruct = lparam.0
                    as *const windows::Win32::UI::WindowsAndMessaging::CREATESTRUCTW;
                if createstruct.is_null() {
                    return LRESULT(0);
                }
                let state_ptr = (*createstruct).lpCreateParams as *mut KeyboardWindowState;
                if state_ptr.is_null() {
                    return LRESULT(0);
                }
                let _ = SetWindowLongPtrW(
                    hwnd,
                    GWLP_USERDATA,
                    state_ptr as isize,
                );
                (*state_ptr).hwnd = hwnd;
                LRESULT(1)
            }
            WM_CREATE => {
                if let Some(state) = state_mut(hwnd) {
                    state.rebuild();
                }
                LRESULT(0)
            }
            WM_COMMAND => {
                let id = (wparam.0 & 0xFFFF) as i32;
                if let Some(state) = state_mut(hwnd) {
                    if let Some(action) = state.find_action(id) {
                        handle_action(state, action);
                        state.rebuild();
                    }
                }
                LRESULT(0)
            }
            WM_MAYA_RUST_DATA => {
                if lparam.0 == 0 {
                    return LRESULT(0);
                }
                let ptr = lparam.0 as *mut Vec<u8>;
                if ptr.is_null() {
                    return LRESULT(0);
                }

                let boxed_vec = Box::from_raw(ptr);
                if let Ok(text) = std::str::from_utf8(&boxed_vec) {
                    let title = format!("Maya Rust Keyboard - {}", text);
                    let title_wide = wide(&title);
                    let _ = SetWindowTextW(hwnd, PCWSTR(title_wide.as_ptr()));
                }
                LRESULT(0)
            }
            WM_COPYDATA => {
                let pcds = lparam.0 as *const COPYDATASTRUCT;
                if !pcds.is_null() {
                    let cds = &*pcds;
                    let data_ptr = cds.lpData as *const u8;
                    let len = cds.cbData as usize;
                    if !data_ptr.is_null() && len > 0 {
                        let slice = std::slice::from_raw_parts(data_ptr, len);
                        if let Ok(text) = std::str::from_utf8(slice) {
                            let title = format!("Maya Rust Keyboard - {}", text);
                            let title_wide = wide(&title);
                            let _ = SetWindowTextW(hwnd, PCWSTR(title_wide.as_ptr()));
                        }
                    }
                }
                LRESULT(0)
            }
            WM_DESTROY => {
                PostQuitMessage(0);
                LRESULT(0)
            }
            WM_NCDESTROY => {
                let state_ptr = windows::Win32::UI::WindowsAndMessaging::GetWindowLongPtrW(
                    hwnd,
                    GWLP_USERDATA,
                ) as *mut KeyboardWindowState;
                if !state_ptr.is_null() {
                    let _ = SetWindowLongPtrW(hwnd, GWLP_USERDATA, 0);
                    let _ = Box::from_raw(state_ptr);
                }
                LRESULT(0)
            }
            _ => DefWindowProcW(hwnd, msg, wparam, lparam),
        }
    }

    #[no_mangle]
    pub extern "C" fn create_rust_window() -> i32 {
        let hinstance = unsafe { GetModuleHandleW(None).unwrap_or_default() };
        let state = Box::new(KeyboardWindowState::new(HINSTANCE(hinstance.0)));
        let state_ptr = Box::into_raw(state) as usize;

        let _ = thread::Builder::new()
            .name("maya-rust-window".to_string())
            .spawn(move || unsafe {
                let hinstance = GetModuleHandleW(None).unwrap_or_default();
                let class_name = wide(WINDOW_CLASS_NAME);

                let wnd_class = WNDCLASSEXW {
                    cbSize: std::mem::size_of::<WNDCLASSEXW>() as u32,
                    style: CS_HREDRAW | CS_VREDRAW,
                    lpfnWndProc: Some(wndproc),
                    cbClsExtra: 0,
                    cbWndExtra: 0,
                    hInstance: HINSTANCE(hinstance.0),
                    hIcon: HICON::default(),
                    hCursor: LoadCursorW(None, IDC_ARROW).unwrap_or_default(),
                    hbrBackground: GetSysColorBrush(COLOR_WINDOW),
                    lpszMenuName: PCWSTR::null(),
                    lpszClassName: PCWSTR(class_name.as_ptr()),
                    hIconSm: HICON::default(),
                };

                let _ = RegisterClassExW(&wnd_class);

                let window_name = wide("Maya Rust Keyboard");
                let hwnd = CreateWindowExW(
                    WINDOW_EX_STYLE(0),
                    PCWSTR(class_name.as_ptr()),
                    PCWSTR(window_name.as_ptr()),
                    WS_OVERLAPPEDWINDOW | WS_VISIBLE,
                    CW_USEDEFAULT,
                    CW_USEDEFAULT,
                    960,
                    460,
                    HWND(std::ptr::null_mut()),
                    HMENU(std::ptr::null_mut()),
                    HINSTANCE(hinstance.0),
                    Some(state_ptr as *const _),
                );

                let hwnd = match hwnd {
                    Ok(hwnd) => hwnd,
                    Err(_) => {
                        let _ = Box::from_raw(state_ptr as *mut KeyboardWindowState);
                        return;
                    }
                };

                if hwnd.0.is_null() {
                    let _ = Box::from_raw(state_ptr as *mut KeyboardWindowState);
                    return;
                }

                WINDOW_HWND.store(hwnd.0 as usize, Ordering::SeqCst);

                let mut msg = MSG::default();
                while GetMessageW(&mut msg, HWND(std::ptr::null_mut()), 0, 0).into() {
                    let _ = TranslateMessage(&msg);
                    DispatchMessageW(&msg);
                }
            });

        0
    }

    #[no_mangle]
    pub extern "C" fn send_data_bytes(ptr: *const u8, len: usize) -> i32 {
        unsafe {
            if ptr.is_null() || len == 0 {
                return -1;
            }

            let hwnd_usize = WINDOW_HWND.load(Ordering::SeqCst);
            if hwnd_usize == 0 {
                return -2;
            }

            let slice = std::slice::from_raw_parts(ptr, len);
            let boxed_vec = Box::new(slice.to_vec());
            let raw = Box::into_raw(boxed_vec) as isize;
            let hwnd = HWND(hwnd_usize as *mut _);

            if PostMessageW(hwnd, WM_MAYA_RUST_DATA, WPARAM(0), LPARAM(raw)).is_err() {
                let _ = Box::from_raw(raw as *mut Vec<u8>);
                return -3;
            }

            0
        }
    }

    #[no_mangle]
    pub extern "C" fn send_data(s: *const c_char) -> i32 {
        unsafe {
            if s.is_null() {
                return -1;
            }
            let c = CStr::from_ptr(s);
            match c.to_str() {
                Ok(text) => send_data_bytes(text.as_ptr(), text.len()),
                Err(_) => -3,
            }
        }
    }
}

#[cfg(windows)]
pub use rust_window_bridge::{create_rust_window, send_data, send_data_bytes};

#[cfg(not(windows))]
#[no_mangle]
pub extern "C" fn create_rust_window() -> i32 {
    -1
}

#[cfg(not(windows))]
#[no_mangle]
pub extern "C" fn send_data_bytes(_ptr: *const u8, _len: usize) -> i32 {
    -1
}

#[cfg(not(windows))]
#[no_mangle]
pub extern "C" fn send_data(_s: *const c_char) -> i32 {
    -1
}

// ─────────────────────────────────────────────────────────────────────────────
// Tests
// ─────────────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CString;

    fn c(s: &str) -> CString {
        CString::new(s).unwrap()
    }

    unsafe fn from_ptr(ptr: *mut c_char) -> String {
        let s = CStr::from_ptr(ptr).to_str().unwrap().to_string();
        maya_string_free(ptr);
        s
    }

    #[test]
    fn test_health() {
        let ptr = maya_health();
        let s = unsafe { from_ptr(ptr) };
        assert!(s.contains("ok"));
        assert!(s.contains("maya_core"));
    }

    #[test]
    fn test_echo_roundtrip() {
        let input = c("hello rust");
        let ptr = maya_echo(input.as_ptr());
        let s = unsafe { from_ptr(ptr) };
        assert!(s.contains("hello rust"));
    }

    #[test]
    fn test_echo_null() {
        let ptr = maya_echo(std::ptr::null());
        let s = unsafe { from_ptr(ptr) };
        assert!(s.contains("echo"));
    }

    #[test]
    fn test_process_text_url() {
        let input = c("https://example.com");
        let ptr = maya_process_text(input.as_ptr());
        let s = unsafe { from_ptr(ptr) };
        assert!(s.contains("\"type\":\"url\""));
        assert!(s.contains("\"category\":\"Work\""));
    }

    #[test]
    fn test_process_text_sensitive() {
        let input = c("my password is hunter2");
        let ptr = maya_process_text(input.as_ptr());
        let s = unsafe { from_ptr(ptr) };
        assert!(s.contains("\"is_sensitive\":true"));
    }

    #[test]
    fn test_db_init_and_ops() {
        assert_eq!(maya_db_init(std::ptr::null()), 1);

        let entry = c(r#"{"content":"hello db","source":"test"}"#);
        let id = maya_db_add(entry.as_ptr());
        assert!(id > 0);

        let ptr = maya_db_get(10, std::ptr::null());
        let s = unsafe { from_ptr(ptr) };
        assert!(s.contains("hello db"));

        let deleted = maya_db_clear();
        assert!(deleted >= 0);

        let ptr2 = maya_db_get(10, std::ptr::null());
        let s2 = unsafe { from_ptr(ptr2) };
        assert_eq!(s2, "[]");
    }

    #[test]
    fn test_listener_start_stop() {
        assert_eq!(maya_start_listener(), 1);
        assert_eq!(maya_listener_status(), 1);
        assert_eq!(maya_stop_listener(), 1);
        assert_eq!(maya_listener_status(), 0);
    }

    #[test]
    fn test_hotkey_service() {
        assert_eq!(maya_hotkey_start(), 1);
        assert_eq!(maya_hotkey_status(), 1);

        // Inject a synthetic event
        use crate::hotkey::HotkeyAction;
        GLOBAL_HOTKEY_SERVICE.push_event(HotkeyAction::ShowMaya);

        let ptr = maya_hotkey_poll();
        let s = unsafe { from_ptr(ptr) };
        assert_eq!(s, "show_maya");

        // Queue empty now
        let ptr2 = maya_hotkey_poll();
        let s2 = unsafe { from_ptr(ptr2) };
        assert_eq!(s2, "");

        assert_eq!(maya_hotkey_stop(), 1);
    }
}
