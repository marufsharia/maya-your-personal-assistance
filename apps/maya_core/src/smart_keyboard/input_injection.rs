// Input injection - Send text and keys to active application
//
// Uses Windows SendInput API to inject keyboard input into the currently
// active window. Supports delays between keystrokes for better compatibility.

use std::thread;
use std::time::Duration;
use winapi::um::winuser::{
    SendInput, INPUT, INPUT_KEYBOARD, KEYEVENTF_KEYUP, VK_BACK, VK_DELETE,
    VK_RETURN, VK_SPACE, VK_TAB,
};

/// Inject text into the currently active application
///
/// # Arguments
/// * `text` - The text to inject
/// * `delay_ms` - Delay in milliseconds between keystrokes
///
/// # Returns
/// Number of inputs successfully sent
///
/// # Safety
/// This function uses raw pointers for the Windows API.
/// It should only be called from Flutter through FFI.
pub unsafe fn inject_text(text: &str, delay_ms: u32) -> u32 {
    let mut input_count = 0;

    for ch in text.chars() {
        if input_count > 0 && delay_ms > 0 {
            thread::sleep(Duration::from_millis(delay_ms as u64));
        }

        match ch {
            '\n' => {
                inject_key(VK_RETURN as u32, 0);
                input_count += 1;
            }
            '\t' => {
                inject_key(VK_TAB as u32, 0);
                input_count += 1;
            }
            ' ' => {
                inject_key(VK_SPACE as u32, 0);
                input_count += 1;
            }
            _ => {
                // For regular characters, use WM_CHAR message
                // This approach is more reliable for Unicode text
                if let Some(code) = char_to_vk(ch) {
                    inject_key(code as u32, 0);
                    input_count += 1;
                }
            }
        }
    }

    input_count
}

/// Inject a single key press
///
/// # Arguments
/// * `key_code` - Virtual key code
/// * `flags` - Key flags (e.g., KEYEVENTF_KEYUP for key release)
///
/// # Returns
/// Number of inputs successfully sent (1 or 0)
pub unsafe fn inject_key(key_code: u32, flags: u32) -> u32 {
    let mut input: INPUT = std::mem::zeroed();
    input.type_ = INPUT_KEYBOARD;

    {
        let ki = input.u.ki_mut();
        ki.wVk = key_code as u16;
        ki.wScan = 0;
        ki.dwFlags = flags;
        ki.time = 0;
        ki.dwExtraInfo = 0;
    }

    // Key down
    let sent_down = SendInput(1, &mut input as *mut _, std::mem::size_of::<INPUT>() as i32);
    if sent_down == 0 {
        return 0;
    }

    // Small delay between key down and key up
    thread::sleep(Duration::from_millis(10));

    {
        let ki = input.u.ki_mut();
        ki.dwFlags = flags | KEYEVENTF_KEYUP;
    }

    SendInput(1, &mut input as *mut _, std::mem::size_of::<INPUT>() as i32)
}

/// Inject a Ctrl+key shortcut using a single SendInput batch.
///
/// This keeps modifier state scoped to the shortcut and avoids leaving Ctrl
/// stuck down if an app swallows one of the events.
pub unsafe fn inject_ctrl_shortcut(key_code: u32) -> u32 {
    use winapi::um::winuser::VK_CONTROL;

    fn key_input(vk: u32, key_up: bool) -> INPUT {
        let mut input: INPUT = unsafe { std::mem::zeroed() };
        input.type_ = INPUT_KEYBOARD;
        {
            let ki = unsafe { input.u.ki_mut() };
            ki.wVk = vk as u16;
            ki.wScan = 0;
            ki.dwFlags = if key_up { KEYEVENTF_KEYUP } else { 0 };
            ki.time = 0;
            ki.dwExtraInfo = 0;
        }
        input
    }

    let mut inputs = [
        key_input(VK_CONTROL as u32, false),
        key_input(key_code, false),
        key_input(key_code, true),
        key_input(VK_CONTROL as u32, true),
    ];

    let sent = SendInput(
        inputs.len() as u32,
        inputs.as_mut_ptr(),
        std::mem::size_of::<INPUT>() as i32,
    );

    if sent == inputs.len() as u32 { 1 } else { 0 }
}

/// Delete last character using backspace
pub unsafe fn delete_last_char() -> u32 {
    inject_key(VK_BACK as u32, 0)
}

/// Delete next character using delete key
pub unsafe fn delete_next_char() -> u32 {
    inject_key(VK_DELETE as u32, 0)
}

/// Press Enter key
pub unsafe fn press_enter() -> u32 {
    inject_key(VK_RETURN as u32, 0)
}

/// Press Tab key
pub unsafe fn press_tab() -> u32 {
    inject_key(VK_TAB as u32, 0)
}

/// Convert character to virtual key code
/// For now, returns ASCII codes. Extended Unicode support would require
/// different approach using WM_CHAR instead of SendInput
fn char_to_vk(ch: char) -> Option<u8> {
    match ch {
        'A'..='Z' | 'a'..='z' => Some(ch.to_ascii_uppercase() as u8),
        '0'..='9' => Some(ch as u8),
        '!' => Some(0x31), // Shift + 1
        '@' => Some(0x32), // Shift + 2
        '#' => Some(0x33), // Shift + 3
        '$' => Some(0x34), // Shift + 4
        '%' => Some(0x35), // Shift + 5
        '^' => Some(0x36), // Shift + 6
        '&' => Some(0x37), // Shift + 7
        '*' => Some(0x38), // Shift + 8
        '(' => Some(0x39), // Shift + 9
        ')' => Some(0x30), // Shift + 0
        '-' => Some(0xBD), // Minus
        '=' => Some(0xBB), // Plus
        '[' => Some(0xDB), // Left bracket
        ']' => Some(0xDD), // Right bracket
        ';' => Some(0xBA), // Semicolon
        ':' => Some(0xBA), // Shift + semicolon
        '\'' => Some(0xDE), // Quote
        ',' => Some(0xBC), // Comma
        '.' => Some(0xBE), // Period
        '/' => Some(0xBF), // Slash
        '\\' => Some(0xDC), // Backslash
        '`' => Some(0xC0), // Backtick
        ' ' => Some(VK_SPACE as u8),
        '\n' => Some(VK_RETURN as u8),
        '\t' => Some(VK_TAB as u8),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_char_to_vk() {
        assert_eq!(char_to_vk('A'), Some(b'A'));
        assert_eq!(char_to_vk('5'), Some(b'5'));
        assert_eq!(char_to_vk(' '), Some(VK_SPACE as u8));
        assert_eq!(char_to_vk('!'), Some(0x31));
        assert!(char_to_vk('€').is_none());
    }
}
