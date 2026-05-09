// Smart Keyboard module - Windows input injection and window management
//
// This module provides FFI-safe functions for:
// - Text input injection (SendInput API)
// - Active window detection
// - Keyboard layout management
// - Voice command processing

pub mod input_injection;
pub mod window_detection;
pub mod keyboard_layout;
pub mod ffi_bridge;

// Re-export main public functions
pub use ffi_bridge::*;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_module_init() {
        // Module initialization test
        assert!(true);
    }
}
