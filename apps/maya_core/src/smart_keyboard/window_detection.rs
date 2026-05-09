// Window detection and management
//
// Detect active window, get window titles, and manage window properties

use std::os::raw::c_char;
use winapi::um::winuser::{GetForegroundWindow, GetWindowTextA};

/// Get the title of the currently active window
///
/// # Returns
/// Window title as a null-terminated C string
/// Caller must free the returned pointer using free() or similar
pub unsafe fn get_active_window_title() -> *mut c_char {
    let hwnd = GetForegroundWindow();

    if hwnd.is_null() {
        return std::ptr::null_mut();
    }

    let mut buffer = vec![0u8; 256];
    let len = GetWindowTextA(hwnd, buffer.as_mut_ptr() as *mut i8, 256);

    if len > 0 {
        // Convert to Rust String and then back to C string
        let title = String::from_utf8_lossy(&buffer[..len as usize]).to_string();
        let c_str = std::ffi::CString::new(title).unwrap();
        let ptr = c_str.into_raw();
        return ptr;
    }

    std::ptr::null_mut()
}

/// Get handle of the currently active window
pub unsafe fn get_foreground_window_handle() -> *mut std::ffi::c_void {
    GetForegroundWindow() as *mut std::ffi::c_void
}

/// Check if the given window is minimized
pub unsafe fn is_window_minimized(hwnd: *mut std::ffi::c_void) -> bool {
    use winapi::um::winuser::IsIconic;
    IsIconic(hwnd as *mut _) != 0
}

/// Check if the given window is maximized
pub unsafe fn is_window_maximized(hwnd: *mut std::ffi::c_void) -> bool {
    use winapi::um::winuser::{IsZoomed, GetWindowLongA, GWL_STYLE, WS_MAXIMIZE};
    IsZoomed(hwnd as *mut _) != 0
        || (GetWindowLongA(hwnd as *mut _, GWL_STYLE) & WS_MAXIMIZE as i32) != 0
}

/// Bring window to foreground
pub unsafe fn bring_window_to_foreground(hwnd: *mut std::ffi::c_void) -> bool {
    use winapi::um::winuser::SetForegroundWindow;
    SetForegroundWindow(hwnd as *mut _) != 0
}

/// Get list of all window handles (simplified - returns first 100)
pub unsafe fn enumerate_windows() -> Vec<*mut std::ffi::c_void> {
    let mut windows = Vec::new();

    // Simplified implementation - in production, use EnumWindows with callback
    // For now, just return the foreground window
    let hwnd = GetForegroundWindow();
    if !hwnd.is_null() {
        windows.push(hwnd as *mut _);
    }

    windows
}

/// Check if the given window accepts keyboard input
pub unsafe fn can_window_receive_input(hwnd: *mut std::ffi::c_void) -> bool {
    use winapi::um::winuser::{IsWindow, IsWindowEnabled, IsWindowVisible};

    if hwnd.is_null() {
        return false;
    }

    IsWindow(hwnd as *mut _) != 0
        && IsWindowEnabled(hwnd as *mut _) != 0
        && IsWindowVisible(hwnd as *mut _) != 0
}

/// Get currently focused control handle within a window
pub unsafe fn get_focused_control(_hwnd: *mut std::ffi::c_void) -> *mut std::ffi::c_void {
    use winapi::um::winuser::GetFocus;
    GetFocus() as *mut _
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_window_detection() {
        // Test is only meaningful on Windows
        if cfg!(target_os = "windows") {
            unsafe {
                let hwnd = get_foreground_window_handle();
                assert!(!hwnd.is_null());
            }
        }
    }
}
