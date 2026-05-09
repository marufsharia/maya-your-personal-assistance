// FFI Bridge - Safe FFI-compatible interfaces for Flutter
//
// This module provides safe, FFI-compatible functions that can be called
// from Flutter through the dart:ffi library.

use crate::smart_keyboard::input_injection;
use crate::smart_keyboard::window_detection;
use crate::smart_keyboard::keyboard_layout;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

/// FFI: Send text to active window
///
/// # Arguments
/// * `text_ptr` - Pointer to null-terminated UTF-8 string
/// * `delay_ms` - Delay in milliseconds between keystrokes
///
/// # Returns
/// Number of characters successfully injected
///
/// # Safety
/// - `text_ptr` must be a valid pointer to a null-terminated string
/// - This function is only safe on Windows
#[no_mangle]
pub unsafe extern "C" fn smart_keyboard_send_input(
    text_ptr: *const c_char,
    delay_ms: u32,
) -> u32 {
    if text_ptr.is_null() {
        return 0;
    }

    match CStr::from_ptr(text_ptr).to_str() {
        Ok(text) => input_injection::inject_text(text, delay_ms),
        Err(_) => 0,
    }
}

/// FFI: Get active window title
///
/// # Returns
/// Pointer to null-terminated string with window title
/// Caller must free this pointer
///
/// # Safety
/// Returns a valid C string pointer
#[no_mangle]
pub unsafe extern "C" fn smart_keyboard_get_active_window_title() -> *mut c_char {
    window_detection::get_active_window_title()
}

/// FFI: Inject a single key
///
/// # Arguments
/// * `key_code` - Virtual key code
/// * `flags` - Key flags
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_inject_key(key_code: u32, flags: u32) -> u32 {
    unsafe { input_injection::inject_key(key_code, flags) }
}

/// FFI: Inject Ctrl+key shortcut
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_send_ctrl_shortcut(key_code: u32) -> u32 {
    unsafe { input_injection::inject_ctrl_shortcut(key_code) }
}

/// FFI: Delete last character (Backspace)
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_delete_last() -> u32 {
    unsafe { input_injection::delete_last_char() }
}

/// FFI: Press Enter
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_press_enter() -> u32 {
    unsafe { input_injection::press_enter() }
}

/// FFI: Press Tab
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_press_tab() -> u32 {
    unsafe { input_injection::press_tab() }
}

/// FFI: Set keyboard layout
///
/// # Arguments
/// * `layout_code_ptr` - Pointer to null-terminated layout code string (e.g., "en", "bn")
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub unsafe extern "C" fn smart_keyboard_set_layout(layout_code_ptr: *const c_char) -> u32 {
    if layout_code_ptr.is_null() {
        return 0;
    }

    match CStr::from_ptr(layout_code_ptr).to_str() {
        Ok(code) => {
            let layout = keyboard_layout::KeyboardLayout::from_code(code);
            if keyboard_layout::set_keyboard_layout(layout) {
                1
            } else {
                0
            }
        }
        Err(_) => 0,
    }
}

/// FFI: Get current keyboard layout
///
/// # Returns
/// Pointer to null-terminated string with current layout code
/// Caller must free this pointer
#[no_mangle]
pub unsafe extern "C" fn smart_keyboard_get_active_language() -> *mut c_char {
    let layout = keyboard_layout::get_current_keyboard_layout();
    match CString::new(layout) {
        Ok(cs) => cs.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

/// FFI: Free string allocated by this module
///
/// # Safety
/// Pointer must have been allocated by this module
#[no_mangle]
pub unsafe extern "C" fn smart_keyboard_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        let _ = CString::from_raw(ptr);
    }
}

/// FFI: Delete next character (Delete key)
///
/// # Returns
/// 1 if successful, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_delete_next() -> u32 {
    unsafe { input_injection::delete_next_char() }
}

/// FFI: Check if current window can receive input
///
/// # Returns
/// 1 if window is valid and can receive input, 0 otherwise
#[no_mangle]
pub extern "C" fn smart_keyboard_can_inject_input() -> u32 {
    unsafe {
        let hwnd = window_detection::get_foreground_window_handle();
        if window_detection::can_window_receive_input(hwnd) {
            1
        } else {
            0
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_ffi_null_handling() {
        unsafe {
            // Test null pointer handling
            let result = smart_keyboard_send_input(std::ptr::null(), 0);
            assert_eq!(result, 0);
        }
    }
}
