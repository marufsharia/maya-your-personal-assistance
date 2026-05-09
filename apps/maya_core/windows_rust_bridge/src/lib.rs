#![allow(non_snake_case)]

use std::ffi::CStr;
use std::os::raw::c_char;
use std::ptr;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;

use winapi::shared::minwindef::{LPARAM, LRESULT, WPARAM, UINT};
use winapi::shared::windef::HWND;
use winapi::um::libloaderapi::GetModuleHandleW;
use winapi::um::winnt::HINSTANCE;
use winapi::um::processthreadsapi::GetCurrentThreadId;
use winapi::um::synchapi::Sleep;
use winapi::um::winuser::*;

static WINDOW_HWND: AtomicUsize = AtomicUsize::new(0);

const WM_MAYA_RUST_DATA: UINT = winapi::um::winuser::WM_APP + 1;
const ID_BUTTON_KEYBOARD: i32 = 1001;
const ID_BUTTON_OTHER: i32 = 1002;

// Callback type for button click events: takes button_id and optional data
type ButtonCallback = extern "C" fn(button_id: i32, data: *const c_char);
static mut BUTTON_CALLBACK: Option<ButtonCallback> = None;
static PREV_FOREGROUND: AtomicUsize = AtomicUsize::new(0);

fn to_wstring(s: &str) -> Vec<u16> {
    use std::os::windows::ffi::OsStrExt;
    std::ffi::OsStr::new(s)
        .encode_wide()
        .chain(std::iter::once(0))
        .collect()
}

unsafe extern "system" fn wndproc(hwnd: HWND, msg: UINT, _wparam: WPARAM, lparam: LPARAM) -> LRESULT {
    match msg {
        WM_SETFOCUS => {
            // When our window gets focus, remember the previous foreground window
            let prev = unsafe { GetForegroundWindow() };
            if !prev.is_null() {
                PREV_FOREGROUND.store(prev as usize, Ordering::SeqCst);
            }
            0
        }
        WM_COMMAND => {
            // Extract control id from wParam low word
            let id = (_wparam as u32 & 0xffff) as i32;
            if id == ID_BUTTON_KEYBOARD {
                // Try to restore focus to the previously active window (or a visible one below us)
                let mut target_hwnd: HWND = ptr::null_mut();
                let self_hwnd = hwnd;
                println!("[RustWindow] Keyboard button pressed; self hwnd={:?}", self_hwnd);
                // Prefer the previously stored foreground if still valid
                let prev_usize = PREV_FOREGROUND.load(Ordering::SeqCst);
                if prev_usize != 0 {
                    let candidate = prev_usize as HWND;
                    if !candidate.is_null() && IsWindow(candidate) != 0 {
                        target_hwnd = candidate;
                        println!("[RustWindow] Using stored foreground hwnd={:?}", target_hwnd);
                    }
                }
                // If we don't have a valid previous hwnd, walk the z-order to find a visible window below us
                if target_hwnd.is_null() {
                    let mut walk = GetWindow(hwnd, GW_HWNDPREV);
                    while !walk.is_null() {
                        if IsWindowVisible(walk) != 0 && IsWindowEnabled(walk) != 0 {
                            target_hwnd = walk;
                            println!("[RustWindow] Selected z-order fallback hwnd={:?}", target_hwnd);
                            break;
                        }
                        walk = GetWindow(walk, GW_HWNDPREV);
                    }
                }

                println!("[RustWindow] Final target hwnd={:?}", target_hwnd);

                // If we found a target, attach thread input and set it as foreground
                if !target_hwnd.is_null() {
                    let cur_tid = unsafe { GetCurrentThreadId() };
                    let mut target_tid: u32 = 0;
                    let target_tid_ret = unsafe { GetWindowThreadProcessId(target_hwnd, &mut target_tid) };
                    println!("[RustWindow] current_tid={}, target_tid={}, GetWindowThreadProcessId_ret={}", cur_tid, target_tid, target_tid_ret);
                    if target_tid != 0 {
                        let attach_result = unsafe { AttachThreadInput(cur_tid, target_tid, 1) };
                        println!("[RustWindow] AttachThreadInput(attach)={}", attach_result);
                        let foreground_result = unsafe { SetForegroundWindow(target_hwnd) };
                        println!("[RustWindow] SetForegroundWindow={}", foreground_result);
                        let focus_result = unsafe { SetFocus(target_hwnd) };
                        println!("[RustWindow] SetFocus={:?}", focus_result);
                        // small pause to ensure the target processes focus change before sending input
                        unsafe { Sleep(50) };
                        let detach_result = unsafe { AttachThreadInput(cur_tid, target_tid, 0) };
                        println!("[RustWindow] AttachThreadInput(detach)={}", detach_result);
                    } else {
                        println!("[RustWindow] No target thread id available; skipping focus attach");
                    }
                } else {
                    println!("[RustWindow] No target window found for keyboard input");
                }

                // Invoke typing routine with test text
                let test_text = "Hello from Rust Window";
                let text_cstr = std::ffi::CString::new(test_text).unwrap_or_default();
                println!("[RustWindow] Sending text via maya_type_text: {}", test_text);
                crate::maya_type_text(text_cstr.as_ptr());

                let s = b"button:keyboard";
                let _ = send_data_bytes(s.as_ptr(), s.len());
                // Call callback if set
                if let Some(cb) = BUTTON_CALLBACK {
                    let event_msg = std::ffi::CString::new("keyboard").unwrap_or_default();
                    cb(ID_BUTTON_KEYBOARD, event_msg.as_ptr());
                }
            } else if id == ID_BUTTON_OTHER {
                let s = b"button:other";
                let _ = send_data_bytes(s.as_ptr(), s.len());
                // Call callback if set
                if let Some(cb) = BUTTON_CALLBACK {
                    let event_msg = std::ffi::CString::new("other").unwrap_or_default();
                    cb(ID_BUTTON_OTHER, event_msg.as_ptr());
                }
            }
            return 0;
        }
        WM_MAYA_RUST_DATA => {
            if lparam == 0 {
                return 0;
            }
            let ptr = lparam as *mut Vec<u8>;
            if ptr.is_null() {
                return 0;
            }
            let boxed_vec = Box::from_raw(ptr);
            if let Ok(s) = std::str::from_utf8(&*boxed_vec) {
                println!("Rust window received (WM_MAYA_RUST_DATA): {}", s);
                // Update window title to show last message received
                let title = format!("Maya Rust Window - {}", s);
                let title_wide = to_wstring(&title);
                SetWindowTextW(hwnd, title_wide.as_ptr());
            }
            0
        }
        WM_COPYDATA => {
            let pcds = lparam as *const COPYDATASTRUCT;
            if !pcds.is_null() {
                let cds = &*pcds;
                let data_ptr = cds.lpData as *const u8;
                let len = cds.cbData as usize;
                if !data_ptr.is_null() && len > 0 {
                    let slice = std::slice::from_raw_parts(data_ptr, len);
                    if let Ok(s) = std::str::from_utf8(slice) {
                        println!("Rust window received (WM_COPYDATA): {}", s);
                    }
                }
            }
            0
        }
        WM_DESTROY => {
            PostQuitMessage(0);
            0
        }
        _ => DefWindowProcW(hwnd, msg, _wparam, lparam),
    }
}

#[no_mangle]
pub extern "C" fn create_rust_window() -> i32 {
    let _ = std::panic::catch_unwind(|| {
        thread::spawn(|| unsafe {
            let hinstance = GetModuleHandleW(ptr::null());
            let class_name = to_wstring("MayaRustWindowClass");

            let wnd_class = WNDCLASSEXW {
                cbSize: std::mem::size_of::<WNDCLASSEXW>() as u32,
                style: CS_HREDRAW | CS_VREDRAW,
                lpfnWndProc: Some(wndproc),
                cbClsExtra: 0,
                cbWndExtra: 0,
                hInstance: hinstance as HINSTANCE,
                hIcon: ptr::null_mut(),
                hCursor: LoadCursorW(ptr::null_mut(), IDC_ARROW),
                hbrBackground: (COLOR_WINDOW + 1) as HBRUSH,
                lpszMenuName: ptr::null(),
                lpszClassName: class_name.as_ptr(),
                hIconSm: ptr::null_mut(),
            };

            RegisterClassExW(&wnd_class);

            let window_name = to_wstring("Maya Rust Window");
            let hwnd = CreateWindowExW(
                0,
                class_name.as_ptr(),
                window_name.as_ptr(),
                WS_OVERLAPPEDWINDOW | WS_VISIBLE,
                CW_USEDEFAULT,
                CW_USEDEFAULT,
                400,
                300,
                ptr::null_mut(),
                ptr::null_mut(),
                hinstance as HINSTANCE,
                ptr::null_mut(),
            );

            if hwnd.is_null() {
                return;
            }

            WINDOW_HWND.store(hwnd as usize, Ordering::SeqCst);
            // Create child buttons: Keyboard and Other
            let btn_class = to_wstring("BUTTON");
            let btn_text1 = to_wstring("Keyboard");
            let btn_text2 = to_wstring("Other");

            // Left, Top, Width, Height
            let _ = CreateWindowExW(
                0,
                btn_class.as_ptr(),
                btn_text1.as_ptr(),
                WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
                10,
                10,
                100,
                30,
                hwnd,
                ID_BUTTON_KEYBOARD as HMENU,
                hinstance as HINSTANCE,
                ptr::null_mut(),
            );

            let _ = CreateWindowExW(
                0,
                btn_class.as_ptr(),
                btn_text2.as_ptr(),
                WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
                120,
                10,
                100,
                30,
                hwnd,
                ID_BUTTON_OTHER as HMENU,
                hinstance as HINSTANCE,
                ptr::null_mut(),
            );

            let mut msg = std::mem::zeroed();
            while GetMessageW(&mut msg, ptr::null_mut(), 0, 0) > 0 {
                TranslateMessage(&msg);
                DispatchMessageW(&msg);
            }
        });
    });

    0
}

/// Send UTF-8 bytes to the created Rust window.
/// Copies bytes into a Box<Vec<u8>> and posts a message to the window thread.
/// The window proc takes ownership and frees the memory after processing.
/// Safe for arbitrary payload sizes limited only by process memory.
#[no_mangle]
pub extern "C" fn send_data_bytes(ptr: *const u8, len: usize) -> i32 {
    unsafe {
        if ptr.is_null() || len == 0 {
            return -1;
        }
        let hwnd_usize = WINDOW_HWND.load(Ordering::SeqCst);
        if hwnd_usize == 0 {
            return -2; // Window not created
        }
        let slice = std::slice::from_raw_parts(ptr, len);
        let boxed_vec = Box::new(slice.to_vec());
        let raw = Box::into_raw(boxed_vec) as LPARAM;
        let hwnd = hwnd_usize as HWND;
        if PostMessageW(hwnd, WM_MAYA_RUST_DATA, 0, raw) == 0 {
            let _ = Box::from_raw(raw as *mut Vec<u8>);
            return -3; // PostMessage failed
        }
        0
    }
}

/// Backwards-compatible helper accepting a C string.
#[no_mangle]
pub extern "C" fn send_data(s: *const c_char) -> i32 {
    unsafe {
        if s.is_null() {
            return -1;
        }
        let c = CStr::from_ptr(s);
        if let Ok(str_slice) = c.to_str() {
            return send_data_bytes(str_slice.as_ptr(), str_slice.len());
        }
        -3
    }
}

/// Register a callback to be invoked when buttons are clicked.
/// The callback will be called with the button ID and event data.
/// Pass null to unregister.
#[no_mangle]
pub extern "C" fn set_button_callback(callback: Option<ButtonCallback>) -> i32 {
    unsafe {
        BUTTON_CALLBACK = callback;
        1 // Success
    }
}
