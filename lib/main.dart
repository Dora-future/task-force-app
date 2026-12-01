import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/ai_planner_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/event_organizer_screen.dart';
import 'screens/login_screen.dart';
import 'screens/mood_check_in_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/voice_notes_screen.dart';
import 'services/app_preferences.dart';
import 'services/local_auth_session.dart';
import 'services/reminder_service.dart';
import 'services/taskforce_data_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await TaskForcePreferences.instance.load();
  } catch (error) {
    debugPrint('Preferences could not be loaded: $error');
  }
  try {
    await TaskForceDataStore.instance.load();
  } catch (error) {
    debugPrint('Local calendar data could not be loaded: $error');
  }
  runApp(const MyApp());
  unawaited(_initializeReminderServices());
}

Future<void> _initializeReminderServices() async {
  try {
    await ReminderService.instance.initialize();
    await TaskForceDataStore.instance.syncReminders();
  } catch (error) {
    // Notification setup is optional and must never prevent the app rendering.
    debugPrint('Local notifications are unavailable: $error');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final TaskForcePreferences preferences = TaskForcePreferences.instance;
    return AnimatedBuilder(
      animation: preferences,
      builder: (context, _) => MaterialApp(
        title: 'Task Force',
        themeMode: preferences.themeMode,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            contrastLevel: preferences.highContrast ? 1 : 0,
          ),
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
            contrastLevel: preferences.highContrast ? 1 : 0,
          ),
        ),
        routes: {
          '/tasks': (context) => const TaskManagerScreen(),
          '/settings': (context) => const SettingsScreen(),
          '/login': (context) => const LoginScreen(),
        },
        builder: (context, child) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(preferences.largeText ? 1.15 : 1.0),
              disableAnimations:
                  preferences.reduceMotion || media.disableAnimations,
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const MyHomePage(title: 'Task Force HOME'),
      ),
    );
  }
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        title: Text(title, style: const TextStyle(color: Colors.white)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ValueListenableBuilder<String?>(
              valueListenable: LocalAuthSession.instance.username,
              builder: (context, username, _) {
                if (username == null) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C3155),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF4C95D)),
                  ),
                  child: ListTile(
                    leading: const Icon(
                      Icons.verified_user_outlined,
                      color: Color(0xFFF4C95D),
                    ),
                    title: Text(
                      'Signed in as $username',
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: const Text(
                      'Local developer session',
                      style: TextStyle(color: Colors.white70),
                    ),
                    trailing: TextButton(
                      onPressed: LocalAuthSession.instance.signOut,
                      child: const Text('Sign out'),
                    ),
                  ),
                );
              },
            ),
            Image.asset(
              'lib/assets/images/2.jpg',
              width: 320,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF163A70),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: Text(
                      'App Main Menu',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(
                    color: Color(0xFFF4C95D),
                    thickness: 3,
                    indent: 50,
                    endIndent: 50,
                  ),
                  const SizedBox(height: 8),
                  ...[
                    'Settings and Privacy',
                    'Login / Register',
                    'Task manager',
                    'Voice notes',
                    'File manager',
                    'Calendar tools',
                    'Event organiser',
                    'Reminders',
                    'Notifications',
                    'Accessibility features',
                    'AI Task Planner',
                    'Mood check-in',
                  ].map(
                    (item) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item,
                        style: const TextStyle(color: Colors.white),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: Colors.white70,
                      ),
                      onTap: () {
                        final Widget screen;

                        if (item == 'Settings and Privacy') {
                          screen = const SettingsScreen();
                        } else if (item == 'Task manager') {
                          screen = const TaskManagerScreen();
                        } else if (item == 'Calendar tools') {
                          screen = const CalendarScreen();
                        } else if (item == 'Reminders' ||
                            item == 'Notifications') {
                          screen = const CalendarScreen(
                            initialView: 'reminders',
                          );
                        } else if (item == 'Event organiser') {
                          screen = const EventOrganizerScreen();
                        } else if (item == 'AI Task Planner') {
                          screen = const AiPlannerScreen();
                        } else if (item == 'Mood check-in') {
                          screen = const MoodCheckInScreen();
                        } else if (item == 'Voice notes') {
                          screen = const VoiceNotesScreen();
                        } else if (item == 'Login / Register') {
                          screen = const LoginScreen();
                        } else {
                          screen = MenuScreen(title: item);
                        }

                        Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(builder: (context) => screen),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _TaskForceAboutCard(),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFFF4C95D),
        selectedItemColor: const Color(0xFF163A70),
        unselectedItemColor: const Color(0xFF29344B),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'Settings'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Login'),
          BottomNavigationBarItem(icon: Icon(Icons.view_list_outlined), label: 'Tasks'),
        ],
        onTap: (index) {
          if (index == 1) Navigator.pushNamed(context, '/settings');
          if (index == 2) Navigator.pushNamed(context, '/login');
          if (index == 3) Navigator.pushNamed(context, '/tasks');
        },
      ),
    );
  }
}

class _TaskForceAboutCard extends StatelessWidget {
  const _TaskForceAboutCard();

  static const Color _panel = Color(0xFF263D68);
  static const Color _gold = Color(0xFFF4C95D);
  static const Color _text = Color(0xFFF6F7FC);

  @override
  Widget build(BuildContext context) {
    const features = [
      'Create, view, edit, and delete tasks.',
      'Assign deadlines, priorities, and categories to tasks.',
      'AI-assisted task breakdown organizer.',
      'Set reminders and receive notifications for upcoming or overdue tasks.',
      'Support recurring tasks and routine management.',
      'Calendar integration, task views, and scheduled event management.',
      'Support voice input for adding tasks or reminders.',
      'Mark tasks as complete and track progress.',
      'Confirmation-based automation process; user approval required.',
      'Store user task data securely for later access and ongoing use.',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Neurodivergent Assistive Software System',
            style: TextStyle(
              color: _text,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              fontFamily: 'Georgia',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Assistive mobile application that combines AI-assisted automation with AI logic to support individuals experiencing executive function challenges. Practical support through task management, AI-assisted task breakdown, reminders, calendar integration, and voice input in a simple, accessible interface. Reducing cognitive overload and help manage everyday responsibilities more effectively.',
            style: TextStyle(color: _text, height: 1.55),
          ),
          const SizedBox(height: 14),
          const Text(
            'Features',
            style: TextStyle(
              color: _gold,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          for (var index = 0; index < features.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${index + 1}. ', style: const TextStyle(color: _gold)),
                  Expanded(
                    child: Text(
                      features[index],
                      style: const TextStyle(color: _text, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          const Divider(color: Colors.white30),
          const SizedBox(height: 8),
          const Text('Task Force', style: TextStyle(color: _text, fontWeight: FontWeight.bold, height: 1.5)),
          const SizedBox(height: 14),
          for (final label in [
            'Support center',
            'Contact us',
            'Education',
            'NHS patient information',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ', style: TextStyle(color: _gold)),
                  Expanded(
                    child: Text(label, style: const TextStyle(color: _text)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: Center(
        child: Text(
          '$title screen',
          style: const TextStyle(color: Colors.white, fontSize: 24),
        ),
      ),
    );
  }
}

class TaskManagerScreen extends StatefulWidget {
  const TaskManagerScreen({super.key});

  @override
  State<TaskManagerScreen> createState() => _TaskManagerScreenState();
}

class _TaskManagerScreenState extends State<TaskManagerScreen> {
  final List<_TaskEntry> _tasks = [];
  final TaskForceDataStore _store = TaskForceDataStore.instance;
  // Nullable backing fields also make hot reload safe: Flutter can retain an
  // existing State object after new fields are introduced.
  DateTime? _selectedDayValue;
  DateTime? _calendarMonthValue;
  DateTime get _selectedDay => _selectedDayValue ?? DateUtils.dateOnly(DateTime.now());
  set _selectedDay(DateTime value) => _selectedDayValue = value;
  DateTime get _calendarMonth => _calendarMonthValue ?? DateTime(_selectedDay.year, _selectedDay.month);
  set _calendarMonth(DateTime value) => _calendarMonthValue = value;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _store.addListener(_onStoreChanged);
  }

  void _loadTasks() {
    final loadedTasks = _store.tasks.map(_TaskEntry.fromJson).toList();
    if (!mounted) {
      return;
    }

    setState(() {
      _tasks
        ..clear()
        ..addAll(loadedTasks);
    });
  }

  void _onStoreChanged() => _loadTasks();

  Future<void> _saveTasks() =>
      _store.saveTasks(_tasks.map((task) => task.toJson()).toList());

  Future<void> _quickAddTask() async {
    final title = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New task'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, autofocus: true, decoration: const InputDecoration(labelText: 'Task')),
          TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add task')),
        ],
      ),
    );
    if (result == true && title.text.trim().isNotEmpty) {
      setState(() => _tasks.add(_TaskEntry(title.text.trim(), dueAt: _selectedDay, notes: notes.text.trim())));
      await _saveTasks();
    }
    title.dispose();
    notes.dispose();
  }

  Future<void> _openTaskMenu(String item) async {
    switch (item) {
      case 'New task':
        await _quickAddTask();
      case 'Scheduled task':
      case 'Monthly view':
      case 'Calendar':
        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => CalendarScreen(initialView: 'monthly', initialDate: _selectedDay)));
      case 'Weekly view':
        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => CalendarScreen(initialView: 'weekly', initialDate: _selectedDay)));
      case 'Yearly view':
        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => CalendarScreen(initialView: 'yearly', initialDate: _selectedDay)));
      case 'Voice notes':
        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const VoiceNotesScreen()));
      case 'Events':
        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const EventOrganizerScreen()));
      case 'Daily task':
        await showDialog<void>(context: context, builder: (context) => AlertDialog(
          title: Text('Tasks · ${_selectedDay.day}/${_selectedDay.month}/${_selectedDay.year}'),
          content: SizedBox(width: 360, child: _tasks.where((task) => task.dueAt != null && DateUtils.isSameDay(task.dueAt, _selectedDay)).isEmpty
            ? const Text('No tasks scheduled for this day.')
            : Column(mainAxisSize: MainAxisSize.min, children: _tasks.where((task) => task.dueAt != null && DateUtils.isSameDay(task.dueAt, _selectedDay)).map((task) => ListTile(title: Text(task.name), subtitle: task.notes.isEmpty ? null : Text(task.notes))).toList())),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
        ));
      case 'Daily view':
        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => CalendarScreen(initialView: 'daily', initialDate: _selectedDay)));
    }
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool showCompleted = TaskForcePreferences.instance.boolean(
      'show_completed_tasks',
      true,
    );
    final List<_TaskEntry> visibleTasks = showCompleted
        ? _tasks
        : _tasks.where((task) => !task.isComplete).toList();
    final first = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final offset = first.weekday - DateTime.monday;
    final days = List.generate(42, (i) => first.subtract(Duration(days: offset)).add(Duration(days: i)));
    const menuItems = ['New task', 'Scheduled task', 'Voice notes', 'Events', 'Daily task', 'Monthly view', 'Weekly view', 'Yearly view', 'Daily view', 'Calendar'];
    return Scaffold(
      backgroundColor: const Color(0xFF101A3B),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 430), child: Column(children: [
        Container(height: 46, margin: const EdgeInsets.fromLTRB(12, 7, 12, 10), padding: const EdgeInsets.symmetric(horizontal: 15), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF7437FF), Color(0xFF3C5EF4)]), borderRadius: BorderRadius.circular(26)), child: const Row(children: [Icon(Icons.menu, color: Colors.white, size: 20), Spacer(), Icon(Icons.visibility_outlined, color: Colors.white70, size: 17), SizedBox(width: 15), Icon(Icons.notifications_none, color: Colors.white70, size: 17), SizedBox(width: 15), Icon(Icons.search, color: Colors.white70, size: 18)])),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: Column(children: [
          Container(padding: const EdgeInsets.fromLTRB(8, 5, 8, 7), decoration: BoxDecoration(color: const Color(0xFFF5F5F8), borderRadius: BorderRadius.circular(22)), child: Column(children: [
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _calendarMonth = DateTime(_calendarMonth.year, _calendarMonth.month - 1)),
                  icon: const Icon(Icons.chevron_left, size: 18),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _chooseCustomDay,
                    child: Center(
                      child: Text(
                        '${_calendarMonth.year} · ${const ['January','February','March','April','May','June','July','August','September','October','November','December'][_calendarMonth.month - 1]} · ${_selectedDay.day}',
                        style: const TextStyle(color: Color(0xFF4A4A4A), fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _calendarMonth = DateTime(_calendarMonth.year, _calendarMonth.month + 1)),
                  icon: const Icon(Icons.chevron_right, size: 18),
                ),
              ],
            ),
            Row(children: [for (final d in const ['M','T','W','T','F','S','S']) Expanded(child: Center(child: Text(d, style: const TextStyle(color: Color(0xFF777777), fontSize: 10))))]),
            for (var row = 0; row < 6; row++) Row(children: [for (var col = 0; col < 7; col++) _calendarDate(days[row * 7 + col])]),
          ])),
          const SizedBox(height: 8),
          _selectedDayAgenda(),
          const SizedBox(height: 12),
          Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(17, 12, 17, 13), decoration: BoxDecoration(color: const Color(0xFF204576), borderRadius: BorderRadius.circular(21), border: Border.all(color: const Color(0xFF38649A))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Center(child: Column(children: [Text('Task management', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800, fontFamily: 'Georgia')), SizedBox(height: 3), SizedBox(width: 120, child: Divider(color: Color(0xFFF4C95D), thickness: 2, height: 3))])),
            const SizedBox(height: 7),
            for (final item in menuItems) InkWell(onTap: () => _openTaskMenu(item), child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(children: [const Text('•  ', style: TextStyle(color: Colors.white, fontSize: 16)), Text(item, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'Georgia'))]))),
          ])),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(20), child: Stack(alignment: Alignment.bottomCenter, children: [Image.asset('lib/assets/images/2.jpg', height: 170, width: double.infinity, fit: BoxFit.cover), Container(margin: const EdgeInsets.all(12), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), width: double.infinity, decoration: BoxDecoration(color: const Color(0xCC163A70), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF5478AC))), child: const Text('TIME, TASKS, EVENTS, AND REMINDERS TOGETHER', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)))])),
          if (visibleTasks.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(children: [const Expanded(child: Text('Your tasks', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18))), IconButton(onPressed: _quickAddTask, icon: const Icon(Icons.add_circle, color: Color(0xFFF4C95D)))]),
            for (final task in visibleTasks) CheckboxListTile(value: task.isComplete, activeColor: const Color(0xFFF4C95D), title: Text(task.name, style: const TextStyle(color: Colors.white)), subtitle: task.notes.isEmpty ? null : Text(task.notes, style: const TextStyle(color: Colors.white70)), onChanged: (v) async { setState(() => task.isComplete = v ?? false); await _saveTasks(); }),
          ],
        ]))),
      ])))),
      bottomNavigationBar: BottomNavigationBar(currentIndex: 3, type: BottomNavigationBarType.fixed, backgroundColor: const Color(0xFFF4C95D), selectedItemColor: const Color(0xFF163A70), unselectedItemColor: const Color(0xFF29344B), items: const [BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'), BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'Settings'), BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Login'), BottomNavigationBarItem(icon: Icon(Icons.view_list_outlined), label: 'Tasks')], onTap: (index) { if (index == 0) Navigator.popUntil(context, (route) => route.isFirst); if (index == 1) Navigator.pushNamed(context, '/settings'); if (index == 2) Navigator.pushNamed(context, '/login'); }),
    );
  }

  Future<void> _chooseCustomDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _selectedDay = DateUtils.dateOnly(picked);
        _calendarMonth = DateTime(picked.year, picked.month);
      });
    }
  }

  Widget _selectedDayAgenda() {
    final tasks = _tasks.where((task) => task.dueAt != null && DateUtils.isSameDay(task.dueAt, _selectedDay)).toList();
    final events = _store.events.where((event) => DateUtils.isSameDay(event.startsAt, _selectedDay)).toList();
    final bool highlightToday = tasks.isNotEmpty && DateUtils.isSameDay(_selectedDay, DateTime.now());
    const Color todayText = Color(0xFF8B1E1E);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: highlightToday ? const Color(0xFFFFB74D) : const Color(0xFF14294C),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: highlightToday ? const Color(0xFFE66A3A) : const Color(0xFF45679B)),
      ),
      child: Row(children: [
        Expanded(child: Text('${_selectedDay.day}/${_selectedDay.month}/${_selectedDay.year} · ${tasks.length} tasks · ${events.length} events', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: highlightToday ? todayText : Colors.white, fontSize: 11, fontWeight: highlightToday ? FontWeight.w700 : FontWeight.normal))),
        TextButton(onPressed: () => _openTaskMenu('Daily view'), style: TextButton.styleFrom(foregroundColor: highlightToday ? todayText : null), child: const Text('Day view')),
        IconButton(visualDensity: VisualDensity.compact, tooltip: 'Add task to selected day', onPressed: _quickAddTask, icon: Icon(Icons.add_task, color: highlightToday ? todayText : const Color(0xFFF4C95D), size: 19)),
      ]),
    );
  }

  Widget _calendarDate(DateTime day) {
    final bool selected = DateUtils.isSameDay(day, _selectedDay);
    final bool inMonth = day.month == _calendarMonth.month;
    final bool hasItems = _tasks.any((task) => task.dueAt != null && DateUtils.isSameDay(task.dueAt, day)) || _store.events.any((event) => DateUtils.isSameDay(event.startsAt, day));
    return Expanded(child: Padding(padding: const EdgeInsets.all(1), child: Material(color: Colors.transparent, child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() { _selectedDay = day; _calendarMonth = DateTime(day.year, day.month); }),
      child: SizedBox(height: 31, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 23, height: 23, alignment: Alignment.center, decoration: BoxDecoration(color: selected ? const Color(0xFFF4C95D) : Colors.transparent, shape: BoxShape.circle), child: Text('${day.day}', style: TextStyle(color: selected ? const Color(0xFF122046) : (inMonth ? const Color(0xFF343434) : const Color(0xFFAAAAAA)), fontSize: 10, fontWeight: selected ? FontWeight.bold : FontWeight.normal))),
        Container(width: 3, height: 3, decoration: BoxDecoration(color: hasItems ? const Color(0xFF3C5EF4) : Colors.transparent, shape: BoxShape.circle)),
      ])),
    ))));
  }
}

class _TaskEntry {
  _TaskEntry(this.name, {String? id, this.isComplete = false, this.dueAt, this.notes = ''})
    : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  final String id;
  final String name;
  bool isComplete;
  final DateTime? dueAt;
  final String notes;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'isComplete': isComplete,
      'dueAt': dueAt?.toIso8601String(),
      'notes': notes,
    };
  }

  factory _TaskEntry.fromJson(Map<String, dynamic> json) {
    return _TaskEntry(
      json['name'] as String,
      id: json['id'] as String?,
      isComplete: json['isComplete'] as bool? ?? false,
      dueAt: json['dueAt'] is String
          ? DateTime.tryParse(json['dueAt'] as String)
          : null,
      notes: json['notes'] as String? ?? '',
    );
  }
}
