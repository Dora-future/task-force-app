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
import 'services/taskforce_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await TaskForcePreferences.instance.load();
  } catch (error) {
    debugPrint('Preferences could not be loaded: $error');
  }
  try {
    await LocalAuthSession.instance.load();
  } catch (error) {
    debugPrint('Account session could not be loaded: $error');
  }
  try {
    await TaskForceDataStore.instance.load();
    if (LocalAuthSession.instance.token != null) {
      try {
        final remoteTasks = await TaskForceApi.instance.loadTasks();
        await TaskForceDataStore.instance.saveTasks(remoteTasks);
      } catch (error) {
        debugPrint('Account tasks are unavailable; using local cache: $error');
      }
    }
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
          scaffoldBackgroundColor: const Color(0xFFF7F8FC),
          textTheme: ThemeData.light().textTheme.apply(bodyColor: const Color(0xFF17233D), displayColor: const Color(0xFF17233D)),
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.light,
            contrastLevel: preferences.highContrast ? 1 : 0,
          ),
        ),
        darkTheme: ThemeData(
          scaffoldBackgroundColor: const Color(0xFF0B1330),
          textTheme: ThemeData.dark().textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
            contrastLevel: preferences.highContrast ? 1 : 0,
          ),
        ),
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
                      'Account sync enabled',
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
            Container(
              width: 320,
              padding: const EdgeInsets.symmetric(vertical: 20),
              alignment: Alignment.center,
              child: const Icon(
                Icons.all_inclusive_rounded,
                color: Color(0xFFF4C95D),
                size: 76,
                semanticLabel: 'Task Force',
              ),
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
                  ValueListenableBuilder<String?>(
                    valueListenable: LocalAuthSession.instance.username,
                    builder: (context, username, _) => Column(
                      children: [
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
                  ].where((item) => item != 'Login / Register' || username == null).map(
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
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _TaskForceAboutCard(),
          ],
        ),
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
          const Text(
            'Task Force · Assistive planning prototype',
            style: TextStyle(
              color: _text,
              fontWeight: FontWeight.bold,
              height: 1.5,
            ),
          ),
          const Text(
            'A small-step task planner with calendar, reminders, mood check-ins, and voice notes.',
            style: TextStyle(color: _text, height: 1.5),
          ),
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
  final TextEditingController _taskController = TextEditingController();
  final TextEditingController _taskNotesController = TextEditingController();
  final List<_TaskEntry> _tasks = [];
  DateTime? _taskDueAt;
  final TaskForceDataStore _store = TaskForceDataStore.instance;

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

  Future<void> _saveTasks() {
    final Map<String, dynamic> editedById = {
      for (final task in _tasks) task.id: task.toJson(),
    };
    return _store.saveTasks([
      for (final saved in _store.tasks)
        if (editedById.containsKey(saved['id']))
          {...saved, ...editedById.remove(saved['id'])!}
        else
          saved,
      ...editedById.values,
    ]);
  }

  Future<void> _chooseTaskDueDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _taskDueAt ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _taskDueAt = DateUtils.dateOnly(picked));
  }

  Future<void> _addTask() async {
    final String taskName = _taskController.text.trim();

    if (taskName.isEmpty) {
      return;
    }

    setState(() {
      _tasks.add(_TaskEntry(taskName, dueAt: _taskDueAt, notes: _taskNotesController.text.trim()));
      _taskDueAt = null;
      _taskController.clear();
      _taskNotesController.clear();
    });

    await _saveTasks();
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    _taskController.dispose();
    _taskNotesController.dispose();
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
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('Task manager'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _taskController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Enter a task',
                      hintStyle: const TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: const Color(0xFF163A70),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onSubmitted: (_) => _addTask(),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: _taskDueAt == null
                      ? 'Set due date'
                      : 'Due ${_taskDueAt!.day}/${_taskDueAt!.month}/${_taskDueAt!.year}',
                  onPressed: _chooseTaskDueDate,
                  icon: Icon(
                    _taskDueAt == null
                        ? Icons.calendar_month
                        : Icons.event_available,
                    color: const Color(0xFFF4C95D),
                  ),
                ),
                FilledButton(onPressed: _addTask, child: const Text('Add')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _taskNotesController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Task notes (optional)',
                hintStyle: const TextStyle(color: Colors.white60),
                filled: true,
                fillColor: const Color(0xFF163A70),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          Expanded(
            child: visibleTasks.isEmpty
                ? const Center(
                    child: Text(
                      'Your tasks will appear here.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  )
                : ListView.builder(
                    itemCount: visibleTasks.length,
                    itemBuilder: (context, index) {
                      final _TaskEntry task = visibleTasks[index];

                      return CheckboxListTile(
                        value: task.isComplete,
                        activeColor: const Color(0xFFF4C95D),
                        checkColor: const Color(0xFF163A70),
                        secondary: IconButton(
                          tooltip: 'Delete task',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.white70,
                          ),
                          onPressed: () async {
                            setState(() {
                              _tasks.remove(task);
                            });

                            await _saveTasks();
                          },
                        ),
                        subtitle: task.dueAt == null
                            ? null
                            : Text(
                                'Due ${task.dueAt!.day}/${task.dueAt!.month}/${task.dueAt!.year}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                        title: Text(
                          task.name,
                          style: TextStyle(
                            color: Colors.white,
                            decoration: task.isComplete
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                        ),
                        onChanged: (bool? checked) async {
                          setState(() {
                            task.isComplete = checked ?? false;
                          });

                          await _saveTasks();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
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
