import 'package:flutter/material.dart';

import '../models/event_item.dart';
import '../services/app_preferences.dart';
import '../services/reminder_service.dart';
import '../services/taskforce_data_store.dart';
import '../widgets/reminder_offset_picker.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.initialView = 'monthly', this.initialDate});

  final String initialView;
  final DateTime? initialDate;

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
  late DateTime _month;
  late DateTime _selected;
  late String _view;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selected = DateUtils.dateOnly(widget.initialDate ?? DateTime.now());
    _month = DateTime(_selected.year, _selected.month);
    _view = const ['daily', 'weekly', 'monthly', 'yearly'].contains(widget.initialView)
        ? widget.initialView
        : 'monthly';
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

  List<DateTime> _monthDays(DateTime month) {
    final first = DateTime(month.year, month.month, 1);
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
    ReminderOffset reminderOffset = ReminderOffset.none;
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
              ReminderOffsetPicker(
                key: ValueKey(reminderOffset.id),
                initial: reminderOffset,
                onChanged: (value) => setDialog(() => reminderOffset = value),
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
      final reminderAt = reminderOffset.before(start);
      if (reminderAt != null && reminderAt.isAfter(DateTime.now())) {
        final granted = await ReminderService.instance.requestPermission();
        if (!granted) {
          await _message('Event saved without notifications. Allow notifications to receive reminders.');
        } else {
          await TaskForcePreferences.instance.setValue('reminders_enabled', true);
        }
      }
      setState(
        () => _events.add(
          EventItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: title.text.trim(),
            startsAt: start,
            notes: notes.text.trim(),
            reminderAt: reminderAt,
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
    ReminderOffset reminderOffset = ReminderOffset.none;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
        title: Text('Add task · ${_dateLabel(_selected)}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: controller, autofocus: true, decoration: const InputDecoration(labelText: 'Task')),
          ReminderOffsetPicker(initial: reminderOffset, onChanged: (value) => setDialog(() => reminderOffset = value)),
        ]),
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
      )),
    );
    if (result == true && controller.text.trim().isNotEmpty) {
      final dueAt = DateTime(_selected.year, _selected.month, _selected.day, 9);
      final reminderAt = reminderOffset.before(dueAt);
      if (reminderAt != null && reminderAt.isAfter(DateTime.now())) {
        final granted = await ReminderService.instance.requestPermission();
        if (!granted) {
          await _message('Task saved without notifications. Allow notifications to receive reminders.');
        } else {
          await TaskForcePreferences.instance.setValue('reminders_enabled', true);
        }
      }
      setState(
        () => _tasks.add({
          'id': DateTime.now().microsecondsSinceEpoch.toString(),
          'name': controller.text.trim(),
          'isComplete': false,
          'dueAt': dueAt.toIso8601String(),
          'reminderAt': reminderAt?.toIso8601String(),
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
              _viewSelector(),
              const SizedBox(height: 10),
              _calendarView(),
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

  Widget _viewSelector() => SegmentedButton<String>(
    segments: const [
      ButtonSegment(value: 'daily', label: Text('Day')),
      ButtonSegment(value: 'weekly', label: Text('Week')),
      ButtonSegment(value: 'monthly', label: Text('Month')),
      ButtonSegment(value: 'yearly', label: Text('Year')),
    ],
    selected: {_view},
    onSelectionChanged: (value) => setState(() => _view = value.first),
    style: ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? navy : Colors.white),
      backgroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? gold : blue),
    ),
  );

  Widget _calendarView() => switch (_view) {
    'daily' => _dailyHeader(),
    'weekly' => _weekView(),
    'yearly' => _yearView(),
    _ => _monthGrid(),
  };

  Widget _dailyHeader() => _rangeHeader(
    _dateLabel(_selected),
    onPrevious: () => setState(() => _selected = _selected.subtract(const Duration(days: 1))),
    onNext: () => setState(() => _selected = _selected.add(const Duration(days: 1))),
  );

  Widget _weekView() {
    final start = _selected.subtract(Duration(days: _selected.weekday - DateTime.monday));
    return _rangeHeader(
      '${_dateLabel(start)} – ${_dateLabel(start.add(const Duration(days: 6)))}',
      onPrevious: () => setState(() => _selected = _selected.subtract(const Duration(days: 7))),
      onNext: () => setState(() => _selected = _selected.add(const Duration(days: 7))),
      child: Row(children: [for (int i = 0; i < 7; i++) _dayCell(start.add(Duration(days: i)))]),
    );
  }

  Widget _yearView() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: blue, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF45679B))),
    child: Column(children: [
      _rangeHeader('${_selected.year}', onPrevious: () => setState(() => _selected = DateTime(_selected.year - 1, _selected.month, _selected.day)), onNext: () => setState(() => _selected = DateTime(_selected.year + 1, _selected.month, _selected.day))),
      for (int row = 0; row < 4; row++) Row(children: [for (int col = 0; col < 3; col++) _yearMonth(row * 3 + col + 1)]),
    ]),
  );

  Widget _yearMonth(int month) {
    final date = DateTime(_selected.year, month, 1);
    final count = _events.where((event) => event.startsAt.year == date.year && event.startsAt.month == date.month).length + _tasks.where((task) { final due = _taskDate(task); return due != null && due.year == date.year && due.month == date.month; }).length;
    return Expanded(child: Padding(padding: const EdgeInsets.all(3), child: InkWell(
      onTap: () => setState(() { _month = date; _view = 'monthly'; }),
      child: Container(height: 62, alignment: Alignment.center, decoration: BoxDecoration(color: _month.month == month && _month.year == _selected.year ? const Color(0xFF294E80) : const Color(0xFF142A50), borderRadius: BorderRadius.circular(10)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(date.monthName, style: const TextStyle(color: Colors.white, fontSize: 12)), const SizedBox(height: 3), Text('$count items', style: const TextStyle(color: Colors.white54, fontSize: 9))])),
    )));
  }

  Widget _rangeHeader(String title, {required VoidCallback onPrevious, required VoidCallback onNext, Widget? child}) => Container(
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 9),
    decoration: BoxDecoration(color: blue, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF45679B))),
    child: Column(children: [Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [IconButton(onPressed: onPrevious, icon: const Icon(Icons.chevron_left, color: Colors.white)), Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right, color: Colors.white))]), ?child]),
  );

  Widget _monthGrid() {
    final days = _monthDays(_month);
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
                onPressed: () => setState(() { _month = DateTime(_month.year, _month.month - 1); _selected = DateTime(_month.year, _month.month, 1); }),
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
                onPressed: () => setState(() { _month = DateTime(_month.year, _month.month + 1); _selected = DateTime(_month.year, _month.month, 1); }),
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
