import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maya_flutter/features/smart_keyboard/data/providers/providers.dart';
import 'package:maya_flutter/features/smart_keyboard/data/services/services.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';

class SmartKeyboardSettingsScreen extends ConsumerStatefulWidget {
  const SmartKeyboardSettingsScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<SmartKeyboardSettingsScreen> createState() =>
      _SmartKeyboardSettingsScreenState();
}

class _SmartKeyboardSettingsScreenState
    extends ConsumerState<SmartKeyboardSettingsScreen> {
  final TextEditingController _dictionaryController = TextEditingController();
  final TextEditingController _profileController = TextEditingController();
  final KeyboardProfileService _profileService = KeyboardProfileService();

  List<String> _profiles = const [];
  String? _activeProfile;
  bool _profilesLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  @override
  void dispose() {
    _dictionaryController.dispose();
    _profileController.dispose();
    super.dispose();
  }

  Future<void> _loadProfiles() async {
    final profiles = await _profileService.listProfiles();
    final active = await _profileService.activeProfile();
    if (!mounted) {
      return;
    }
    setState(() {
      _profiles = profiles;
      _activeProfile = active;
      _profilesLoading = false;
    });
    if (active != null) {
      await _applyProfile(active, showSnack: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(keyboardSettingsProvider);
    final dictionaryWords = ref.watch(personalDictionaryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Keyboard Settings'),
        backgroundColor: Color(settings.theme.primaryColor),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          ListTile(
            title: const Text('Theme'),
            subtitle: Text(settings.theme.name),
            trailing: ElevatedButton(
              onPressed: () => _openThemePicker(context, ref),
              child: const Text('Change'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in KeyboardTheme.themePresets)
                  ChoiceChip(
                    label: Text(preset.name),
                    selected: settings.theme.id == preset.id,
                    onSelected: (_) {
                      ref
                          .read(keyboardSettingsProvider.notifier)
                          .updateTheme(preset);
                    },
                  ),
              ],
            ),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Enable Voice Input'),
            value: settings.enableVoiceInput,
            onChanged: (v) =>
                ref.read(keyboardSettingsProvider.notifier).updateVoiceInput(v),
          ),
          SwitchListTile(
            title: const Text('Word Suggestions'),
            subtitle: const Text('Show predictive words above the keyboard'),
            value: settings.layoutPreference.enableWordSuggestions,
            onChanged: (v) => ref
                .read(keyboardSettingsProvider.notifier)
                .updateLayoutPreference(
                  KeyboardLayoutPreference(
                    layoutId: settings.layoutPreference.layoutId,
                    showSecondaryLabels:
                        settings.layoutPreference.showSecondaryLabels,
                    showKeyDescriptions:
                        settings.layoutPreference.showKeyDescriptions,
                    enableAutoCorrect:
                        settings.layoutPreference.enableAutoCorrect,
                    enableWordSuggestions: v,
                    maxSuggestions: settings.layoutPreference.maxSuggestions,
                    enableEmojisearch:
                        settings.layoutPreference.enableEmojisearch,
                  ),
                ),
          ),
          SwitchListTile(
            title: const Text('Always On Top (floating)'),
            value: settings.alwaysOnTop,
            onChanged: (v) => ref
                .read(keyboardSettingsProvider.notifier)
                .updateAlwaysOnTop(v),
          ),
          const Divider(),
          ListTile(
            title: const Text('Personal Dictionary'),
            subtitle: const Text('Custom words used by suggestions'),
            trailing: IconButton(
              tooltip: 'Clear dictionary',
              icon: const Icon(Icons.delete_outline),
              onPressed: dictionaryWords.isEmpty
                  ? null
                  : () async {
                      await ref
                          .read(personalDictionaryProvider.notifier)
                          .clear();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Dictionary cleared.')),
                        );
                      }
                    },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dictionaryController,
                    decoration: const InputDecoration(
                      labelText: 'Add word',
                      hintText: 'Type a custom word or phrase',
                    ),
                    onSubmitted: (_) => _addDictionaryWord(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _addDictionaryWord,
                  child: const Text('Add'),
                ),
              ],
            ),
          ),
          if (dictionaryWords.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final word in dictionaryWords)
                    InputChip(
                      label: Text(word),
                      onDeleted: () => _removeDictionaryWord(word),
                    ),
                ],
              ),
            ),
          const Divider(),
          ListTile(
            title: const Text('Profiles'),
            subtitle: Text(
              _profilesLoading
                  ? 'Loading profiles...'
                  : _activeProfile == null
                      ? 'No profile active'
                      : 'Active profile: $_activeProfile',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _profileController,
                    decoration: const InputDecoration(
                      labelText: 'Profile name',
                      hintText: 'My daily keyboard',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saveCurrentAsProfile,
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
          if (_profiles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final profile in _profiles)
                    InputChip(
                      label: Text(profile),
                      selected: _activeProfile == profile,
                      onSelected: (_) => _applyProfile(profile),
                      avatar: _activeProfile == profile
                          ? const Icon(Icons.check, size: 18)
                          : const Icon(Icons.folder, size: 18),
                      onDeleted: () => _deleteProfile(profile),
                    ),
                ],
              ),
            ),
          const Divider(),
          ListTile(
            title: const Text('Window Size'),
            subtitle: Text(
                '${settings.windowWidth.round()} x ${settings.windowHeight.round()}'),
            trailing: ElevatedButton(
              onPressed: () => _openSizeEditor(context, ref),
              child: const Text('Edit'),
            ),
          ),
          const Divider(),
          ListTile(
            title: const Text('Advanced'),
            subtitle: const Text('Personal dictionary, shortcuts, profiles'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Advanced settings coming soon')),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _saveCurrentAsProfile() async {
    final profileName = _profileController.text.trim();
    if (profileName.isEmpty) {
      return;
    }

    await _profileService.saveProfile(
      profileName,
      ref.read(keyboardSettingsProvider),
    );
    await _loadProfiles();
    _profileController.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved profile "$profileName".')),
      );
    }
  }

  Future<void> _applyProfile(String profileName,
      {bool showSnack = true}) async {
    final profile = await _profileService.loadProfile(profileName);
    if (profile == null) {
      return;
    }

    ref.read(keyboardSettingsProvider.notifier).state = profile;
    await _profileService.setActiveProfile(profileName);
    if (mounted) {
      setState(() {
        _activeProfile = profileName;
      });
      if (showSnack) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Loaded profile "$profileName".')),
        );
      }
    }
  }

  Future<void> _deleteProfile(String profileName) async {
    await _profileService.deleteProfile(profileName);
    if (mounted) {
      await _loadProfiles();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted profile "$profileName".')),
      );
    }
  }

  Future<void> _addDictionaryWord() async {
    final word = _dictionaryController.text.trim();
    if (word.isEmpty) {
      return;
    }

    await ref.read(personalDictionaryProvider.notifier).addWord(word);
    _dictionaryController.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added "$word" to personal dictionary.')),
      );
    }
  }

  Future<void> _removeDictionaryWord(String word) async {
    await ref.read(personalDictionaryProvider.notifier).removeWord(word);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed "$word" from personal dictionary.')),
      );
    }
  }

  void _openThemePicker(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return ListView(
          children: [
            for (final preset in KeyboardTheme.themePresets)
              ListTile(
                title: Text(preset.name),
                onTap: () {
                  ref
                      .read(keyboardSettingsProvider.notifier)
                      .updateTheme(preset);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        );
      },
    );
  }

  void _openSizeEditor(BuildContext context, WidgetRef ref) {
    final settings = ref.read(keyboardSettingsProvider);
    final widthCtl =
        TextEditingController(text: settings.windowWidth.toStringAsFixed(0));
    final heightCtl =
        TextEditingController(text: settings.windowHeight.toStringAsFixed(0));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Window Size'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: widthCtl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Width')),
            TextField(
                controller: heightCtl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Height')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final w = double.tryParse(widthCtl.text) ?? settings.windowWidth;
              final h =
                  double.tryParse(heightCtl.text) ?? settings.windowHeight;
              ref
                  .read(keyboardSettingsProvider.notifier)
                  .updateWindowSize(w, h);
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

extension on KeyboardTheme {
  KeyboardTheme copyWith({double? opacity}) {
    return KeyboardTheme(
      id: id,
      name: name,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      backgroundColor: backgroundColor,
      textColor: textColor,
      cornerRadius: cornerRadius,
      keyHeight: keyHeight,
      fontSize: fontSize,
      fontFamily: fontFamily,
      opacity: opacity ?? this.opacity,
    );
  }
}
