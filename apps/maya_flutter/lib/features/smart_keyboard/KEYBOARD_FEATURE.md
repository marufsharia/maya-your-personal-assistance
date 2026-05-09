# MicTab Smart Keyboard Feature

## Overview

The Smart Keyboard is a professional virtual keyboard interface inspired by MicTab, featuring a dark theme with red/pink accents, real-time waveform visualization, and multi-language support.

## Features

### 🎨 Visual Design

- **Dark Theme**: Professional dark background (`#120808`) with red/pink accent borders
- **Waveform Visualization**: Real-time animated waveform that responds to voice input
- **Responsive Keys**: Keys highlight on press with smooth animations
- **Modifier Indicators**: Visual feedback for Shift, Ctrl, and Alt keys
- **Language Selector**: Easy language switching in the header

### ⌨️ Keyboard Layouts

- **English QWERTY**: Full layout with numbers, symbols, and special keys
- **Bangla Ridmik**: Mobile-friendly Bangla layout
- **Banglish (Phonetic)**: Phonetic Bangla input

### 🎤 Voice Integration

- **Voice Listening**: Animated waveform shows when listening
- **Real-time Transcription**: Voice input is transcribed and injected
- **Language Detection**: Automatically switches keyboard layout based on detected language

### 🔧 Keyboard Modes

1. **Embedded Mode**: Keyboard displayed within the app shell
2. **Standalone Window**: Opens keyboard in a separate window
3. **Full Screen**: Dedicated keyboard screen with active window display

### 🎯 Key Features

- **Shortcuts Section**: Quick access to Ctrl+A/C/X/V/Z
- **Symbol Row**: Toggle between main keyboard and symbol row
- **Modifier Keys**: Shift (with Caps Lock), Ctrl, Alt
- **Special Keys**: Tab, Enter, Backspace, Space, Emoji, Arrow keys
- **Active Window Display**: Shows which window will receive input

## Architecture

### File Structure

```
lib/features/smart_keyboard/
├── domain/
│   └── models/
│       ├── keyboard_layout.dart      # Layout definitions
│       └── keyboard_settings.dart    # Theme and preferences
├── data/
│   ├── providers/
│   │   └── providers.dart            # Riverpod state management
│   └── keyboard_layouts.dart         # Predefined layouts
├── presentation/
│   ├── screens/
│   │   ├── smart_keyboard_screen.dart    # Main embedded screen
│   │   ├── keyboard_window.dart          # Standalone window
│   │   └── settings_screen.dart          # Settings UI
│   └── widgets/
│       ├── mictab_keyboard.dart          # Main keyboard widget
│       ├── keyboard_key_widget.dart      # Individual key
│       ├── keyboard_row_widget.dart      # Row of keys
│       └── voice_input_widget.dart       # Voice recording UI
└── utils/
    ├── keyboard_layouts.dart         # Layout data
    └── keyboard_suggestion_engine.dart # Word suggestions
```

### Key Components

#### MicTabKeyboard Widget

The main keyboard widget that renders the complete keyboard interface.

```dart
MicTabKeyboard(
  onTextInput: (text) => handleInput(text),
  onVoiceToggle: () => toggleVoice(),
  isListening: recordingState == VoiceRecordingState.recording,
  language: 'English (US)',
)
```

#### SmartKeyboardScreen

Embedded keyboard screen with active window display.

```dart
// Accessed from Maya Shell navigation
// Shows keyboard + active window info
```

#### KeyboardWindow

Standalone keyboard window that opens in a separate process.

```dart
// Launched with: flutter run --keyboard-window
// Or via: OsControlService.launchApp(executable, args: ['--keyboard-window'])
```

## Usage

### 1. Embedded in Shell

The keyboard is available as a tab in the Maya Shell:

- Click the "Smart Keyboard" tab in the sidebar
- Type using the on-screen keyboard
- Text is injected into the active window

### 2. Standalone Window

Open the keyboard in a separate window:

- Click the "Open in separate window" button (top-right icon)
- Or launch directly: `flutter run --keyboard-window`
- Keyboard runs independently in its own window

### 3. Voice Input

Enable voice input:

- Click the microphone icon in the keyboard header
- Speak clearly
- Text is transcribed and injected automatically

### 4. Language Switching

Change keyboard layout:

- Click the language selector in the header (e.g., "🇺🇸 English (US)")
- Select a different language
- Keyboard layout updates immediately

## Startup Modes

The app supports multiple startup modes via command-line arguments:

```bash
# Default: Shell mode with all features
flutter run

# Smart Keyboard embedded screen
flutter run --smart-keyboard

# Standalone keyboard window
flutter run --keyboard-window
```

## Color Palette

| Element             | Color          | Hex       |
| ------------------- | -------------- | --------- |
| Background          | Dark Red-Black | `#120808` |
| Key Background      | Dark Red       | `#1E0E0E` |
| Key Border          | Red            | `#8B1A1A` |
| Key Border (Active) | Bright Red     | `#E53935` |
| Text                | Light Gray     | `#EEEEEE` |
| Text Dim            | Gray           | `#999999` |
| Accent Teal         | Teal           | `#00BFA5` |
| Accent Gold         | Gold           | `#FFB300` |
| Accent Pink         | Pink           | `#E91E8C` |

## State Management

Uses Riverpod for state management:

```dart
// Keyboard settings
final keyboardSettingsProvider = StateNotifierProvider<...>(...);

// Current language
final currentLanguageProvider = StateNotifierProvider<...>(...);

// Voice recording state
final voiceRecordingStateProvider = StateNotifierProvider<...>(...);

// Active window title
final activeWindowTitleProvider = FutureProvider<String>(...);
```

## FFI Integration

The keyboard uses FFI (Foreign Function Interface) to communicate with the Rust backend:

```dart
final ffi = ref.read(ffiProvider);
await ffi.sendTextToActiveWindow(text);
```

This allows text injection into any active window on the system.

## Customization

### Themes

Predefined themes available:

- Dark (default)
- Light
- High Contrast
- Ocean
- Sunset
- Graphite

### Layouts

Add custom keyboard layouts by extending `KeyboardLayout`:

```dart
static KeyboardLayout customLayout() {
  return KeyboardLayout(
    id: 'layout_custom',
    language: 'custom',
    languageName: 'Custom',
    rows: [
      // Define rows of keys
    ],
  );
}
```

### Key Sizes

Customize key dimensions in `KeyboardRowWidget`:

```dart
KeyboardRowWidget(
  row: row,
  theme: theme,
  keyHeight: 48,  // Adjust height
  spacing: 4,     // Adjust spacing
)
```

## Performance Considerations

- **Waveform Animation**: Uses `CustomPaint` for efficient rendering
- **Key Rendering**: Lazy rendering of visible keys only
- **State Updates**: Minimal rebuilds using Riverpod
- **FFI Calls**: Async operations to prevent UI blocking

## Accessibility

- **Keyboard Navigation**: Full keyboard support for navigation
- **Screen Reader Support**: Semantic labels on all interactive elements
- **High Contrast**: High contrast theme available
- **Large Text**: Adjustable font sizes

## Troubleshooting

### Keyboard not injecting text

1. Ensure the target window is active
2. Check FFI bridge initialization
3. Verify OS permissions for input injection

### Waveform not animating

1. Check if voice recording is active
2. Verify animation controller is running
3. Check device audio permissions

### Separate window not opening

1. Verify platform support (Windows/Linux/macOS)
2. Check `OsControlService` initialization
3. Ensure executable path is correct

## Future Enhancements

- [ ] Gesture support (swipe, long-press)
- [ ] Custom key mappings
- [ ] Keyboard shortcuts customization
- [ ] Multi-language simultaneous input
- [ ] Clipboard history integration
- [ ] Predictive text with ML
- [ ] Haptic feedback
- [ ] Theme customization UI

## Contributing

When adding new features:

1. Follow the existing architecture
2. Add tests for new functionality
3. Update this documentation
4. Ensure accessibility compliance
5. Test on all supported platforms

## License

Part of the Maya project. See main LICENSE file.
