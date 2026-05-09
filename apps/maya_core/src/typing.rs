/// Voice Typing Injection — Phase V3
///
/// Injects Unicode text into the currently focused window using Win32 SendInput.
/// This is the core of "speak → type in any app".
use std::ffi::CStr;

// ── Public FFI entry-point ────────────────────────────────────────────────────

/// Type a UTF-8 string into the currently focused application.
/// Uses SendInput with KEYEVENTF_UNICODE so it works in any app.
/// Returns 1 on success, 0 on failure.
#[no_mangle]
pub extern "C" fn maya_type_text(text: *const std::os::raw::c_char) -> u8 {
    if text.is_null() {
        return 0;
    }
    let s = unsafe { CStr::from_ptr(text) }
        .to_str()
        .unwrap_or("");
    if s.is_empty() {
        return 1;
    }

    #[cfg(windows)]
    {
        inject_text_windows(s) as u8
    }
    #[cfg(not(windows))]
    {
        // Non-Windows: not supported yet
        let _ = s;
        0
    }
}

/// Get the title of the currently focused window.
/// Returns a heap-allocated C string; caller must free with maya_string_free.
#[no_mangle]
pub extern "C" fn maya_get_focused_window() -> *mut std::os::raw::c_char {
    #[cfg(windows)]
    {
        let title = get_focused_window_title_windows();
        let s = std::ffi::CString::new(title).unwrap_or_default();
        s.into_raw()
    }
    #[cfg(not(windows))]
    {
        std::ffi::CString::new("").unwrap().into_raw()
    }
}

// ── Windows implementation ────────────────────────────────────────────────────

#[cfg(windows)]
fn inject_text_windows(text: &str) -> bool {
    use windows::Win32::UI::Input::KeyboardAndMouse::{
        SendInput, INPUT, INPUT_0, INPUT_KEYBOARD, KEYBDINPUT, KEYEVENTF_KEYUP,
        KEYEVENTF_UNICODE,
    };

    // Build a pair of INPUT events (key-down + key-up) for each UTF-16 code unit.
    // KEYEVENTF_UNICODE bypasses keyboard layout and works in any app.
    let utf16: Vec<u16> = text.encode_utf16().collect();
    let mut inputs: Vec<INPUT> = Vec::with_capacity(utf16.len() * 2);

    for &wchar in &utf16 {
        // Key down
        inputs.push(INPUT {
            r#type: INPUT_KEYBOARD,
            Anonymous: INPUT_0 {
                ki: KEYBDINPUT {
                    wVk: windows::Win32::UI::Input::KeyboardAndMouse::VIRTUAL_KEY(0),
                    wScan: wchar,
                    dwFlags: KEYEVENTF_UNICODE,
                    time: 0,
                    dwExtraInfo: 0,
                },
            },
        });
        // Key up
        inputs.push(INPUT {
            r#type: INPUT_KEYBOARD,
            Anonymous: INPUT_0 {
                ki: KEYBDINPUT {
                    wVk: windows::Win32::UI::Input::KeyboardAndMouse::VIRTUAL_KEY(0),
                    wScan: wchar,
                    dwFlags: KEYEVENTF_UNICODE | KEYEVENTF_KEYUP,
                    time: 0,
                    dwExtraInfo: 0,
                },
            },
        });
    }

    if inputs.is_empty() {
        return true;
    }

    let sent = unsafe {
        SendInput(
            &inputs,
            std::mem::size_of::<INPUT>() as i32,
        )
    };

    sent == inputs.len() as u32
}

#[cfg(windows)]
fn get_focused_window_title_windows() -> String {
    use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowTextW};

    unsafe {
        let hwnd = GetForegroundWindow();
        if hwnd.0.is_null() {
            return String::new();
        }
        let mut buf = [0u16; 512];
        let len = GetWindowTextW(hwnd, &mut buf);
        if len == 0 {
            return String::new();
        }
        String::from_utf16_lossy(&buf[..len as usize])
    }
}
