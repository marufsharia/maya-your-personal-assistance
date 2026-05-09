# Maya Native Bridge — Build & Run Guide (R1–R5)

## Prerequisites

| Tool                      | Version             | Install                                 |
| ------------------------- | ------------------- | --------------------------------------- |
| Rust                      | ≥ 1.78              | `rustup`                                |
| Cargo                     | (bundled with Rust) | —                                       |
| Flutter                   | ≥ 3.22              | flutter.dev                             |
| Visual Studio Build Tools | 2022                | Required on Windows for `windows` crate |

---

## 1. Build the Rust library

```bash
cd apps/maya_core
cargo build --release
```

Output on Windows: `apps/maya_core/target/release/maya_core.dll`

Run Rust unit tests:

```bash
cargo test
```

---

## 2. Run the Flutter app

The Flutter app loads `maya_core.dll` at runtime from the relative path
`apps/maya_core/target/release/maya_core.dll`.

```bash
cd apps/maya_flutter
flutter run -d windows
```

The bridge initialises automatically on first use. If the DLL is absent,
the app falls back to Flutter's built-in Clipboard API.

---

## 3. Run Flutter tests

```bash
cd apps/maya_flutter
flutter test test/core/rust_bridge_test.dart
```

Tests that require the compiled DLL are skipped automatically when it is absent.

---

## R1 — Basic Native Bridge

FFI functions:

- `maya_health()` → `{"status":"ok","service":"maya_core","version":"0.1.0"}`
- `maya_echo(input)` → `{"echo":"<input>"}`
- `maya_string_free(ptr)` — free any returned C string

Dart: `RustBridge.health()`, `RustBridge.echo(text)`

---

## R2 — Clipboard Listener

FFI functions:

- `maya_start_listener()` → `1`
- `maya_stop_listener()` → `1`
- `maya_listener_status()` → `0|1`
- `maya_get_latest_items(limit)` → JSON array
- `maya_clear_history()`

On Windows, uses `WM_CLIPBOARDUPDATE` in a hidden message-only window.
Duplicate entries are filtered by FNV hash of the content.
History buffer capped at 500 entries.

Dart: `RustBridge.startListener()`, `RustBridge.getLatestItems()`

---

## R3 — Clipboard Processing Engine

FFI function:

- `maya_process_text(input)` → `{"content":"…","type":"…","category":"…","is_sensitive":…,"char_count":…}`

Detected types: `url`, `email`, `phone`, `code`, `text`
Categories: `Work`, `Code`, `Personal`

Dart: `RustBridge.processText(text)`

---

## R4 — Storage Layer

FFI functions:

- `maya_db_init(path)` — pass `NULL` for in-memory DB
- `maya_db_add(json)` → row id
- `maya_db_get(limit, search_term)` → JSON array
- `maya_db_clear()` → deleted row count

Uses `rusqlite` with bundled SQLite. WAL mode enabled for performance.
Indexed on `timestamp_ms`, `content_type`, `category`.

Dart: `RustBridge.dbInit()`, `RustBridge.dbAdd()`, `RustBridge.dbGet()`, `RustBridge.dbClear()`

---

## R5 — Global Hotkeys + Background Service

FFI functions:

- `maya_hotkey_start()` / `maya_hotkey_stop()` / `maya_hotkey_status()`
- `maya_hotkey_poll()` → action name string or `""`

Default hotkeys (Windows):

| Hotkey       | Action        |
| ------------ | ------------- |
| Ctrl+Space   | `show_maya`   |
| Ctrl+Shift+V | `quick_paste` |
| Ctrl+Shift+R | `voice_input` |
| Ctrl+Alt+A   | `ai_assist`   |

Flutter polls `maya_hotkey_poll()` every 500 ms via `NativeClipboardService`.

Dart: `RustBridge.startHotkeyService()`, `RustBridge.pollHotkey()`
