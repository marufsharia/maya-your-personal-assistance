/// R5: Global Hotkeys + Background Service
///
/// Registers a global hotkey (Ctrl+Space by default) via Win32 RegisterHotKey
/// and exposes pending hotkey events to Flutter through a lock-free queue
/// polled over FFI.
use std::collections::VecDeque;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::thread;
use std::time::Duration;

use once_cell::sync::Lazy;
use parking_lot::Mutex;

// ── Hotkey identifiers ────────────────────────────────────────────────────────

/// Well-known hotkey action names exposed to Flutter.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum HotkeyAction {
    ShowMaya,
    QuickPaste,
    VoiceInput,
    AIAssist,
}

impl HotkeyAction {
    pub fn as_str(&self) -> &'static str {
        match self {
            HotkeyAction::ShowMaya => "show_maya",
            HotkeyAction::QuickPaste => "quick_paste",
            HotkeyAction::VoiceInput => "voice_input",
            HotkeyAction::AIAssist => "ai_assist",
        }
    }

    fn from_id(id: u32) -> Option<Self> {
        match id {
            9001 => Some(HotkeyAction::ShowMaya),
            9002 => Some(HotkeyAction::QuickPaste),
            9003 => Some(HotkeyAction::VoiceInput),
            9004 => Some(HotkeyAction::AIAssist),
            _ => None,
        }
    }

    fn win_id(&self) -> u32 {
        match self {
            HotkeyAction::ShowMaya => 9001,
            HotkeyAction::QuickPaste => 9002,
            HotkeyAction::VoiceInput => 9003,
            HotkeyAction::AIAssist => 9004,
        }
    }
}

// ── Service ───────────────────────────────────────────────────────────────────

pub struct HotkeyService {
    running: Arc<AtomicBool>,
    pending: Arc<Mutex<VecDeque<HotkeyAction>>>,
}

impl HotkeyService {
    pub fn new() -> Self {
        Self {
            running: Arc::new(AtomicBool::new(false)),
            pending: Arc::new(Mutex::new(VecDeque::new())),
        }
    }

    /// Start the background hotkey listener thread.
    pub fn start(&self) {
        if self.running.swap(true, Ordering::SeqCst) {
            return; // already running
        }

        let running = Arc::clone(&self.running);
        let pending = Arc::clone(&self.pending);

        thread::spawn(move || {
            #[cfg(windows)]
            run_windows_hotkey_loop(running, pending);

            #[cfg(not(windows))]
            {
                // Non-Windows: keep thread alive; hotkeys injected via push_event
                while running.load(Ordering::SeqCst) {
                    thread::sleep(Duration::from_millis(100));
                }
                let _ = pending;
            }
        });
    }

    pub fn stop(&self) {
        self.running.store(false, Ordering::SeqCst);
    }

    pub fn is_running(&self) -> bool {
        self.running.load(Ordering::SeqCst)
    }

    /// Pop the next pending hotkey event (FIFO). Returns None if queue is empty.
    pub fn pop_event(&self) -> Option<HotkeyAction> {
        self.pending.lock().pop_front()
    }

    /// Inject a hotkey event (used in tests or non-Windows platforms).
    pub fn push_event(&self, action: HotkeyAction) {
        self.pending.lock().push_back(action);
    }
}

impl Default for HotkeyService {
    fn default() -> Self {
        Self::new()
    }
}

// ── Global singleton ──────────────────────────────────────────────────────────

pub static GLOBAL_HOTKEY_SERVICE: Lazy<HotkeyService> =
    Lazy::new(HotkeyService::new);

// ── Windows implementation ────────────────────────────────────────────────────

#[cfg(windows)]
fn run_windows_hotkey_loop(
    running: Arc<AtomicBool>,
    pending: Arc<Mutex<VecDeque<HotkeyAction>>>,
) {
    use windows::Win32::Foundation::{HWND, LPARAM, LRESULT, WPARAM};
    use windows::Win32::System::LibraryLoader::GetModuleHandleW;
    use windows::Win32::UI::Input::KeyboardAndMouse::{
        RegisterHotKey, UnregisterHotKey, HOT_KEY_MODIFIERS, MOD_CONTROL, MOD_ALT, MOD_SHIFT,
        VIRTUAL_KEY, VK_SPACE, VK_V, VK_R, VK_A,
    };
    use windows::Win32::UI::WindowsAndMessaging::{
        CreateWindowExW, DefWindowProcW, DestroyWindow, DispatchMessageW,
        PeekMessageW, PM_REMOVE, PostQuitMessage,
        RegisterClassW, WINDOW_EX_STYLE, WINDOW_STYLE, WNDCLASSW, WM_DESTROY,
        WM_HOTKEY,
    };
    use windows::core::PCWSTR;

    // Hotkey definitions: (action, modifiers, vkey)
    let hotkeys: &[(HotkeyAction, HOT_KEY_MODIFIERS, VIRTUAL_KEY)] = &[
        (HotkeyAction::ShowMaya,   MOD_CONTROL,                    VK_SPACE),
        (HotkeyAction::QuickPaste, MOD_CONTROL | MOD_SHIFT,        VK_V),
        (HotkeyAction::VoiceInput, MOD_CONTROL | MOD_SHIFT,        VK_R),
        (HotkeyAction::AIAssist,   MOD_CONTROL | MOD_ALT,          VK_A),
    ];

    thread_local! {
        static THREAD_PENDING: std::cell::RefCell<Option<Arc<Mutex<VecDeque<HotkeyAction>>>>> =
            std::cell::RefCell::new(None);
    }

    THREAD_PENDING.with(|p| *p.borrow_mut() = Some(Arc::clone(&pending)));

    unsafe extern "system" fn wnd_proc(
        hwnd: HWND,
        msg: u32,
        wparam: WPARAM,
        lparam: LPARAM,
    ) -> LRESULT {
        if msg == WM_HOTKEY {
            let id = wparam.0 as u32;
            if let Some(action) = HotkeyAction::from_id(id) {
                THREAD_PENDING.with(|p| {
                    if let Some(ref q) = *p.borrow() {
                        q.lock().push_back(action);
                    }
                });
            }
            return LRESULT(0);
        }
        if msg == WM_DESTROY {
            PostQuitMessage(0);
            return LRESULT(0);
        }
        DefWindowProcW(hwnd, msg, wparam, lparam)
    }

    unsafe {
        let hinstance = GetModuleHandleW(None).unwrap_or_default();
        let class_name: Vec<u16> = "MayaHotkeyWnd\0".encode_utf16().collect();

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
            None, None,
            hinstance,
            None,
        ) {
            Ok(h) => h,
            Err(_) => return,
        };

        // Register all hotkeys
        for (action, modifiers, vkey) in hotkeys {
            let _ = RegisterHotKey(hwnd, action.win_id() as i32, *modifiers, vkey.0 as u32);
        }

        let mut msg = windows::Win32::UI::WindowsAndMessaging::MSG::default();
        loop {
            if !running.load(Ordering::SeqCst) {
                break;
            }
            if PeekMessageW(&mut msg, None, 0, 0, PM_REMOVE).as_bool() {
                let _ = DispatchMessageW(&msg);
            } else {
                thread::sleep(Duration::from_millis(50));
            }
        }

        // Unregister hotkeys
        for (action, _, _) in hotkeys {
            let _ = UnregisterHotKey(hwnd, action.win_id() as i32);
        }
        let _ = DestroyWindow(hwnd);
    }
}

// ── Tests ─────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_push_pop_event() {
        let svc = HotkeyService::new();
        assert!(svc.pop_event().is_none());
        svc.push_event(HotkeyAction::ShowMaya);
        svc.push_event(HotkeyAction::QuickPaste);
        assert_eq!(svc.pop_event(), Some(HotkeyAction::ShowMaya));
        assert_eq!(svc.pop_event(), Some(HotkeyAction::QuickPaste));
        assert!(svc.pop_event().is_none());
    }

    #[test]
    fn test_start_stop() {
        let svc = HotkeyService::new();
        assert!(!svc.is_running());
        svc.start();
        assert!(svc.is_running());
        svc.stop();
        assert!(!svc.is_running());
    }

    #[test]
    fn test_action_names() {
        assert_eq!(HotkeyAction::ShowMaya.as_str(), "show_maya");
        assert_eq!(HotkeyAction::QuickPaste.as_str(), "quick_paste");
        assert_eq!(HotkeyAction::VoiceInput.as_str(), "voice_input");
        assert_eq!(HotkeyAction::AIAssist.as_str(), "ai_assist");
    }
}
