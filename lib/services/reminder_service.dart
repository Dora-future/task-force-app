import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/event_item.dart';

/// Schedules consent-based event/task reminders on the current device.
class ReminderService {
  ReminderService._();

  static final ReminderService instance = ReminderService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  final Map<int, Timer> _foregroundTimers = {};
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }
    const initialization = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      linux: LinuxInitializationSettings(defaultActionName: 'Open Task Force'),
      web: WebInitializationSettings(),
      windows: WindowsInitializationSettings(
        appName: 'Task Force',
        appUserModelId: 'com.example.taskforce_app',
        guid: 'a91e27a8-26b4-4f6e-9d36-2c5d8cc9b407',
      ),
    );
    await _plugin.initialize(settings: initialization);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();
    if (kIsWeb) {
      final web = _plugin
          .resolvePlatformSpecificImplementation<
            WebFlutterLocalNotificationsPlugin
          >();
      if (web == null) return false;
      if (web.permissionStatus == WebNotificationPermission.granted) {
        return true;
      }
      await web.requestNotificationsPermission();
      return web.permissionStatus == WebNotificationPermission.granted;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      final mac = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      return await mac?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  Future<void> sync(
    List<EventItem> events,
    List<Map<String, dynamic>> tasks,
  ) async {
    await initialize();
    final enabled = await _preferences.getBool('reminders_enabled') ?? false;
    for (final timer in _foregroundTimers.values) {
      timer.cancel();
    }
    _foregroundTimers.clear();
    await _plugin.cancelAll();
    if (!enabled) return;

    final reminders = <({int id, String title, DateTime at, String body})>[];
    for (final event in events) {
      final when = event.reminderAt;
      if (when != null && when.isAfter(DateTime.now())) {
        reminders.add((
          id: _stableId('event:${event.id}'),
          title: event.title,
          at: when,
          body: 'Your Task Force event is coming up.',
        ));
      }
    }
    for (final task in tasks) {
      if (task['isComplete'] == true) continue;
      final explicit = _date(task['reminderAt']);
      final due = _date(task['dueAt']);
      final when = explicit ?? (due == null ? null : _atNine(due));
      if (when != null && when.isAfter(DateTime.now())) {
        final id = task['id'] as String? ?? task['name'] as String? ?? 'task';
        reminders.add((
          id: _stableId('task:$id'),
          title: task['name'] as String? ?? 'Task',
          at: when,
          body: 'A gentle reminder from Task Force.',
        ));
      }
    }
    reminders.sort((a, b) => a.at.compareTo(b.at));
    for (final reminder in reminders.take(60)) {
      await _schedule(reminder.id, reminder.title, reminder.body, reminder.at);
    }
  }

  DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  DateTime _atNine(DateTime value) =>
      DateTime(value.year, value.month, value.day, 9);

  int _stableId(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  Future<void> _schedule(int id, String title, String body, DateTime at) async {
    final details = const NotificationDetails(
      android: AndroidNotificationDetails(
        'taskforce_reminders',
        'Task reminders',
        channelDescription: 'Task and event reminders you choose to receive.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
      macOS: DarwinNotificationDetails(),
      linux: LinuxNotificationDetails(defaultActionName: 'Open Task Force'),
    );
    final delay = at.difference(DateTime.now());
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux) {
      _foregroundTimers[id] = Timer(delay, () async {
        try {
          await _plugin.show(
            id: id,
            title: title,
            body: body,
            notificationDetails: details,
          );
        } catch (_) {}
      });
      return;
    }
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'taskforce-reminder:$id',
    );
  }
}
