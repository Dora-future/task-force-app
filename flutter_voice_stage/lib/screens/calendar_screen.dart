import 'package:flutter/material.dart';

import '../models/event_item.dart';
import '../services/app_preferences.dart';
import '../services/reminder_service.dart';
import '../services/taskforce_data_store.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.initialView = 'calendar'});

  final String initialView;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const Color navy = Color(0xFF0B1330);
  static const Color blue = Color(0xFF163A70);
  static const Color gold = Color(0xFFF4C95D);

  final TaskForceDataStore _store = TaskForceDataStore.instance;
  final List<EventItem> _events = [];
  final List<Map<String, dynamic>> _tasks = [];
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _load();
  }

  void _load() {
    _onStoreChanged();
    if (mounted) setState(() => _loading = false);
  }

  void _onStoreChanged() {
    if (!mounted) return;
    setState(() {
      _events
        ..clear()
        ..addAll(_store.events);
      _tasks
        ..clear()
        ..addAll(_store.tasks);
    });
  }

  DateTime? _taskDate(Map<String, dynamic> task) {
    final value = task['dueAt'];
    if (value is! String) return null;
    return DateTime.tryParse(value);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<EventItem> get _selectedEvents =>
      _events.where((event) => _sameDay(event.startsAt, _selected)).toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  List<Map<String, dynamic>> get _selectedTasks => _tasks.where((task) {
    final due = _taskDate(task);
    return due != null && _sameDay(due, _selected);
  }).toList();

  List<Map<String, dynamic>> get _unscheduledTasks =>
      _tasks.where((task) => _taskDate(task) == null).toList();

  int _activityCount(DateTime day) {
    final eventCount = _events
        .where((event) => _sameDay(event.startsAt, day))
        .length;
    final taskCount = _tasks.where((task) {
      final due = _taskDate(task);
      return due != null && _sameDay(due, day);
    }).length;
    return eventCount + taskCount;
  }

  List<DateTime> get _calendarDays {
    final first = DateTime(_month.year, _month.month, 1);
    final mondayOffset = first.weekday - DateTime.monday;
    final start = first.subtract(Duration(days: mondayOffset));
    return List.generate(
      42,
      (index) => DateUtils.dateOnly(start.add(Duration(days: index))),
    );
  }

  Future<void> _saveEvents() => _store.saveEvents(_events);

  Future<void> _saveTasks() => _store.saveTasks(_tasks);

  Future<void> _addEvent() async {
    final title = TextEditingController();
    final notes = TextEditingController();
    TimeOfDay time = TimeOfDay.now();
    int reminderMinutes = -1;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text('Add event · ${_dateLabel(_selected)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Event name'),
              ),
              TextField(
                controller: notes,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: time,
                  );
                  if (picked != null) setDialog(() => time = picked);
                },
                icon: const Icon(Icons.schedule),
                label: Text(time.format(context)),
              ),
              DropdownButtonFormField<int>(
                initialValue: reminderMinutes,
                decoration: const InputDecoration(labelText: 'Reminder'),
                items: const [
                  DropdownMenuItem(value: -1, child: Text('No reminder')),
                  DropdownMenuItem(value: 0, child: Text('At event time')),
                  DropdownMenuItem(value: 10, child: Text('10 minutes before')),
                  DropdownMenuItem(value: 60, child: Text('1 hour before')),
                ],
                onChanged: (value) {
                  if (value != null) setDialog(() => reminderMinutes = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save event'),
            ),
          ],
        ),
      ),
    );
    if (result == true && title.text.trim().isNotEmpty) {
      final start = DateTime(
        _selected.year,
        _selected.month,
        _selected.day,
        time.hour,
        time.minute,
      );
      setState(
        () => _events.add(
          EventItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: title.text.trim(),
            startsAt: start,
            notes: notes.text.trim(),
            reminderAt: reminderMinutes < 0
                ? null
                : start.subtract(Duration(minutes: reminderMinutes)),
          ),
        ),
      );
      await _saveEvents();
    }
    title.dispose();
    notes.dispose();
  }

  Future<void> _addTask() async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add task · ${_dateLabel(_selected)}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Task'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save task'),
          ),
        ],
      ),
    );
    if (result == true && controller.text.trim().isNotEmpty) {
      setState(
        () => _tasks.add({
          'id': DateTime.now().microsecondsSinceEpoch.toString(),
          'name': controller.text.trim(),
          'isComplete': false,
          'dueAt': _selected.toIso8601String(),
        }),
      );
      await _saveTasks();
    }
    controller.dispose();
  }

  Future<void> _scheduleTask(Map<String, dynamic> task) async {
    setState(() => task['dueAt'] = _selected.toIso8601String());
    await _saveTasks();
  }

  Future<void> _toggleTask(Map<String, dynamic> task, bool value) async {
    setState(() => task['isComplete'] = value);
    await _saveTasks();
  }

  Future<void> _deleteEvent(EventItem event) async {
    setState(() => _events.removeWhere((saved) => saved.id == event.id));
    await _saveEvents();
  }

  Future<void> _deleteTask(Map<String, dynamic> task) async {
    setState(() => _tasks.remove(task));
    await _saveTasks();
  }

  Future<void> _message(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _dateLabel(DateTime date) => '${date.day}/${date.month}/${date.year}';

  Future<void> _enableNotifications() async {
    final granted = await ReminderService.instance.requestPermission();
    if (!mounted) return;
    if (!granted) {
      await _message(
        'Allow notifications in your device or browser settings to receive reminders.',
      );
      return;
    }
    if (!TaskForcePreferences.instance.boolean('reminders_enabled', false)) {
      await TaskForcePreferences.instance.setValue('reminders_enabled', true);
    }
    await _store.syncReminders();
    await _message(
      'Notifications are enabled. Event and task reminders are synced.',
    );
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: navy,
    appBar: AppBar(
      backgroundColor: blue,
      foregroundColor: Colors.white,
      title: Text(
        widget.initialView == 'reminders' ? 'Reminders & calendar' : 'Calendar',
      ),
      actions: [
        IconButton(
          tooltip: 'Enable reminders',
          onPressed: _enableNotifications,
          icon: const Icon(Icons.notifications_active_outlined),
        ),
        IconButton(
          tooltip: 'Previous month',
          onPressed: () =>
              setState(() => _month = DateTime(_month.year, _month.month - 1)),
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: () =>
              setState(() => _month = DateTime(_month.year, _month.month + 1)),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    ),
    floatingActionButton: PopupMenuButton<String>(
      tooltip: 'Add to calendar',
      onSelected: (value) => value == 'event' ? _addEvent() : _addTask(),
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'task', child: Text('Add task')),
        PopupMenuItem(value: 'event', child: Text('Add event')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
        decoration: BoxDecoration(
          color: gold,
          borderRadius: BorderRadius.circular(28),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, color: navy),
            SizedBox(width: 7),
            Text(
              'Add',
              style: TextStyle(color: navy, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
            children: [
              _monthGrid(),
              const SizedBox(height: 16),
              Text(
                _dateLabel(_selected),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (_selectedEvents.isEmpty && _selectedTasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Nothing scheduled for this day.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ..._selectedEvents.map(_eventTile),
              ..._selectedTasks.map(_taskTile),
              if (_unscheduledTasks.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Unscheduled tasks (${_unscheduledTasks.length})',
                  style: const TextStyle(
                    color: gold,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                ..._unscheduledTasks.map(_unscheduledTile),
              ],
              const SizedBox(height: 12),
              const Text(
                'Events and tasks added here, in Event Organiser, Task Manager, and approved AI plans share this device calendar.',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
  );

  Widget _monthGrid() {
    final days = _calendarDays;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: blue,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF45679B)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
                icon: const Icon(Icons.chevron_left, color: Colors.white),
              ),
              Text(
                '${_month.year} ${_month.monthName}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                ),
                icon: const Icon(Icons.chevron_right, color: Colors.white),
              ),
            ],
          ),
          Row(
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          day,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          for (int week = 0; week < 6; week++)
            Row(
              children: [
                for (int day = 0; day < 7; day++)
                  _dayCell(days[week * 7 + day]),
              ],
            ),
          const SizedBox(height: 5),
          const Row(
            children: [
              Icon(Icons.circle, color: gold, size: 7),
              SizedBox(width: 5),
              Text(
                'Tasks or events',
                style: TextStyle(color: Colors.white60, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dayCell(DateTime date) {
    final bool selected = _sameDay(date, _selected);
    final bool inMonth = date.month == _month.month;
    final int count = _activityCount(date);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() {
            _selected = date;
            _month = DateTime(date.year, date.month);
          }),
          child: Container(
            height: 42,
            decoration: BoxDecoration(
              color: selected ? gold : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: selected
                        ? navy
                        : (inMonth ? Colors.white : Colors.white38),
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: count > 0
                        ? (selected ? navy : gold)
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _eventTile(EventItem event) => Card(
    color: const Color(0xFF1C3155),
    child: ListTile(
      leading: const Icon(Icons.event, color: gold),
      title: Text(event.title, style: const TextStyle(color: Colors.white)),
      subtitle: Text(
        '${TimeOfDay.fromDateTime(event.startsAt).format(context)}'
        '${event.reminderAt == null ? '' : ' · reminder set'}'
        '${event.notes.isEmpty ? '' : ' · ${event.notes}'}',
        style: const TextStyle(color: Colors.white70),
      ),
      trailing: IconButton(
        tooltip: 'Delete event',
        onPressed: () => _deleteEvent(event),
        icon: const Icon(Icons.delete_outline, color: Colors.white70),
      ),
    ),
  );

  Widget _taskTile(Map<String, dynamic> task) => Card(
    color: const Color(0xFF1C3155),
    child: CheckboxListTile(
      value: task['isComplete'] as bool? ?? false,
      activeColor: gold,
      checkColor: navy,
      secondary: IconButton(
        tooltip: 'Delete task',
        onPressed: () => _deleteTask(task),
        icon: const Icon(Icons.delete_outline, color: Colors.white70),
      ),
      title: Text(
        task['name'] as String? ?? 'Task',
        style: const TextStyle(color: Colors.white),
      ),
      subtitle: Text(
        [
          'Task',
          if ((task['notes'] as String? ?? '').trim().isNotEmpty)
            (task['notes'] as String).trim(),
          if (task['reminderAt'] is String) 'Reminder set',
        ].join(' · '),
        style: const TextStyle(color: Colors.white60),
      ),
      onChanged: (value) => _toggleTask(task, value ?? false),
    ),
  );

  Widget _unscheduledTile(Map<String, dynamic> task) => Card(
    color: const Color(0xFF1C3155),
    child: ListTile(
      leading: const Icon(Icons.checklist, color: gold),
      title: Text(
        task['name'] as String? ?? 'Task',
        style: const TextStyle(color: Colors.white),
      ),
      subtitle: const Text(
        'No due date',
        style: TextStyle(color: Colors.white60),
      ),
      trailing: IconButton(
        tooltip: 'Schedule for selected date',
        onPressed: () => _scheduleTask(task),
        icon: const Icon(Icons.event_available, color: gold),
      ),
    ),
  );
}

extension on DateTime {
  String get monthName => const [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ][month - 1];
}
