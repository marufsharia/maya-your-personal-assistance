// Keyboard layout management
//
// Support for multiple keyboard layouts and language switching

use std::ffi::CString;

/// Supported keyboard layouts
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum KeyboardLayout {
    English,
    Bangla,
    Hindi,
    Spanish,
    French,
    German,
    Chinese,
    Japanese,
    Arabic,
    Other,
}

impl KeyboardLayout {
    /// Get layout code for system
    pub fn get_code(&self) -> &'static str {
        match self {
            Self::English => "en-US",
            Self::Bangla => "bn-BD",
            Self::Hindi => "hi-IN",
            Self::Spanish => "es-ES",
            Self::French => "fr-FR",
            Self::German => "de-DE",
            Self::Chinese => "zh-CN",
            Self::Japanese => "ja-JP",
            Self::Arabic => "ar-SA",
            Self::Other => "en-US",
        }
    }

    /// Parse from language code
    pub fn from_code(code: &str) -> Self {
        match code {
            "en" | "en-US" => Self::English,
            "bn" | "bn-BD" => Self::Bangla,
            "hi" | "hi-IN" => Self::Hindi,
            "es" | "es-ES" => Self::Spanish,
            "fr" | "fr-FR" => Self::French,
            "de" | "de-DE" => Self::German,
            "zh" | "zh-CN" => Self::Chinese,
            "ja" | "ja-JP" => Self::Japanese,
            "ar" | "ar-SA" => Self::Arabic,
            _ => Self::Other,
        }
    }
}

/// Set keyboard layout for current thread
pub unsafe fn set_keyboard_layout(layout: KeyboardLayout) -> bool {
    use winapi::um::winuser::LoadKeyboardLayoutA;

    let layout_code = CString::new(layout.get_code()).unwrap();
    let result = LoadKeyboardLayoutA(layout_code.as_ptr(), 0x01); // KLF_ACTIVATE = 1

    !result.is_null()
}

/// Get current keyboard layout identifier
pub unsafe fn get_current_keyboard_layout() -> String {
    use winapi::um::winuser::GetKeyboardLayout;

    let hkl = GetKeyboardLayout(0);
    format!("{:?}", hkl)
}

/// Check if character requires special handling for current layout
pub fn requires_shift(ch: char) -> bool {
    matches!(
        ch,
        '!' | '@' | '#' | '$' | '%' | '^' | '&' | '*' | '(' | ')' | '+' | '{' | '}' | ':' | '"'
            | '<' | '>' | '?'
    )
}

/// Get character pair (normal, shifted)
pub fn get_char_pair(ch: char) -> (char, bool) {
    let (normal, shifted) = match ch {
        '!' => ('1', true),
        '@' => ('2', true),
        '#' => ('3', true),
        '$' => ('4', true),
        '%' => ('5', true),
        '^' => ('6', true),
        '&' => ('7', true),
        '*' => ('8', true),
        '(' => ('9', true),
        ')' => ('0', true),
        '+' => ('=', true),
        '{' => ('[', true),
        '}' => (']', true),
        ':' => (';', true),
        '"' => ('\'', true),
        '<' => (',', true),
        '>' => ('.', true),
        '?' => ('/', true),
        '_' => ('-', true),
        '|' => ('\\', true),
        '~' => ('`', true),
        _ => (ch, false),
    };

    (normal, shifted)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_layout_codes() {
        assert_eq!(KeyboardLayout::English.get_code(), "en-US");
        assert_eq!(KeyboardLayout::Bangla.get_code(), "bn-BD");
    }

    #[test]
    fn test_layout_from_code() {
        assert_eq!(KeyboardLayout::from_code("en"), KeyboardLayout::English);
        assert_eq!(KeyboardLayout::from_code("bn"), KeyboardLayout::Bangla);
    }

    #[test]
    fn test_requires_shift() {
        assert!(requires_shift('!'));
        assert!(requires_shift('@'));
        assert!(!requires_shift('a'));
        assert!(!requires_shift('5'));
    }

    #[test]
    fn test_char_pair() {
        let (ch, shifted) = get_char_pair('!');
        assert_eq!(ch, '1');
        assert!(shifted);

        let (ch, shifted) = get_char_pair('a');
        assert_eq!(ch, 'a');
        assert!(!shifted);
    }
}
