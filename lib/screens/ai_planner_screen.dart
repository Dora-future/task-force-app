import 'package:flutter/material.dart';

import '../models/mood_assessment.dart';
import '../models/task_breakdown_proposal.dart';
import '../screens/mood_check_in_screen.dart';
import '../services/mood_context_store.dart';
import '../services/task_planner.dart';
import '../services/taskforce_data_store.dart';

class AiPlannerScreen extends StatefulWidget {
  const AiPlannerScreen({super.key});

  @override
  State<AiPlannerScreen> createState() => _AiPlannerScreenState();
}

class _AiPlannerScreenState extends State<AiPlannerScreen> {
  final TextEditingController _taskController = TextEditingController();
  final MoodContextStore _moodContextStore = MoodContextStore();
  final TaskForceDataStore _store = TaskForceDataStore.instance;

  TaskBreakdownProposal? _proposal;
  Mood? _savedMood;
  bool _useMoodContext = false;
  DateTime _startDate = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _loadMoodContext();
  }

  Future<void> _loadMoodContext() async {
    try {
      final mood = await _moodContextStore.read();
      if (!mounted) return;
      setState(() {
        _savedMood = mood;
        if (mood == null) _useMoodContext = false;
      });
    } catch (_) {
      if (mounted) setState(() => _savedMood = null);
    }
  }

  Future<void> _openMoodCheckIn() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const MoodCheckInScreen()),
    );
    await _loadMoodContext();
  }

  void _createProposal() {
    final task = _taskController.text.trim();
    if (task.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a task first.')),
      );
      return;
    }

    final moodContext = _useMoodContext && _savedMood != null
        ? MoodAssessment(mood: _savedMood!, confidence: 1)
        : null;
    final proposal = TaskPlanner().createProposal(
      task,
      mood: moodContext,
      startDate: _startDate,
      events: _store.events,
    );
    setState(() => _proposal = proposal);
  }

  Future<void> _chooseStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _startDate = DateUtils.dateOnly(picked);
        _proposal = null;
      });
    }
  }

  Future<void> _approveAndAddTasks() async {
    final proposal = _proposal;
    if (proposal == null) return;

    final bool? approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add these tasks?'),
        content: Text(
          'This will add ${proposal.steps.length} reviewed steps '
          'to your Task Manager${proposal.moodLabel == null ? '' : ' using your selected mood'}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (approved != true) return;

    try {
      final tasks = _store.tasks;
      final newTasks = proposal.steps
          .map((step) => step.trim())
          .where((step) => step.isNotEmpty)
          .map(
            (step) => <String, dynamic>{
              'id': DateTime.now().microsecondsSinceEpoch.toString(),
              'name': step,
              'isComplete': false,
              'dueAt': _startDate.toIso8601String(),
            },
          );

      tasks.addAll(newTasks);
      await _store.saveTasks(tasks);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Approved steps added to Task Manager.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save tasks: $error')));
    }
  }

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('AI Task Planner'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'What would you like help planning?',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _taskController,
            onChanged: (_) {
              if (_proposal != null) setState(() => _proposal = null);
            },
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: 'For example: Prepare for a meeting',
              hintStyle: TextStyle(color: Colors.white60),
              filled: true,
              fillColor: Color(0xFF163A70),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _chooseStartDate,
            icon: const Icon(Icons.calendar_month),
            label: Text(
              'Plan start date: ${_startDate.day}/${_startDate.month}/${_startDate.year}',
            ),
          ),
          const SizedBox(height: 12),
          _moodContextCard(),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _createProposal,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Suggest steps'),
          ),
          if (_proposal != null) ...[
            const SizedBox(height: 24),
            const Text(
              'Suggested steps — review before using',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_proposal!.moodNote != null) ...[
              const SizedBox(height: 8),
              Card(
                color: const Color(0xFF163A70),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${_proposal!.moodNote} Mood is optional context; change it or turn it off any time.',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            ],
            if (_proposal!.scheduleNote != null)
              Card(
                color: const Color(0xFF163A70),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _proposal!.scheduleNote!,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            for (var index = 0; index < _proposal!.steps.length; index++)
              Card(
                color: const Color(0xFF163A70),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: TextFormField(
                    key: ValueKey('proposal_${_proposal.hashCode}_$index'),
                    initialValue: _proposal!.steps[index],
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Step ${index + 1}',
                      labelStyle: const TextStyle(color: Colors.white70),
                      border: InputBorder.none,
                    ),
                    onChanged: (updatedStep) {
                      _proposal!.steps[index] = updatedStep;
                    },
                  ),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _approveAndAddTasks,
              icon: const Icon(Icons.check),
              label: const Text('Approve and add tasks'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _moodContextCard() {
    final mood = _savedMood;
    if (mood == null) {
      return Card(
        color: const Color(0xFF163A70),
        child: ListTile(
          leading: const Icon(Icons.favorite_outline, color: Color(0xFFF4C95D)),
          title: const Text(
            'Mood-aware planning is optional',
            style: TextStyle(color: Colors.white),
          ),
          subtitle: const Text(
            'Complete a check-in and choose to save the mood on this device to tailor plan pacing.',
            style: TextStyle(color: Colors.white70),
          ),
          trailing: const Icon(Icons.chevron_right, color: Colors.white70),
          onTap: _openMoodCheckIn,
        ),
      );
    }
    return Card(
      color: const Color(0xFF163A70),
      child: SwitchListTile.adaptive(
        value: _useMoodContext,
        onChanged: (value) => setState(() {
          _useMoodContext = value;
          _proposal = null;
        }),
        title: Text(
          'Use saved mood: ${_moodLabel(mood)}',
          style: const TextStyle(color: Colors.white),
        ),
        subtitle: const Text(
          'Off by default. It only adjusts the suggested steps; review them before adding.',
          style: TextStyle(color: Colors.white70),
        ),
      ),
    );
  }

  String _moodLabel(Mood mood) =>
      MoodAssessment(mood: mood, confidence: 1).label.toLowerCase();
}
