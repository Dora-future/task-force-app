import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TaskForcePreferences extends ChangeNotifier {
  TaskForcePreferences._();

  static final TaskForcePreferences instance = TaskForcePreferences._();
  final SharedPreferencesAsync _store = SharedPreferencesAsync();
  final Map<String, Object> _values = {};
  bool _loaded = false;
  bool get loaded => _loaded;

  String get name => string('profile_name', 'User');
  String get appearance => string('appearance', 'system');
  String get appearanceLabel => switch (appearance) {
    'light' => 'Light',
    'dark' => 'Dark',
    _ => 'System',
  };
  ThemeMode get themeMode => switch (appearance) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  bool get largeText => boolean('large_text');
  bool get reduceMotion => boolean('reduce_motion');
  bool get highContrast => boolean('high_contrast');

  bool boolean(String key, [bool fallback = false]) =>
      _values[key] is bool ? _values[key]! as bool : fallback;
  String string(String key, [String fallback = '']) =>
      _values[key] is String ? _values[key]! as String : fallback;

  Future<void> load() async {
    try {
      final String? saved = await _store.getString('taskforce_preferences');
      if (saved != null) {
        final Map<String, dynamic> decoded =
            jsonDecode(saved) as Map<String, dynamic>;
        _values
          ..clear()
          ..addAll(decoded.map((key, value) => MapEntry(key, value as Object)));
      }
    } catch (_) {
      _values.clear();
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setValue(String key, Object value) async {
    _values[key] = value;
    // A profile name is persisted data, not a setting that changes the app
    // shell. Avoid rebuilding MaterialApp while a settings dialog is closing.
    if (key != 'profile_name') notifyListeners();
    try {
      await _store.setString('taskforce_preferences', jsonEncode(_values));
    } catch (_) {
      // Settings remain active for this session when platform storage fails.
    }
  }

  Future<Map<String, Object?>> exportLocalData() async {
    final Map<String, Object?> data = {
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'profileName': name,
      'preferences': Map<String, Object>.from(_values),
    };
    for (final String key in [
      'task_list',
      'events',
      'mood_context',
      'mood_context_saved_at',
      'local_profile',
    ]) {
      final String? value = await _store.getString(key);
      if (value != null) {
        try {
          data[key] = jsonDecode(value);
        } catch (_) {
          data[key] = value;
        }
      }
    }
    return data;
  }

  Future<void> deleteLocalData() async {
    for (final String key in [
      'taskforce_preferences',
      'task_list',
      'events',
      'mood_context',
      'mood_context_saved_at',
      'local_profile',
    ]) {
      await _store.remove(key);
    }
    _values.clear();
    notifyListeners();
  }
}
