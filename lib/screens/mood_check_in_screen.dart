import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/mood_context_store.dart';
import '../models/mood_assessment.dart';
import '../screens/camera_capture_screen.dart';
import '../services/mood_recognizer.dart';

class MoodCheckInScreen extends StatefulWidget {
  const MoodCheckInScreen({super.key});
  @override
  State<MoodCheckInScreen> createState() => _MoodCheckInScreenState();
}

class _MoodCheckInScreenState extends State<MoodCheckInScreen> {
  final _controller = TextEditingController();
  final _recognizer = MoodRecognizer();
  final _moodContextStore = MoodContextStore();
  bool _saveMoodForPlanning = false;
  MoodAssessment? _assessment;

  @override
  void initState() {
    super.initState();
    _loadSavedMood();
  }

  Future<void> _loadSavedMood() async {
    try {
      final mood = await _moodContextStore.read();
      if (!mounted || mood == null) return;
      setState(() {
        _saveMoodForPlanning = true;
        _assessment = MoodAssessment(mood: mood, confidence: 1);
      });
    } catch (_) {
      // The check-in remains usable if local preference storage is unavailable.
    }
  }

  void _checkIn() {
    if (_controller.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Write a little about how you feel, or choose a mood below.',
          ),
        ),
      );
      return;
    }
    _setAssessment(_recognizer.assess(_controller.text));
  }

  void _choose(Mood mood) =>
      _setAssessment(MoodAssessment(mood: mood, confidence: 1));

  void _setAssessment(MoodAssessment assessment) {
    setState(() => _assessment = assessment);
    if (_saveMoodForPlanning) _persistMood(assessment.mood);
  }

  Future<void> _persistMood(Mood mood) async {
    try {
      await _moodContextStore.save(mood);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the mood on this device.'),
        ),
      );
    }
  }

  Future<void> _setSaveMoodForPlanning(bool value) async {
    setState(() => _saveMoodForPlanning = value);
    final assessment = _assessment;
    if (value && assessment != null) {
      await _persistMood(assessment.mood);
    } else if (!value) {
      try {
        await _moodContextStore.clear();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not clear the saved mood.')),
          );
        }
      }
    }
  }

  Future<void> _startCameraCheckIn() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Use camera for this check-in?'),
        content: const Text(
          'Task Force will take one photo and check for a smile cue on this device. A facial expression cannot tell your mood. The photo is not sent online and is deleted after the check. You can cancel at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    final cue = await Navigator.of(context).push<CameraMoodCue>(
      MaterialPageRoute(builder: (_) => const CameraCaptureScreen()),
    );
    if (!mounted || cue == null) return;
    if (cue == CameraMoodCue.noFace) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No face was detected. You can try again or choose a mood yourself.',
          ),
        ),
      );
      return;
    }
    if (cue == CameraMoodCue.noClearSmile) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('No clear smile cue found'),
          content: const Text(
            'That does not mean you feel bad. Facial expressions cannot determine mood. Choose a mood below if you would like suggestions.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Choose my mood'),
            ),
          ],
        ),
      );
      return;
    }
    final positiveFits = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('A smile cue was detected'),
        content: const Text(
          'Does feeling positive fit how you feel right now? The camera cannot determine your mood.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Choose another mood'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes, I feel positive'),
          ),
        ],
      ),
    );
    if (positiveFits == true) _choose(Mood.positive);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0B1330),
    appBar: AppBar(
      backgroundColor: const Color(0xFF163A70),
      foregroundColor: Colors.white,
      title: const Text('Mood check-in'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'How are you feeling right now?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Share a sentence and Task Force will look for simple mood cues. This is a suggestion, not a diagnosis. Your words stay on this device.',
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          maxLines: 4,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText:
                'For example: I feel overwhelmed by everything I need to do.',
            hintStyle: TextStyle(color: Colors.white60),
            filled: true,
            fillColor: Color(0xFF163A70),
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _checkIn,
          icon: const Icon(Icons.favorite_outline),
          label: const Text('Check in'),
        ),
        const SizedBox(height: 12),
        if (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)
          OutlinedButton.icon(
            onPressed: _startCameraCheckIn,
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text('Optional camera check-in'),
          ),
        const SizedBox(height: 20),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _saveMoodForPlanning,
          onChanged: _setSaveMoodForPlanning,
          title: const Text(
            'Save my chosen mood for AI planning',
            style: TextStyle(color: Colors.white),
          ),
          subtitle: const Text(
            'Stores only the mood category on this device. Off by default.',
            style: TextStyle(color: Colors.white70),
          ),
        ),
        const Text(
          'Or choose what fits best',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _moodButton('Low', Mood.low),
            _moodButton('Stressed', Mood.stressed),
            _moodButton('Frustrated', Mood.frustrated),
            _moodButton('Tired', Mood.tired),
            _moodButton('Positive', Mood.positive),
          ],
        ),
        if (_assessment != null) ...[
          const SizedBox(height: 24),
          _resultCard(_assessment!),
        ],
      ],
    ),
  );

  Widget _moodButton(String label, Mood mood) =>
      OutlinedButton(onPressed: () => _choose(mood), child: Text(label));

  Widget _resultCard(MoodAssessment result) => Card(
    color: const Color(0xFF163A70),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Possible mood: ${result.label}',
            style: const TextStyle(
              color: Color(0xFFF4C95D),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(result.response, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 16),
          const Text(
            'A few options you could try',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          for (final suggestion in result.suggestions)
            ListTile(
              leading: const Icon(Icons.spa_outlined, color: Color(0xFFF4C95D)),
              contentPadding: EdgeInsets.zero,
              title: Text(
                suggestion,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          if (result.isNegative)
            const Text(
              'Pick only what feels useful. You can also skip this and just take a break.',
              style: TextStyle(color: Colors.white70),
            ),
        ],
      ),
    ),
  );
}
