import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/screens/settings_screen.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/widgets/widgets.dart';
import 'package:maya_flutter/features/smart_keyboard/data/providers/providers.dart';
import 'package:maya_flutter/features/smart_keyboard/utils/keyboard_layouts.dart';

/// Floating keyboard overlay that can be dragged and resized within the app.
class FloatingKeyboardOverlay extends ConsumerStatefulWidget {
  final KeyboardSettings initialSettings;
  const FloatingKeyboardOverlay({Key? key, required this.initialSettings})
      : super(key: key);

  @override
  ConsumerState<FloatingKeyboardOverlay> createState() =>
      _FloatingKeyboardOverlayState();
}

class _FloatingKeyboardOverlayState
    extends ConsumerState<FloatingKeyboardOverlay> {
  late Offset position;
  late Size size;

  @override
  void initState() {
    super.initState();
    position = Offset(
        widget.initialSettings.positionX, widget.initialSettings.positionY);
    size = Size(widget.initialSettings.windowWidth,
        widget.initialSettings.windowHeight);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(keyboardSettingsProvider);
    final layout = ref.watch(currentKeyboardLayoutProvider) ??
        KeyboardLayouts.englishQwerty();

    return Material(
      color: Colors.black54.withOpacity(0.3),
      child: Stack(
        children: [
          // Dismiss on background tap
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(color: Colors.transparent),
            ),
          ),

          Positioned(
            left: position.dx,
            top: position.dy,
            width: size.width,
            height: size.height,
            child: GestureDetector(
              onPanUpdate: (d) {
                setState(() {
                  position += d.delta;
                });
                ref
                    .read(keyboardSettingsProvider.notifier)
                    .updateWindowPosition(position.dx, position.dy);
              },
              child: Material(
                elevation: 12,
                borderRadius:
                    BorderRadius.circular(settings.theme.cornerRadius),
                color: Color(settings.theme.backgroundColor)
                    .withOpacity(settings.theme.opacity),
                child: Column(
                  children: [
                    // Header with drag handle and close
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Color(settings.theme.primaryColor)
                            .withOpacity(0.12),
                        borderRadius: BorderRadius.vertical(
                            top: Radius.circular(settings.theme.cornerRadius)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.drag_handle, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text('Smart Keyboard',
                                  style: TextStyle(
                                      color: Color(settings.theme.textColor)))),
                          IconButton(
                            icon: const Icon(Icons.close),
                            color: Color(settings.theme.textColor),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),

                    // Keyboard area
                    Expanded(
                      child: SingleChildScrollView(
                        child: SmartKeyboardWidget(
                          layout: layout,
                          theme: settings.theme,
                          preference: settings.layoutPreference,
                          personalDictionaryWords:
                              ref.watch(personalDictionaryProvider),
                          onTextInput: (text) async {
                            try {
                              final ffi = ref.read(ffiProvider);
                              await ffi.sendTextToActiveWindow(text);
                            } catch (e) {
                              debugPrint('Floating keyboard send error: $e');
                            }
                          },
                          onVoiceToggle: () {
                            ref
                                .read(keyboardSettingsProvider.notifier)
                                .updateVoiceInput(!settings.enableVoiceInput);
                          },
                          onClipboardPaste: () async {
                            try {
                              final data =
                                  await Clipboard.getData(Clipboard.kTextPlain);
                              final text = data?.text?.trim();
                              if (text == null || text.isEmpty) {
                                return;
                              }
                              final ffi = ref.read(ffiProvider);
                              await ffi.sendTextToActiveWindow(text);
                            } catch (e) {
                              debugPrint('Floating clipboard paste error: $e');
                            }
                          },
                          onSettingsOpen: () {
                            Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) =>
                                    const SmartKeyboardSettingsScreen()));
                          },
                          isVoiceActive:
                              ref.watch(voiceRecordingStateProvider) ==
                                  VoiceRecordingState.recording,
                        ),
                      ),
                    ),

                    // Resize handle
                    GestureDetector(
                      onPanUpdate: (d) {
                        setState(() {
                          size = Size(
                              (size.width + d.delta.dx).clamp(
                                  300, MediaQuery.of(context).size.width),
                              (size.height + d.delta.dy).clamp(
                                  180, MediaQuery.of(context).size.height));
                        });
                        ref
                            .read(keyboardSettingsProvider.notifier)
                            .updateWindowSize(size.width, size.height);
                      },
                      child: Container(
                        height: 18,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 8),
                        child: const Icon(Icons.drag_handle, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
