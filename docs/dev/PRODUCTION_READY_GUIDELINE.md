# Maya Project - Complete Production Ready Guideline

## 📋 Project Overview

**Maya** হলো একটি Cross-platform Personal Assistant Application। এটি Windows, macOS, এবং Linux এ চলবে এবং AI-powered features (Gemini), Voice Dictation, এবং Clipboard Management প্রদান করবে।

### Technology Stack

| Component | Technology | Purpose |
|-----------|------------|---------|
| Frontend | Flutter | Desktop/Mobile UI |
| Core Engine | Rust | Native operations, FFI |
| AI Service | Python (FastAPI) | AI processing |
| Sync Service | Python (FastAPI) | Data synchronization |

---

## 🎯 Development Status

### ✅ Completed Tasks

1. **Project Structure** - Monorepo layout established
2. **Flutter UI** - Command Bar, Clipboard Manager, Voice Input, AI Integration
3. **Python Backend** - FastAPI with Gemini provider integration
4. **Plugin System** - Modular architecture implemented
5. **Basic FFI** - Health check, echo functions in Rust

### ⚠️ Remaining Tasks

1. **Rust Core Completion** - FFI functions implementation
2. **Windows Build** - Fix compilation errors
3. **Database Integration** - SQLite persistence
4. **Hotkey System** - Global hotkeys implementation
5. **Voice Typing** - Text injection to any app
6. **CI/CD** - Docker and deployment automation

---

## 🦀 Why Rust?

### Purpose
Rust ব্যবহার করা হয়েছে **performance-critical operations** এর জন্য যেমন:
- Global hotkey handling
- Clipboard monitoring
- Text injection (typing simulation)
- Window management

### Impact

| If Rust Used | If Rust NOT Used |
|--------------|------------------|
| ✅ Memory safe without GC | ❌ Memory leaks, crashes |
| ✅ High performance | ❌ Slower operations |
| ✅ Native OS integration | ❌ Limited functionality |
| ✅ Small binary size | ❌ Larger binaries |

### Where Rust is Used

```
maya_core/src/
├── typing.rs        # Text injection (SendInput)
├── hotkey.rs        # Global hotkeys
├── clipboard/       # Clipboard monitoring
├── os_control.rs    # Window management
└── lib.rs           # FFI exports
```

---

## 🐍 Why Python?

### Purpose
Python ব্যবহার করা হয়েছে **backend services** এর জন্য:
- AI Service: FastAPI + Gemini integration
- Sync Service: Data persistence

### Impact

| If Python Used | If Python NOT Used |
|----------------|-------------------|
| ✅ Rapid development | ❌ Slower development |
| ✅ Rich AI libraries | ❌ Manual API handling |
| ✅ Easy deployment | ❌ Complex deployment |

### Where Python is Used

```
backend/
├── maya_ai_service/    # AI endpoints
│   ├── app/
│   │   ├── routes/
│   │   └── providers/
│   └── requirements.txt
└── maya_sync_service/  # Sync endpoints
    └── app/
```

---

## 📚 Complete API Guidelines

### Maya AI Service API

**Base URL**: `http://127.0.0.1:8000`

#### Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/health` | Health check |
| POST | `/speech-to-text` | Convert audio to text |
| POST | `/rewrite` | Rewrite text |
| POST | `/summarize` | Summarize text |
| POST | `/translate` | Translate text |
| WS | `/ws` | WebSocket streaming |

#### Environment Variables

```bash
# Required
MAYA_AI_PROVIDER=gemini
GEMINI_API_KEY=your_api_key
GEMINI_MODEL=gemini-1.5-flash

# Optional
GEMINI_TIMEOUT_SECONDS=30
```

#### Example Requests

```bash
# Health Check
curl http://127.0.0.1:8000/health

# Speech to Text
curl -X POST http://127.0.0.1:8000/speech-to-text \
  -H "Content-Type: application/json" \
  -d '{"audio_data": "base64_encoded_audio"}'

# Rewrite
curl -X POST http://127.0.0.1:8000/rewrite \
  -H "Content-Type: application/json" \
  -d '{"text": "Hello world", "style": "formal"}'

# Summarize
curl -X POST http://127.0.0.1:8000/summarize \
  -H "Content-Type: application/json" \
  -d '{"text": "long text to summarize"}'

# Translate
curl -X POST http://127.0.0.1:8000/translate \
  -H "Content-Type: application/json" \
  -d '{"text": "Hello", "target_lang": "bn"}'
```

---

## 🚀 Production Ready Guideline

### Phase 1: Rust Core Completion (Most Critical)

#### Step 1.1: Fix Current Compilation Errors

বর্তমানে `clipboard/listener.rs` এ error আছে। এটি ঠিক করতে:

```rust
// Current error: HANDLE to HGLOBAL conversion
// Fix: Use HGLOBAL directly instead of HANDLE

// Before (wrong):
let raw_ptr = GlobalLock(HANDLE(handle.0 as _)) as *const u16;

// After (correct):
let raw_ptr = GlobalLock(HGLOBAL(handle.0 as _)) as *const u16;
```

#### Step 1.2: Implement Critical FFI Functions

নিচের functions গুলো complete করো:

**1. typing.rs** - Text Injection
```rust
// filepath: apps/maya_core/src/typing.rs
use windows::Win32::UI::Input::KeyboardAndMouse::*;
use windows::Win32::Foundation::HWND;

#[no_mangle]
pub extern "C" fn maya_type_text(text: *const std::os::raw::c_char) -> u8 {
    if text.is_null() { return 0; }
    
    let s = unsafe { std::ffi::CStr::from_ptr(text) }
        .to_str()
        .unwrap_or("");
    
    #[cfg(windows)]
    {
        inject_text_windows(s) as u8
    }
    #[cfg(not(windows))]
    {
        0
    }
}

#[cfg(windows)]
fn inject_text_windows(text: &str) -> bool {
    use windows::Win32::UI::Input::KeyboardAndMouse::{INPUT, KEYEVENTF_UNICODE};
    
    let mut inputs: Vec<INPUT> = Vec::new();
    
    for ch in text.chars() {
        // Key down
        let mut down = INPUT::default();
        down.r#type = INPUT_KEYBOARD;
        down.Anonymous.ki.wVk = 0;
        down.Anonymous.ki.dwFlags = KEYEVENTF_UNICODE;
        down.Anonymous.ki.wScan = ch as u16;
        inputs.push(down);
        
        // Key up
        let mut up = INPUT::default();
        up.r#type = INPUT_KEYBOARD;
        up.Anonymous.ki.wVk = 0;
        up.Anonymous.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
        up.Anonymous.ki.wScan = ch as u16;
        inputs.push(up);
    }
    
    unsafe {
        SendInput(&inputs, std::mem::size_of::<INPUT>() as i32) == inputs.len() as u32
    }
}
```

**2. hotkey.rs** - Global Hotkeys
```rust
// filepath: apps/maya_core/src/hotkey.rs
use std::sync::Arc;
use parking_lot::Mutex;
use windows::Win32::UI::WindowsAndMessaging::*;
use windows::Win32::Foundation::HWND;

pub struct HotkeyService {
    registered: Arc<Mutex<Vec<(i32, u32)>>>,
}

impl HotkeyService {
    pub fn new() -> Self {
        Self {
            registered: Arc::new(Mutex::new(Vec::new())),
        }
    }
    
    pub fn register(&self, id: i32, modifiers: u32, key: u32) -> bool {
        unsafe {
            let hwnd = HWND(std::ptr::null_mut());
            RegisterHotKey(hwnd, id, modifiers | key) != 0
        }
    }
    
    pub fn unregister(&self, id: i32) -> bool {
        unsafe {
            let hwnd = HWND(std::ptr::null_mut());
            UnregisterHotKey(hwnd, id) != 0
        }
    }
}

#[no_mangle]
pub extern "C" fn maya_register_hotkey(id: i32, modifiers: u32, key: u32) -> u8 {
    // Implementation here
    1
}

#[no_mangle]
pub extern "C" fn maya_unregister_hotkey(id: i32) -> u8 {
    // Implementation here
    1
}
```

**3. os_control.rs** - Window Management
```rust
// filepath: apps/maya_core/src/os_control.rs
use windows::Win32::UI::WindowsAndMessaging::*;
use windows::Win32::Foundation::HWND;

#[no_mangle]
pub extern "C" fn maya_get_foreground_window() -> *mut std::os::raw::c_char {
    unsafe {
        let hwnd = GetForegroundWindow();
        let mut title = [0u16; 256];
        let len = GetWindowTextW(hwnd, &mut title);
        let title_str = String::from_utf16_lossy(&title[..len as usize]);
        std::ffi::CString::new(title_str).unwrap().into_raw()
    }
}

#[no_mangle]
pub extern "C" fn maya_set_foreground_window(title: *const std::os::raw::c_char) -> u8 {
    // Find window by title and bring to front
    1
}

#[no_mangle]
pub extern "C" fn maya_launch_app(path: *const std::os::raw::c_char) -> u8 {
    if path.is_null() { return 0; }
    // Implementation using ShellExecuteW
    1
}
```

#### Step 1.3: Build Rust Core

```bash
# Navigate to Rust project
cd apps/maya_core

# Build debug
cargo build

# Build release
cargo build --release

# Output: target/release/maya_core.dll (Windows)
```

---

### Phase 2: Flutter Integration

#### Step 2.1: Update pubspec.yaml

```yaml
# filepath: apps/maya_flutter/pubspec.yaml
dependencies:
  flutter:
    sdk: flutter
  ffi: ^2.1.3
  # ... existing dependencies
```

#### Step 2.2: Create FFI Bridge

```dart
// filepath: apps/maya_flutter/lib/core/native_bridge.dart
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef MayaHealthNative = Pointer<Utf8> Function();
typedef MayaHealthDart = Pointer<Utf8> Function();

typedef MayaTypeTextNative = Uint8 Function(Pointer<Utf8> text);
typedef MayaTypeTextDart = int Function(Pointer<Utf8> text);

class NativeBridge {
  late DynamicLibrary _lib;
  
  late MayaHealthDart _mayaHealth;
  late MayaTypeTextDart _mayaTypeText;
  
  NativeBridge() {
    _lib = Platform.isWindows
        ? DynamicLibrary.open('maya_core.dll')
        : DynamicLibrary.open('libmaya_core.so');
    
    _mayaHealth = _lib
        .lookup<NativeFunction<MayaHealthNative>>('maya_health')
        .asFunction();
    
    _mayaTypeText = _lib
        .lookup<NativeFunction<MayaTypeTextNative>>('maya_type_text')
        .asFunction();
  }
  
  String health() {
    final result = _mayaHealth();
    return result.toDartString();
  }
  
  bool typeText(String text) {
    final textPtr = text.toNativeUtf8();
    final result = _mayaTypeText(textPtr);
    calloc.free(textPtr);
    return result == 1;
  }
}
```

---

### Phase 3: Backend Services

#### Step 3.1: AI Service Enhancement

```python
# filepath: backend/maya_ai_service/app/routes/speech.py
from fastapi import APIRouter, WebSocket
from app.providers.gemini import GeminiProvider

router = APIRouter()

@router.post("/speech-to-text")
async def speech_to_text(audio_data: str):
    """Convert speech to text using Gemini"""
    provider = GeminiProvider()
    result = await provider.transcribe(audio_data)
    return {"text": result}

@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket):
    """WebSocket for real-time updates"""
    await websocket.accept()
    try:
        while True:
            data = await websocket.receive_text()
            # Process and send back
            await websocket.send_text(f"Echo: {data}")
    except Exception:
        websocket.close()
```

#### Step 3.2: Sync Service with Database

```python
# filepath: backend/maya_sync_service/app/database.py
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.ext.declarative import declarative_base

SQLALCHEMY_DATABASE_URL = "sqlite:///./maya_sync.db"

engine = create_engine(SQLALCHEMY_DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
```

---

### Phase 4: Testing & Deployment

#### Step 4.1: Unit Tests

**Rust Tests:**
```bash
cd apps/maya_core
cargo test
```

**Python Tests:**
```bash
cd backend/maya_ai_service
pytest tests/
```

#### Step 4.2: Build Installer

**Windows:**
```bash
# Using Flutter
cd apps/maya_flutter
flutter build windows --release

# Output: build/windows/x64/release/bundle/
```

---

## 📋 Quick Reference

### Project Commands

```bash
# Flutter
cd apps/maya_flutter
flutter run

# Rust
cd apps/maya_core
cargo build --release

# Python Backend
cd backend/maya_ai_service
uvicorn app.main:app --reload
```

### File Structure

```
maya/
├── apps/
│   ├── maya_flutter/     # Flutter client
│   └── maya_core/        # Rust core
├── backend/
│   ├── maya_ai_service/  # AI service
│   └── maya_sync_service/# Sync service
├── plugins/              # Feature plugins
├── shared/               # Shared code
├── docs/                 # Documentation
└── infra/                # CI/CD
```

---

## 🎯 Next Steps Priority

1. **Fix Rust compilation errors** (clipboard/listener.rs)
2. **Complete typing.rs** - Text injection
3. **Implement hotkey.rs** - Global hotkeys
4. **Wire Rust to Flutter** - FFI integration
5. **Add database persistence** - SQLite
6. **CI/CD setup** - Docker + GitHub Actions

---

*Last Updated: April 27, 2026*
*Developer: Maruf Sharia*