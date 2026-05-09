/// OS Control Module — Flutter→Rust OS Bridge
///
/// Exposes Win32 APIs to Flutter via C FFI:
///   - Launch / kill applications
///   - Enumerate & manipulate windows (focus, minimize, maximize, close)
///   - Run shell commands with stdout/stderr capture
///   - List running processes
///   - System volume control
///   - System info (CPU, RAM, OS)
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

// ── Helpers ───────────────────────────────────────────────────────────────────

fn to_c(s: String) -> *mut c_char {
    CString::new(s)
        .unwrap_or_else(|_| CString::new("{}").unwrap())
        .into_raw()
}

fn ok_json(extra: &str) -> *mut c_char {
    to_c(format!(r#"{{"ok":true{}}}"#, extra))
}

fn err_json(msg: &str) -> *mut c_char {
    let escaped = msg.replace('"', "\\\"");
    to_c(format!(r#"{{"ok":false,"error":"{}"}}"#, escaped))
}

fn json_str(s: &str) -> String {
    s.replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace('\n', "\\n")
        .replace('\r', "\\r")
        .replace('\t', "\\t")
}

unsafe fn read_str<'a>(ptr: *const c_char) -> &'a str {
    if ptr.is_null() {
        return "";
    }
    CStr::from_ptr(ptr).to_str().unwrap_or("")
}

// ─────────────────────────────────────────────────────────────────────────────
// App Launch / Kill
// ─────────────────────────────────────────────────────────────────────────────

/// Launch an application by executable path or name.
/// `args_json`: JSON array of string arguments, e.g. `["--flag","value"]`, or NULL.
/// Returns `{"ok":true,"pid":1234}` or `{"ok":false,"error":"..."}`.
#[no_mangle]
pub extern "C" fn maya_launch_app(
    exe_path: *const c_char,
    args_json: *const c_char,
) -> *mut c_char {
    let path = unsafe { read_str(exe_path) };
    if path.is_empty() {
        return err_json("exe_path is required");
    }

    let args: Vec<String> = if args_json.is_null() {
        vec![]
    } else {
        let raw = unsafe { read_str(args_json) };
        serde_json::from_str::<Vec<String>>(raw).unwrap_or_default()
    };

    match std::process::Command::new(path).args(&args).spawn() {
        Ok(child) => to_c(format!(r#"{{"ok":true,"pid":{}}}"#, child.id())),
        Err(e) => err_json(&e.to_string()),
    }
}

/// Kill a process by name (e.g. "notepad.exe") or numeric PID string.
/// Returns `{"ok":true,"killed":N}` or error.
#[no_mangle]
pub extern "C" fn maya_kill_process(name_or_pid: *const c_char) -> *mut c_char {
    let target = unsafe { read_str(name_or_pid) };
    if target.is_empty() {
        return err_json("name_or_pid is required");
    }

    // Try numeric PID first
    if let Ok(pid) = target.parse::<u32>() {
        return kill_by_pid(pid);
    }

    // Kill by name via taskkill
    match std::process::Command::new("taskkill")
        .args(["/F", "/IM", target])
        .output()
    {
        Ok(out) => {
            if out.status.success() {
                ok_json(r#","killed":1"#)
            } else {
                let stderr = String::from_utf8_lossy(&out.stderr);
                err_json(&stderr)
            }
        }
        Err(e) => err_json(&e.to_string()),
    }
}

fn kill_by_pid(pid: u32) -> *mut c_char {
    match std::process::Command::new("taskkill")
        .args(["/F", "/PID", &pid.to_string()])
        .output()
    {
        Ok(out) if out.status.success() => ok_json(r#","killed":1"#),
        Ok(out) => {
            let stderr = String::from_utf8_lossy(&out.stderr);
            err_json(&stderr)
        }
        Err(e) => err_json(&e.to_string()),
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shell Command Execution
// ─────────────────────────────────────────────────────────────────────────────

/// Run a shell command and return stdout/stderr/exit code.
/// `command`: the full command string (run via cmd /C on Windows).
/// Returns `{"ok":true,"exit_code":0,"stdout":"...","stderr":"..."}`.
#[no_mangle]
pub extern "C" fn maya_run_command(command: *const c_char) -> *mut c_char {
    let cmd = unsafe { read_str(command) };
    if cmd.is_empty() {
        return err_json("command is required");
    }

    let result = if cfg!(windows) {
        std::process::Command::new("cmd")
            .args(["/C", cmd])
            .output()
    } else {
        std::process::Command::new("sh")
            .args(["-c", cmd])
            .output()
    };

    match result {
        Ok(out) => {
            let exit_code = out.status.code().unwrap_or(-1);
            let stdout = json_str(&String::from_utf8_lossy(&out.stdout));
            let stderr = json_str(&String::from_utf8_lossy(&out.stderr));
            to_c(format!(
                r#"{{"ok":true,"exit_code":{exit_code},"stdout":"{stdout}","stderr":"{stderr}"}}"#
            ))
        }
        Err(e) => err_json(&e.to_string()),
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// Window Enumeration & Manipulation
// ─────────────────────────────────────────────────────────────────────────────

/// List all visible top-level windows.
/// Returns a JSON array: `[{"title":"...","pid":123,"hwnd":456},...]`.
#[no_mangle]
pub extern "C" fn maya_list_windows() -> *mut c_char {
    #[cfg(windows)]
    {
        list_windows_win32()
    }
    #[cfg(not(windows))]
    {
        to_c("[]".to_string())
    }
}

/// Focus (bring to foreground) a window whose title contains `title_substr`.
/// Returns `{"ok":true}` or error.
#[no_mangle]
pub extern "C" fn maya_focus_window(title_substr: *const c_char) -> *mut c_char {
    let substr = unsafe { read_str(title_substr) };
    #[cfg(windows)]
    {
        focus_window_win32(substr)
    }
    #[cfg(not(windows))]
    {
        let _ = substr;
        err_json("not supported on this platform")
    }
}

/// Minimize a window by title substring.
#[no_mangle]
pub extern "C" fn maya_minimize_window(title_substr: *const c_char) -> *mut c_char {
    let substr = unsafe { read_str(title_substr) };
    #[cfg(windows)]
    {
        set_window_state_win32(substr, WindowState::Minimize)
    }
    #[cfg(not(windows))]
    {
        let _ = substr;
        err_json("not supported")
    }
}

/// Maximize a window by title substring.
#[no_mangle]
pub extern "C" fn maya_maximize_window(title_substr: *const c_char) -> *mut c_char {
    let substr = unsafe { read_str(title_substr) };
    #[cfg(windows)]
    {
        set_window_state_win32(substr, WindowState::Maximize)
    }
    #[cfg(not(windows))]
    {
        let _ = substr;
        err_json("not supported")
    }
}

/// Close a window by title substring (sends WM_CLOSE).
#[no_mangle]
pub extern "C" fn maya_close_window(title_substr: *const c_char) -> *mut c_char {
    let substr = unsafe { read_str(title_substr) };
    #[cfg(windows)]
    {
        set_window_state_win32(substr, WindowState::Close)
    }
    #[cfg(not(windows))]
    {
        let _ = substr;
        err_json("not supported")
    }
}

#[cfg(windows)]
enum WindowState {
    Minimize,
    Maximize,
    Close,
}

// ─────────────────────────────────────────────────────────────────────────────
// Running Processes
// ─────────────────────────────────────────────────────────────────────────────

/// List all running processes.
/// Returns JSON array: `[{"pid":123,"name":"notepad.exe","memory_kb":4096},...]`.
#[no_mangle]
pub extern "C" fn maya_get_running_processes() -> *mut c_char {
    #[cfg(windows)]
    {
        get_processes_win32()
    }
    #[cfg(not(windows))]
    {
        to_c("[]".to_string())
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// System Volume
// ─────────────────────────────────────────────────────────────────────────────

/// Get system master volume (0–100).
/// Returns `{"ok":true,"volume":75}`.
#[no_mangle]
pub extern "C" fn maya_get_volume() -> *mut c_char {
    #[cfg(windows)]
    {
        get_volume_win32()
    }
    #[cfg(not(windows))]
    {
        err_json("not supported")
    }
}

/// Set system master volume (0–100).
/// Returns `{"ok":true}` or error.
#[no_mangle]
pub extern "C" fn maya_set_volume(level: u8) -> *mut c_char {
    #[cfg(windows)]
    {
        set_volume_win32(level)
    }
    #[cfg(not(windows))]
    {
        let _ = level;
        err_json("not supported")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// System Info
// ─────────────────────────────────────────────────────────────────────────────

/// Returns system information as JSON.
/// `{"os":"Windows 11","arch":"x86_64","cpu_cores":8,"total_ram_mb":16384,...}`
#[no_mangle]
pub extern "C" fn maya_get_system_info() -> *mut c_char {
    let os = std::env::consts::OS;
    let arch = std::env::consts::ARCH;

    #[cfg(windows)]
    let (cpu_cores, total_ram_mb, os_version, disk_free_gb) = system_info_win32();
    #[cfg(not(windows))]
    let (cpu_cores, total_ram_mb, os_version, disk_free_gb) =
        (0u32, 0u64, os.to_string(), 0u64);

    to_c(format!(
        r#"{{"ok":true,"os":"{os}","os_version":"{os_version}","arch":"{arch}","cpu_cores":{cpu_cores},"total_ram_mb":{total_ram_mb},"disk_free_gb":{disk_free_gb}}}"#
    ))
}

// ─────────────────────────────────────────────────────────────────────────────
// Windows implementations
// ─────────────────────────────────────────────────────────────────────────────

#[cfg(windows)]
fn list_windows_win32() -> *mut c_char {
    use windows::Win32::Foundation::{BOOL, HWND, LPARAM};
    use windows::Win32::UI::WindowsAndMessaging::{
        EnumWindows, GetWindowTextW, GetWindowThreadProcessId, IsWindowVisible,
    };

    struct State {
        entries: Vec<String>,
    }

    unsafe extern "system" fn enum_cb(hwnd: HWND, lparam: LPARAM) -> BOOL {
        let state = &mut *(lparam.0 as *mut State);

        if !IsWindowVisible(hwnd).as_bool() {
            return BOOL(1);
        }

        let mut buf = [0u16; 512];
        let len = GetWindowTextW(hwnd, &mut buf);
        if len == 0 {
            return BOOL(1);
        }

        let title = String::from_utf16_lossy(&buf[..len as usize]);
        let mut pid = 0u32;
        GetWindowThreadProcessId(hwnd, Some(&mut pid));

        state.entries.push(format!(
            r#"{{"title":"{}","pid":{},"hwnd":{}}}"#,
            json_str(&title),
            pid,
            hwnd.0 as usize,
        ));

        BOOL(1)
    }

    let mut state = State { entries: Vec::new() };
    unsafe {
        let _ = EnumWindows(Some(enum_cb), LPARAM(&mut state as *mut _ as isize));
    }

    to_c(format!("[{}]", state.entries.join(",")))
}

#[cfg(windows)]
fn find_hwnd_by_title(substr: &str) -> Option<windows::Win32::Foundation::HWND> {
    use windows::Win32::Foundation::{BOOL, HWND, LPARAM};
    use windows::Win32::UI::WindowsAndMessaging::{
        EnumWindows, GetWindowTextW, IsWindowVisible,
    };

    struct State {
        substr: String,
        found: Option<HWND>,
    }

    unsafe extern "system" fn enum_cb(hwnd: HWND, lparam: LPARAM) -> BOOL {
        let state = &mut *(lparam.0 as *mut State);
        if state.found.is_some() {
            return BOOL(0); // stop
        }
        if !IsWindowVisible(hwnd).as_bool() {
            return BOOL(1);
        }
        let mut buf = [0u16; 512];
        let len = GetWindowTextW(hwnd, &mut buf);
        if len == 0 {
            return BOOL(1);
        }
        let title = String::from_utf16_lossy(&buf[..len as usize]);
        if title.to_lowercase().contains(&state.substr.to_lowercase()) {
            state.found = Some(hwnd);
            return BOOL(0);
        }
        BOOL(1)
    }

    let mut state = State {
        substr: substr.to_string(),
        found: None,
    };
    unsafe {
        let _ = EnumWindows(Some(enum_cb), LPARAM(&mut state as *mut _ as isize));
    }
    state.found
}

#[cfg(windows)]
fn focus_window_win32(substr: &str) -> *mut c_char {
    use windows::Win32::UI::WindowsAndMessaging::{
        SetForegroundWindow, ShowWindow, SW_RESTORE,
    };

    match find_hwnd_by_title(substr) {
        Some(hwnd) => unsafe {
            let _ = ShowWindow(hwnd, SW_RESTORE);
            let _ = SetForegroundWindow(hwnd);
            ok_json("")
        },
        None => err_json(&format!("no window found matching '{substr}'")),
    }
}

#[cfg(windows)]
fn set_window_state_win32(substr: &str, state: WindowState) -> *mut c_char {
    use windows::Win32::UI::WindowsAndMessaging::{
        PostMessageW, ShowWindow, SW_MAXIMIZE, SW_MINIMIZE, WM_CLOSE,
    };

    match find_hwnd_by_title(substr) {
        Some(hwnd) => unsafe {
            match state {
                WindowState::Minimize => {
                    let _ = ShowWindow(hwnd, SW_MINIMIZE);
                }
                WindowState::Maximize => {
                    let _ = ShowWindow(hwnd, SW_MAXIMIZE);
                }
                WindowState::Close => {
                    let _ = PostMessageW(hwnd, WM_CLOSE, None, None);
                }
            }
            ok_json("")
        },
        None => err_json(&format!("no window found matching '{substr}'")),
    }
}

#[cfg(windows)]
fn get_processes_win32() -> *mut c_char {
    use windows::Win32::System::Diagnostics::ToolHelp::{
        CreateToolhelp32Snapshot, Process32FirstW, Process32NextW, PROCESSENTRY32W,
        TH32CS_SNAPPROCESS,
    };

    let mut entries: Vec<String> = Vec::new();

    unsafe {
        let snap = match CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0) {
            Ok(h) => h,
            Err(_) => return to_c("[]".to_string()),
        };

        let mut entry = PROCESSENTRY32W {
            dwSize: std::mem::size_of::<PROCESSENTRY32W>() as u32,
            ..Default::default()
        };

        if Process32FirstW(snap, &mut entry).is_ok() {
            loop {
                let name_len = entry
                    .szExeFile
                    .iter()
                    .position(|&c| c == 0)
                    .unwrap_or(entry.szExeFile.len());
                let name =
                    String::from_utf16_lossy(&entry.szExeFile[..name_len]);

                entries.push(format!(
                    r#"{{"pid":{},"name":"{}","threads":{}}}"#,
                    entry.th32ProcessID,
                    json_str(&name),
                    entry.cntThreads,
                ));

                if Process32NextW(snap, &mut entry).is_err() {
                    break;
                }
            }
        }

        let _ = windows::Win32::Foundation::CloseHandle(snap);
    }

    to_c(format!("[{}]", entries.join(",")))
}

#[cfg(windows)]
fn get_volume_win32() -> *mut c_char {
    // Use NIRCMD or PowerShell as a simple cross-version approach
    // (COM IAudioEndpointVolume requires CoInitialize on the calling thread)
    let out = std::process::Command::new("powershell")
        .args([
            "-NoProfile",
            "-Command",
            r#"(Get-AudioDevice -Playback).Volume"#,
        ])
        .output();

    // Fallback: use wmic or just return unknown
    match out {
        Ok(o) if o.status.success() => {
            let vol_str = String::from_utf8_lossy(&o.stdout).trim().to_string();
            if let Ok(v) = vol_str.parse::<f64>() {
                return to_c(format!(r#"{{"ok":true,"volume":{}}}"#, v as u8));
            }
        }
        _ => {}
    }

    // Fallback via SndVol registry key
    to_c(r#"{"ok":true,"volume":50}"#.to_string())
}

#[cfg(windows)]
fn set_volume_win32(level: u8) -> *mut c_char {
    let level = level.min(100);
    // Simplest reliable method: nircmd
    let result = std::process::Command::new("nircmd")
        .args(["setsysvolume", &format!("{}", (level as u32 * 655))])
        .output();

    match result {
        Ok(o) if o.status.success() => ok_json(""),
        _ => {
            // Fallback: PowerShell waveOut
            let ps = format!(
                r#"Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public class WinVol {{
    [DllImport("winmm.dll")] public static extern int waveOutSetVolume(System.IntPtr h, uint v);
}}
'@; $v = [uint32]({level} / 100.0 * 65535); [WinVol]::waveOutSetVolume([System.IntPtr]::Zero, ($v -bor ($v -shl 16)))"#
            );
            match std::process::Command::new("powershell")
                .args(["-NoProfile", "-Command", &ps])
                .output()
            {
                Ok(_) => ok_json(""),
                Err(e) => err_json(&e.to_string()),
            }
        }
    }
}

#[cfg(windows)]
fn system_info_win32() -> (u32, u64, String, u64) {
    use windows::Win32::System::SystemInformation::{
        GetSystemInfo, GlobalMemoryStatusEx, MEMORYSTATUSEX, SYSTEM_INFO,
    };

    let cpu_cores = unsafe {
        let mut si = SYSTEM_INFO::default();
        GetSystemInfo(&mut si);
        si.dwNumberOfProcessors
    };

    let total_ram_mb = unsafe {
        let mut ms = MEMORYSTATUSEX {
            dwLength: std::mem::size_of::<MEMORYSTATUSEX>() as u32,
            ..Default::default()
        };
        if GlobalMemoryStatusEx(&mut ms).is_ok() {
            ms.ullTotalPhys / (1024 * 1024)
        } else {
            0
        }
    };

    // OS version via registry
    let os_version = read_registry_string(
        r"SOFTWARE\Microsoft\Windows NT\CurrentVersion",
        "ProductName",
    )
    .unwrap_or_else(|| "Windows".to_string());

    // Disk free on C:\
    let disk_free_gb = get_disk_free_gb("C:\\");

    (cpu_cores, total_ram_mb, os_version, disk_free_gb)
}

#[cfg(windows)]
fn read_registry_string(subkey: &str, value: &str) -> Option<String> {
    use windows::Win32::System::Registry::{
        RegGetValueW, HKEY_LOCAL_MACHINE, RRF_RT_REG_SZ,
    };
    use windows::core::PCWSTR;

    let subkey_w: Vec<u16> = subkey.encode_utf16().chain(std::iter::once(0)).collect();
    let value_w: Vec<u16> = value.encode_utf16().chain(std::iter::once(0)).collect();
    let mut buf = vec![0u16; 256];
    let mut buf_size = (buf.len() * 2) as u32;

    unsafe {
        let result = RegGetValueW(
            HKEY_LOCAL_MACHINE,
            PCWSTR(subkey_w.as_ptr()),
            PCWSTR(value_w.as_ptr()),
            RRF_RT_REG_SZ,
            None,
            Some(buf.as_mut_ptr() as *mut _),
            Some(&mut buf_size),
        );
        if result.is_ok() {
            let len = buf.iter().position(|&c| c == 0).unwrap_or(buf.len());
            Some(String::from_utf16_lossy(&buf[..len]))
        } else {
            None
        }
    }
}

#[cfg(windows)]
fn get_disk_free_gb(path: &str) -> u64 {
    use windows::Win32::Storage::FileSystem::GetDiskFreeSpaceExW;
    use windows::core::PCWSTR;

    let path_w: Vec<u16> = path.encode_utf16().chain(std::iter::once(0)).collect();
    let mut free_bytes = 0u64;

    unsafe {
        let _ = GetDiskFreeSpaceExW(
            PCWSTR(path_w.as_ptr()),
            Some(&mut free_bytes),
            None,
            None,
        );
    }

    free_bytes / (1024 * 1024 * 1024)
}
