import 'package:shared_preferences/shared_preferences.dart';

import '../models/mood_assessment.dart';

/// Stores only the user's selected mood category, never check-in text or photos.
class MoodContextStore {
  static const _moodKey = 'mood_for_ai_planning';
  static const _savedAtKey = 'mood_for_ai_planning_saved_at';
  static const _validFor = Duration(hours: 24);

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<Mood?> read() async {
    final savedValue = await _preferences.getString(_moodKey);
    final savedAtValue = await _preferences.getString(_savedAtKey);
    final savedAt = savedAtValue == null
        ? null
        : DateTime.tryParse(savedAtValue);
    if (savedValue == null || savedAt == null) return null;
    final age = DateTime.now().difference(savedAt);
    if (age.isNegative || age > _validFor) {
      await clear();
      return null;
    }
    for (final mood in Mood.values) {
      if (mood.name == savedValue) {
        if (mood == Mood.unsure) {
          await clear();
          return null;
        }
        return mood;
      }
    }
    return null;
  }

  Future<void> save(Mood mood) async {
    if (mood == Mood.unsure) return clear();
    await _preferences.setString(_moodKey, mood.name);
    await _preferences.setString(_savedAtKey, DateTime.now().toIso8601String());
  }

  Future<void> clear() async {
    await _preferences.remove(_moodKey);
    await _preferences.remove(_savedAtKey);
  }
}
