import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event_item.dart';
import 'reminder_service.dart';
import 'local_auth_session.dart';
import 'taskforce_api.dart';

/// Single source of truth for the app's local schedule.
class TaskForceDataStore extends ChangeNotifier {
  TaskForceDataStore._();

  static final TaskForceDataStore instance = TaskForceDataStore._();
  final SharedPreferencesAsync _storage = SharedPreferencesAsync();
  final List<EventItem> _events = [];
  final List<Map<String, dynamic>> _tasks = [];
  Future<void> _writeTail = Future<void>.value();
  bool _loaded = false;

  List<EventItem> get events => List.unmodifiable(_events);
  bool get loaded => _loaded;
  List<Map<String, dynamic>> get tasks =>
      _tasks.map((task) => Map<String, dynamic>.from(task)).toList();

  Future<void> load() async {
    try {
      final eventsJson = await _storage.getString('events');
      final tasksJson = await _storage.getString('task_list');
      final events = eventsJson == null
          ? <EventItem>[]
          : (jsonDecode(eventsJson) as List<dynamic>)
                .map(
                  (value) => EventItem.fromJson(
                    Map<String, dynamic>.from(value as Map),
                  ),
                )
                .toList();
      final tasks = tasksJson == null
          ? <Map<String, dynamic>>[]
          : (jsonDecode(tasksJson) as List<dynamic>)
                .map((value) => Map<String, dynamic>.from(value as Map))
                .toList();
      var normalized = false;
      for (final task in tasks) {
        if (task['id'] is! String || (task['id'] as String).isEmpty) {
          task['id'] = _newId();
          normalized = true;
        }
      }
      _events
        ..clear()
        ..addAll(events);
      _tasks
        ..clear()
        ..addAll(tasks);
      _loaded = true;
      if (normalized) await _persist('task_list', jsonEncode(_tasks));
    } catch (_) {
      _events.clear();
      _tasks.clear();
      _loaded = true;
    }
    notifyListeners();
  }

  Future<void> saveEvents(List<EventItem> events) async {
    _events
      ..clear()
      ..addAll(events);
    notifyListeners();
    await _persist(
      'events',
      jsonEncode(_events.map((event) => event.toJson()).toList()),
    );
    await syncReminders();
  }

  Future<void> saveTasks(List<Map<String, dynamic>> tasks) async {
    _tasks
      ..clear()
      ..addAll(tasks.map((task) => Map<String, dynamic>.from(task)));
    for (final task in _tasks) {
      task.putIfAbsent('id', _newId);
    }
    notifyListeners();
    await _persist('task_list', jsonEncode(_tasks));
    if (LocalAuthSession.instance.token != null) {
      try { await TaskForceApi.instance.syncTasks(_tasks); } catch (_) { /* local changes remain saved for retry */ }
    }
    await syncReminders();
  }

  /// Creates at most one calendar task for each saved voice note.
  Future<String> createTaskFromVoiceNote({required String voiceNoteId, required String title, required String notes, required DateTime dueAt, required DateTime? reminderAt}) async {
    for (final task in _tasks) {
      if (task['sourceVoiceNoteId'] == voiceNoteId) return task['id'] as String;
    }
    final id = _newId();
    await saveTasks([..._tasks, {'id': id, 'name': title, 'isComplete': false, 'dueAt': dueAt.toIso8601String(), 'reminderAt': reminderAt?.toIso8601String(), 'notes': notes, 'sourceVoiceNoteId': voiceNoteId}]);
    return id;
  }

  /// Creates at most one calendar event for each saved voice note.
  Future<String> createEventFromVoiceNote({required String voiceNoteId, required String title, required String notes, required DateTime startsAt, required DateTime? reminderAt}) async {
    for (final event in _events) {
      if (event.sourceVoiceNoteId == voiceNoteId) return event.id;
    }
    final id = _newId();
    await saveEvents([..._events, EventItem(id: id, title: title, startsAt: startsAt, notes: notes, reminderAt: reminderAt, sourceVoiceNoteId: voiceNoteId)]);
    return id;
  }

  Future<void> syncReminders() =>
      ReminderService.instance.sync(_events, _tasks);

  Future<void> _persist(String key, String value) {
    final write = _writeTail.then((_) => _storage.setString(key, value));
    _writeTail = write.catchError((Object _) {});
    return write;
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();
}
