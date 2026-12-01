import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/taskforce_api.dart';

class MoodCheckInScreen extends StatefulWidget {
  const MoodCheckInScreen({super.key});
  @override
  State<MoodCheckInScreen> createState() => _MoodCheckInScreenState();
}

class _MoodCheckInScreenState extends State<MoodCheckInScreen> {
  static const moods = ['Good', 'Okay', 'Tired', 'Stressed', 'Overwhelmed', 'Low'];
  final _note = TextEditingController();
  String? _selected;
  String? _message;

  Future<void> _save() async {
    final mood = _selected;
    if (mood == null) { setState(() => _message = 'Choose the mood that fits best.'); return; }
    final store = SharedPreferencesAsync();
    await store.setString('mood_context', mood + (_note.text.trim().isEmpty ? '' : ': ${_note.text.trim()}'));
    await store.setString('mood_context_saved_at', DateTime.now().toIso8601String());
    try { await TaskForceApi.instance.saveMood(mood, _note.text.trim()); } catch (_) { /* keep the local check-in */ }
    if (mounted) setState(() => _message = 'Mood check-in saved. Your planner can use it to tailor suggestions.');
  }

  @override
  void dispose() { _note.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mood check-in')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('How are you feeling right now?', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final mood in moods) ChoiceChip(label: Text(mood), selected: _selected == mood, onSelected: (_) => setState(() => _selected = mood))]),
      const SizedBox(height: 18),
      TextField(controller: _note, maxLines: 3, decoration: const InputDecoration(labelText: 'Anything you want the planner to know? (optional)', alignLabelWithHint: true)),
      const SizedBox(height: 14),
      FilledButton(onPressed: _save, child: const Text('Save check-in')),
      if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!)),
    ]),
  );
}
