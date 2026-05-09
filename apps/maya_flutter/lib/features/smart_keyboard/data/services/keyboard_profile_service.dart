import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/models.dart';

class KeyboardProfileService {
  static const String _profileNamesKey = 'smart_keyboard_profile_names';
  static const String _activeProfileKey = 'smart_keyboard_active_profile';
  static String _profileKey(String name) => 'smart_keyboard_profile_$name';

  Future<List<String>> listProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final profiles = prefs.getStringList(_profileNamesKey) ?? const <String>[];
    return List<String>.from(profiles);
  }

  Future<String?> activeProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeProfileKey);
  }

  Future<void> setActiveProfile(String? name) async {
    final prefs = await SharedPreferences.getInstance();
    if (name == null || name.trim().isEmpty) {
      await prefs.remove(_activeProfileKey);
      return;
    }
    await prefs.setString(_activeProfileKey, name.trim());
  }

  Future<void> saveProfile(String name, KeyboardSettings settings) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Profile name cannot be empty.');
    }

    final prefs = await SharedPreferences.getInstance();
    final profiles = await listProfiles();
    if (!profiles.contains(trimmed)) {
      profiles.add(trimmed);
      await prefs.setStringList(_profileNamesKey, profiles);
    }
    await prefs.setString(_profileKey(trimmed), jsonEncode(settings.toJson()));
    await setActiveProfile(trimmed);
  }

  Future<KeyboardSettings?> loadProfile(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey(name.trim()));
    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return KeyboardSettings.fromJson(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteProfile(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = name.trim();
    final profiles = await listProfiles();
    profiles.removeWhere((value) => value == trimmed);
    await prefs.setStringList(_profileNamesKey, profiles);
    await prefs.remove(_profileKey(trimmed));
    final active = await activeProfile();
    if (active == trimmed) {
      await setActiveProfile(null);
    }
  }
}
