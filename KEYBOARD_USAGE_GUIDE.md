# MicTab Smart Keyboard - Usage Guide

## Quick Start

### 1. Launch the Keyboard

**Option A: From Maya Shell**

```
1. Run: flutter run
2. Click "Smart Keyboard" tab in the sidebar
3. Start typing!
```

**Option B: Embedded Screen**

```
flutter run --smart-keyboard
```

**Option C: Standalone Window**

```
flutter run --keyboard-window
```

### 2. Basic Typing

- **Click keys** to type characters
- **Shift key** (⇧) toggles uppercase for next character
- **Double-click Shift** for Caps Lock
- **Backspace** (⌫) deletes last character
- **Enter** (↵) inserts newline

### 3. Modifiers

- **Ctrl**: Click to toggle, then click a character (e.g., Ctrl+C for copy)
- **Alt**: Click to toggle, then click a character
- **Shift**: Click to toggle, then click a character for uppercase

### 4. Special Keys

| Key     | Function                   |
| ------- | -------------------------- |
| Tab     | Insert tab character       |
| Space   | Insert space               |
| ← ↑ ↓ → | Arrow keys                 |
| 😊      | Emoji picker (placeholder) |
| ⌨       | Toggle symbol row          |

### 5. Shortcuts

Quick access to common shortcuts:

| Shortcut | Action     |
| -------- | ---------- |
| Ctrl+A   | Select All |
| Ctrl+C   | Copy       |
| Ctrl+X   | Cut        |
| Ctrl+V   | Paste      |
| Ctrl+Z   | Undo       |

Click any shortcut button to execute it immediately.

## Voice Input

### Enable Voice

1. Click the microphone icon in the header
2. Speak clearly
3. Text is transcribed and injected automatically

### Waveform Visualization

- **Flat line**: Idle, ready to listen
- **Animated wave**: Currently listening
- **Pink color**: Voice input active

### Language Detection

- Voice input automatically detects language
- Keyboard layout switches to match detected language
- Supports: English, Bangla, Banglish

## Language Switching

### Change Keyboard Layout

1. Click the language selector in the header (e.g., "🇺🇸 English (US)")
2. Select a different language
3. Keyboard layout updates immediately

**Available Languages:**

- 🇺🇸 English (US)
- 🇧🇩 Bangla
- 🇧🇩 Banglish (Phonetic)

## Symbol Row

### Toggle Symbols

1. Click the keyboard icon (⌨) in the bottom-right
2. Keyboard switches to symbol row
3. Click again to return to main layout

**Symbol Row Contains:**

- Punctuation: . ? ! , " ; : - ' ( )
- Special characters: — \_
- Common symbols

## Separate Window

### Open in New Window

1. Click the "Open in separate window" button (top-right icon)
2. Keyboard opens in a new independent window
3. Both windows can be used simultaneously

### Benefits

- Use keyboard while viewing other content
- Position keyboard anywhere on screen
- Keyboard stays on top of other windows
- Independent from main app

## Active Window Display

### What It Shows

- **Active Window**: Name of the window that will receive input
- **Status**: Loading, error, or window title
- **Updates**: Refreshes automatically

### How It Works

1. Keyboard detects which window is currently active
2. Text is injected into that window
3. Display updates when active window changes

## Tips & Tricks

### 1. Fast Typing

- Use shortcuts for common operations
- Modifier keys auto-reset after use
- No need to click multiple times

### 2. Caps Lock

- Double-click Shift to enable Caps Lock
- Shift indicator shows when active
- Click Shift again to disable

### 3. Modifier Combinations

- Ctrl+Shift+A: Select all with shift
- Alt+Tab: Switch windows (if supported)
- Ctrl+Alt+Delete: System menu (if supported)

### 4. Voice + Keyboard

- Use voice for dictation
- Use keyboard for corrections
- Mix and match as needed

### 5. Multiple Languages

- Switch languages mid-typing
- Voice auto-detects language
- Keyboard layout updates instantly

## Troubleshooting

### Text Not Appearing

**Problem**: Typed text doesn't appear in target window

**Solutions**:

1. Check "Active Window" display - is it the right window?
2. Click on target window to make it active
3. Try clicking a key again
4. Check if FFI bridge is initialized (check logs)

### Waveform Not Animating

**Problem**: Waveform stays flat during voice input

**Solutions**:

1. Check if microphone is connected
2. Check system audio permissions
3. Try clicking microphone icon again
4. Check device audio settings

### Separate Window Won't Open

**Problem**: "Open in separate window" button doesn't work

**Solutions**:

1. Check platform support (Windows/Linux/macOS only)
2. Check system permissions
3. Try launching with `--keyboard-window` flag directly
4. Check console for error messages

### Keyboard Freezes

**Problem**: Keyboard becomes unresponsive

**Solutions**:

1. Wait a few seconds (animation might be heavy)
2. Click a key to see if it responds
3. Close and reopen the window
4. Restart the app

### Language Not Switching

**Problem**: Keyboard layout doesn't change when selecting language

**Solutions**:

1. Make sure language is fully selected
2. Try clicking a key to trigger update
3. Check if language is supported
4. Restart the keyboard

## Keyboard Shortcuts (System)

These work if the target application supports them:

| Shortcut | Action     |
| -------- | ---------- |
| Ctrl+A   | Select All |
| Ctrl+C   | Copy       |
| Ctrl+X   | Cut        |
| Ctrl+V   | Paste      |
| Ctrl+Z   | Undo       |
| Ctrl+Y   | Redo       |
| Ctrl+S   | Save       |
| Ctrl+F   | Find       |
| Ctrl+H   | Replace    |
| Ctrl+N   | New        |
| Ctrl+O   | Open       |
| Ctrl+P   | Print      |
| Ctrl+Q   | Quit       |

## Advanced Usage

### Custom Layouts

To add custom keyboard layouts, modify `keyboard_layouts.dart`:

```dart
static KeyboardLayout customLayout() {
  return KeyboardLayout(
    id: 'layout_custom',
    language: 'custom',
    languageName: 'Custom',
    rows: [
      // Define your rows here
    ],
  );
}
```

### Theme Customization

Modify colors in `mictab_keyboard.dart`:

```dart
const _kBg = Color(0xFF120808);           // Background
const _kKeyBorder = Color(0xFF8B1A1A);    // Key border
const _kAccentTeal = Color(0xFF00BFA5);   // Accent color
```

### Key Sizing

Adjust key sizes in `KeyboardRowWidget`:

```dart
KeyboardRowWidget(
  row: row,
  theme: theme,
  keyHeight: 48,    // Adjust height
  spacing: 4,       // Adjust spacing
)
```

## Performance Tips

1. **Reduce Animation**: Disable waveform animation if performance is poor
2. **Simplify Layout**: Use fewer keys if needed
3. **Close Other Apps**: Free up system resources
4. **Update Flutter**: Ensure you have the latest Flutter version

## Accessibility

### Keyboard Navigation

- Tab through keys
- Enter to activate
- Arrow keys to navigate

### Screen Reader

- All keys have semantic labels
- Status messages are announced
- Language changes are announced

### High Contrast

- High contrast theme available
- Larger text option
- Adjustable key sizes

## Getting Help

### Check Logs

```bash
flutter run -v
# Look for FFI initialization messages
# Check for error messages
```

### Common Issues

See "Troubleshooting" section above

### Report Bugs

Include:

- Platform (Windows/Linux/macOS)
- Flutter version
- Error message
- Steps to reproduce

## Keyboard Layouts Reference

### English QWERTY

```
` 1 2 3 4 5 6 7 8 9 0 - =
  Q W E R T Y U I O P [ ] \
  A S D F G H J K L ; '
  Z X C V B N M , . /
```

### Bangla Ridmik

```
ৎ ড় ঢ ণ ত র ট এ ও প
  া স ড ত গ হ জ ক ল ং
  য শ চ আ ব ন ম ঋ ল্
```

### Banglish (Phonetic)

```
a i u e o
```

## Keyboard Specifications

| Aspect             | Value             |
| ------------------ | ----------------- |
| Key Height         | 42px              |
| Key Spacing        | 2px margin        |
| Row Spacing        | 3px               |
| Corner Radius      | 7px               |
| Font Size          | 13px (characters) |
| Animation Duration | 80ms (waveform)   |
| Waveform Height    | 48px              |
| Header Height      | ~40px             |
| Footer Height      | ~30px             |

## Keyboard Modes Comparison

| Feature               | Embedded | Standalone |
| --------------------- | -------- | ---------- |
| Window                | In app   | Separate   |
| Always visible        | No       | Yes        |
| Settings access       | Yes      | Limited    |
| Active window display | Yes      | Yes        |
| Voice input           | Yes      | Yes        |
| Language switching    | Yes      | Yes        |
| Separate process      | No       | Yes        |
| Memory usage          | Lower    | Higher     |
| Flexibility           | Lower    | Higher     |

## Best Practices

1. **Always check active window** before typing
2. **Use shortcuts** for common operations
3. **Enable voice** for long text input
4. **Switch languages** as needed
5. **Use separate window** for multitasking
6. **Close when not needed** to save resources

## Keyboard Etiquette

- Don't leave keyboard open unnecessarily
- Close separate window when done
- Disable voice when not in use
- Clear clipboard after sensitive operations

---

**Last Updated**: April 2026
**Version**: 1.0
**Status**: Production Ready
