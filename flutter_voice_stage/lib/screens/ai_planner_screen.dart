import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/taskforce_api.dart';
import '../services/taskforce_data_store.dart';

class AiPlannerScreen extends StatefulWidget {
  const AiPlannerScreen({super.key});
  @override
  State<AiPlannerScreen> createState() => _AiPlannerScreenState();
}

class _AiPlannerScreenState extends State<AiPlannerScreen> {
  final _task = TextEditingController();
  List<String> _steps = [];
  bool _busy = false;
  String? _context;
  String? _error;

  Future<void> _suggest() async {
    if (_task.text.trim().length < 3) { setState(() => _error = 'Enter a task to plan.'); return; }
    setState(() { _busy = true; _error = null; _steps = []; });
    try {
      final prefs = SharedPreferencesAsync();
      final localMood = await prefs.getString('mood_context');
      final today = TaskForceDataStore.instance.tasks.where((item) {
        if (item['isComplete'] == true || item['dueAt'] is! String) return false;
        final due = DateTime.tryParse(item['dueAt'] as String);
        final now = DateTime.now();
        return due != null && due.year == now.year && due.month == now.month && due.day == now.day;
      }).map((item) => '${item['name']}').toList();
      try {
        final response = await TaskForceApi.instance.plan(_task.text.trim());
        final modelTasks = (response['todayTasks'] as List? ?? []).map((e) => '$e').toList();
        final mood = response['mood'];
        _context = 'Today: ${modelTasks.isEmpty ? (today.isEmpty ? 'no scheduled tasks' : today.join(', ')) : modelTasks.join(', ')} · Mood: ${mood ?? localMood ?? 'not logged'}';
        _steps = (response['steps'] as List).map((e) => '$e').toList();
      } catch (_) {
        final lowMood = (localMood ?? '').toLowerCase();
        _steps = lowMood.contains('low') || lowMood.contains('stressed') || lowMood.contains('overwhelmed') || lowMood.contains('tired')
          ? ['Choose one small step and take it at your own pace', 'Gather what you need for ${_task.text.trim()}', 'Pause and decide whether to continue']
          : ['Gather what you need for ${_task.text.trim()}', 'Start the first small part', 'Pause and decide whether you want to continue'];
        _context = 'Today: ${today.isEmpty ? 'no scheduled tasks' : today.join(', ')} · Mood: ${localMood ?? 'not logged'} · Offline suggestions';
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _add() async {
    final current = TaskForceDataStore.instance.tasks;
    await TaskForceDataStore.instance.saveTasks([...current, ..._steps.map((name) => {'id': DateTime.now().microsecondsSinceEpoch.toString() + name.hashCode.toString(), 'name': name, 'isComplete': false, 'notes': 'AI planner suggestion'})]);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Suggestions added to your task list.')));
  }

  @override
  void dispose() { _task.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI Task Planner')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Make a plan that fits today', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      TextField(controller: _task, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'What would you like help planning?')),
      const SizedBox(height: 12),
      FilledButton(onPressed: _busy ? null : _suggest, child: Text(_busy ? 'Checking today…' : 'Suggest steps')),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      if (_context != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_context!, style: Theme.of(context).textTheme.bodyMedium)),
      for (var i = 0; i < _steps.length; i++) ListTile(leading: CircleAvatar(child: Text('${i + 1}')), title: Text(_steps[i])),
      if (_steps.isNotEmpty) FilledButton.tonal(onPressed: _add, child: const Text('Add suggestions to tasks')),
    ]),
  );
}
