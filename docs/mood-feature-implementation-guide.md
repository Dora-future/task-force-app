# Mood Check-in, Camera Cue, and Mood-Aware Planner

This guide records the implementation in the Task Force Flutter app, including the end-user flow, implementation steps, exact user-facing copy, platform configuration, and the complete Dart source files as they stood when this guide was written.

## 1. Feature overview

The app offers text and manual mood check-ins, plus an optional camera check-in on Android and iOS. The camera check only looks for a smile cue; it cannot determine the user's mood. The user confirms a possible positive interpretation or chooses a mood themselves.

If the user explicitly opts in, the app saves only their selected mood category on the device for up to 24 hours. In AI Task Planner, a separate switch lets the user apply that mood to the task breakdown. The user can edit every proposed step. The app adds tasks only after the user presses **Approve and add tasks** and confirms.

The current planner is a local, rule-based prototype. It does not send data to a generative AI model or backend.

## 2. Implementation steps

1. **Defined mood categories and responses.** `lib/models/mood_assessment.dart` defines `Mood` and `MoodAssessment`, including a user-facing label, supportive response, and optional ideas for each category.
2. **Added text cue recognition.** `lib/services/mood_recognizer.dart` counts simple keyword matches for low, stressed, frustrated, positive, and tired moods. No match or a tie returns `Mood.unsure`.
3. **Created the mood check-in screen.** `lib/screens/mood_check_in_screen.dart` accepts typed text and manual mood choices, then displays the suggested category and supportive response.
4. **Added the optional camera path.** Before camera access, the app asks the user to continue. `lib/screens/camera_capture_screen.dart` opens the front camera when available, disables audio, captures one still on button press, and uses ML Kit face detection to inspect a smile cue. The temporary image file is deleted after processing. No-clear-smile is not treated as a negative mood.
5. **Added local mood context storage.** `lib/services/mood_context_store.dart` saves only a mood enum name and timestamp using `SharedPreferencesAsync`. The choice is opt-in, expires after 24 hours, and can be removed by turning the switch off. `Mood.unsure` is not kept.
6. **Connected mood context to task planning.** `lib/services/task_planner.dart` accepts an optional `MoodAssessment`. It changes the task step wording and pacing based on the selected category. With mood disabled or unknown, the original generic breakdown is used.
7. **Expanded the proposal model.** `lib/models/task_breakdown_proposal.dart` carries an optional mood note and mood label so the UI can explain the adjustment.
8. **Added planner controls and review.** `lib/screens/ai_planner_screen.dart` loads unexpired mood context, leaves its use switched off by default, offers a route to Mood Check-in, and shows the mood adjustment in the proposal. Users can edit the steps.
9. **Kept task creation confirmation-based.** The existing planner asks for approval before adding reviewed steps to the same local `task_list` used by Task Manager. Cancelling the dialog saves nothing.
10. **Connected the check-in to the app menu.** `lib/main.dart` imports `MoodCheckInScreen`, adds **Mood check-in**, and routes that menu item to the new screen.

## 3. Data flow

```mermaid
flowchart TD
    A[User types or chooses a mood] --> B[MoodRecognizer or manual choice]
    C[Optional camera: one still photo] --> D[On-device face and smile-cue check]
    D --> E{Smile cue detected?}
    E -->|Yes| F[Ask user whether positive mood fits]
    E -->|No clear cue or no face| G[Ask user to choose mood manually]
    F --> H[User-confirmed MoodAssessment]
    G --> H
    B --> H
    H --> I{Save mood for AI planning?}
    I -->|No| J[Assessment stays in current screen]
    I -->|Yes| K[Store mood category and timestamp locally]
    K --> L[Expires after 24 hours]
    L --> M{Use saved mood in AI Planner?}
    J --> M
    M -->|No| N[Generic task proposal]
    M -->|Yes| O[Mood-adjusted rule-based proposal]
    N --> P[User edits or reviews steps]
    O --> P
    P --> Q{Approve and confirm?}
    Q -->|No| R[No tasks saved]
    Q -->|Yes| S[Reviewed steps appended to Task Manager]
```

## 4. Exact interface text

- Mood page intro: “Share a sentence and Task Force will look for simple mood cues. This is a suggestion, not a diagnosis. Your words stay on this device.”
- Camera action: “Optional camera check-in”
- Camera consent: “Task Force will take one photo and check for a smile cue on this device. A facial expression cannot tell your mood. The photo is not sent online and is deleted after the check. You can cancel at any time.”
- Camera confirmation: “A smile cue was detected. Does feeling positive fit how you feel right now? The camera cannot determine your mood.”
- No-smile message: “That does not mean you feel bad. Facial expressions cannot determine mood. Choose a mood below if you would like suggestions.”
- Mood storage switch: “Save my chosen mood for AI planning” / “Stores only the mood category on this device. Off by default.”
- Planner switch: “Use saved mood: [mood]” / “Off by default. It only adjusts the suggested steps; review them before adding.”
- Proposal explanation examples: “A gentler, smaller plan based on the mood you chose.”, “A lower-pressure plan based on the mood you chose.”, “A reset-first plan based on the mood you chose.”, “A lower-energy plan based on the mood you chose.”, and “A paced plan based on the mood you chose.”
- Approval dialog: “This will add [number] reviewed steps to your Task Manager using your selected mood.” The mood phrase is omitted when mood context is not used.

## 5. Code changes

### Mood persistence and expiry

`MoodContextStore` writes only the enum name and an ISO timestamp. It clears values older than 24 hours, clock-invalid values, and uncertain readings. The user's sentence and camera photo are not passed to this store.

### Mood-aware proposal logic

`TaskPlanner.createProposal` receives `mood` as an optional argument. The switch returns a set of steps and an explanation per mood. The normal four-step plan remains the fallback for `null` and `Mood.unsure`.

### Approval-gated task automation

The planner displays each step in an editable `TextFormField`. `_approveAndAddTasks` then shows an `AlertDialog`. If the user confirms, the edited step strings are appended to `task_list` in local preferences as incomplete tasks. If the user cancels, the method returns without writing.

## 6. Dependencies and platform setup

- `camera: ^0.12.0+2` provides the camera preview and still capture.
- `google_mlkit_face_detection: ^0.14.0` provides on-device face detection and smile classification for Android/iOS. This version was selected to fit the project's Dart `^3.11.5` constraint; the later package release requires Dart 3.12.
- `android/app/src/main/AndroidManifest.xml` declares `android.permission.CAMERA`.
- `ios/Runner/Info.plist` sets `NSCameraUsageDescription` to explain the optional check-in.
- `ios/Runner.xcodeproj/project.pbxproj` and `ios/Podfile` use iOS 15.5 for the ML Kit integration.
- The camera button is only shown on Android and iOS. The ML Kit face detector does not support web.

## 7. Files changed

- `lib/main.dart` — check-in import, menu item, and route.
- `lib/models/mood_assessment.dart` — mood enum and assessment messages.
- `lib/services/mood_recognizer.dart` — keyword-based text cue matcher.
- `lib/screens/mood_check_in_screen.dart` — text/manual check-in, camera entry and confirmation, local-save opt-in, supportive suggestions.
- `lib/screens/camera_capture_screen.dart` — camera preview, still capture, ML Kit cue, temporary image cleanup.
- `lib/services/mood_context_store.dart` — opt-in on-device category storage and 24-hour expiry.
- `lib/services/task_planner.dart` — mood-aware task breakdown rules.
- `lib/models/task_breakdown_proposal.dart` — mood explanation fields.
- `lib/screens/ai_planner_screen.dart` — optional mood switch, proposal explanation, edit and approval flow.
- `pubspec.yaml` and `pubspec.lock` — camera and face-detection dependencies.
- `android/app/src/main/AndroidManifest.xml` — camera permission.
- `ios/Runner/Info.plist` — iOS camera purpose string.
- `ios/Runner.xcodeproj/project.pbxproj` and `ios/Podfile` — iOS deployment target and Flutter CocoaPods setup.

## 8. Validation record and next manual checks

`flutter pub get` completed and resolved the packages. The changed Dart files were formatted with `dart format`. The app, analyzer, and tests were not run during implementation.

Before presenting the feature as validated, run these commands from the Flutter project directory:

```powershell
flutter pub get
dart format --set-exit-if-changed lib
flutter analyze
flutter test
```

Then run the app on Android and iOS devices and check: consent cancel; camera permission granted and denied; no face in frame; clear smile cue followed by both confirmation choices; no clear smile; text/manual mood selection; local-save switch off and on; expiry/clear behavior; AI planner mood switch off and on; editing a proposed step; cancelling approval; confirming approval; and checking that only confirmed steps appear in Task Manager. Test web separately to confirm that the camera action is hidden.

## 9. Full Dart source snapshot

The sections below reproduce the complete Dart source for the feature and its AI planner integration. This is a documentation snapshot; the app source files remain authoritative if future edits make a copy here stale.

### lib\models\mood_assessment.dart

```dart
enum Mood { low, stressed, frustrated, positive, tired, unsure }

class MoodAssessment {
  const MoodAssessment({required this.mood, required this.confidence});
  final Mood mood;
  final double confidence;

  bool get isNegative =>
      mood == Mood.low || mood == Mood.stressed || mood == Mood.frustrated;

  String get label => switch (mood) {
    Mood.low => 'Low',
    Mood.stressed => 'Stressed or overwhelmed',
    Mood.frustrated => 'Frustrated',
    Mood.positive => 'Positive',
    Mood.tired => 'Tired',
    Mood.unsure => 'Not sure yet',
  };

  String get response => switch (mood) {
    Mood.low =>
      'That sounds hard. You do not have to solve everything right now.',
    Mood.stressed =>
      'It sounds like a lot is landing at once. Let’s make this moment smaller.',
    Mood.frustrated =>
      'That sounds frustrating. A short pause can help before choosing a next step.',
    Mood.positive => 'Glad there is some good in this moment. What is helping?',
    Mood.tired =>
      'You may need a gentler pace. A small rest or one easy step could be enough.',
    Mood.unsure =>
      'I could not confidently read the tone. You know your mood best.',
  };

  List<String> get suggestions => switch (mood) {
    Mood.low => [
      'Take three slow breaths',
      'Message someone you trust',
      'Choose one small comforting activity',
    ],
    Mood.stressed => [
      'Try a 60-second breathing pause',
      'Write down the next single step',
      'Take a short sensory break',
    ],
    Mood.frustrated => [
      'Step away for two minutes',
      'Name what is in your control',
      'Try the task in a smaller way',
    ],
    Mood.positive => [
      'Note what is working for you',
      'Build on this with one small goal',
    ],
    Mood.tired => [
      'Drink some water',
      'Take a brief rest',
      'Pick the easiest next step',
    ],
    Mood.unsure => [
      'Choose the mood that fits best',
      'Pause and check in with yourself',
    ],
  };
}

```

### lib\services\mood_recognizer.dart

```dart
import '../models/mood_assessment.dart';

/// A transparent, keyword-based check-in. It never diagnoses a condition.
class MoodRecognizer {
  static const Map<Mood, List<String>> _cues = {
    Mood.low: ['sad', 'down', 'low', 'hopeless', 'lonely', 'empty', 'upset'],
    Mood.stressed: [
      'stressed',
      'overwhelmed',
      'anxious',
      'worried',
      'panic',
      'too much',
      'pressure',
    ],
    Mood.frustrated: [
      'angry',
      'frustrated',
      'annoyed',
      'irritated',
      'stuck',
      'fail',
      'failed',
    ],
    Mood.positive: [
      'happy',
      'good',
      'great',
      'excited',
      'calm',
      'proud',
      'better',
    ],
    Mood.tired: ['tired', 'exhausted', 'drained', 'sleepy', 'fatigue'],
  };

  MoodAssessment assess(String input) {
    final text = input.toLowerCase();
    final scores = <Mood, int>{};
    for (final entry in _cues.entries) {
      scores[entry.key] = entry.value.where(text.contains).length;
    }
    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.first.value == 0 ||
        (ranked.length > 1 && ranked[0].value == ranked[1].value)) {
      return const MoodAssessment(mood: Mood.unsure, confidence: 0);
    }
    final total = scores.values.fold<int>(0, (sum, score) => sum + score);
    return MoodAssessment(
      mood: ranked.first.key,
      confidence: ranked.first.value / total,
    );
  }
}

```

### lib\services\mood_context_store.dart

```dart
import 'package:shared_preferences/shared_preferences.dart';

import '../models/mood_assessment.dart';

/// Stores only the user's selected mood category, never check-in text or photos.
class MoodContextStore {
  static const _moodKey = 'mood_for_ai_planning';
  static const _savedAtKey = 'mood_for_ai_planning_saved_at';
  static const _validFor = Duration(hours: 24);

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<Mood?> read() async {
    final savedValue = await _preferences.getString(_moodKey);
    final savedAtValue = await _preferences.getString(_savedAtKey);
    final savedAt = savedAtValue == null
        ? null
        : DateTime.tryParse(savedAtValue);
    if (savedValue == null || savedAt == null) return null;
    final age = DateTime.now().difference(savedAt);
    if (age.isNegative || age > _validFor) {
      await clear();
      return null;
    }
    for (final mood in Mood.values) {
      if (mood.name == savedValue) {
        if (mood == Mood.unsure) {
          await clear();
          return null;
        }
        return mood;
      }
    }
    return null;
  }

  Future<void> save(Mood mood) async {
    if (mood == Mood.unsure) return clear();
    await _preferences.setString(_moodKey, mood.name);
    await _preferences.setString(_savedAtKey, DateTime.now().toIso8601String());
  }

  Future<void> clear() async {
    await _preferences.remove(_moodKey);
    await _preferences.remove(_savedAtKey);
  }
}

```

### lib\models\task_breakdown_proposal.dart

```dart
class TaskBreakdownProposal {
  const TaskBreakdownProposal({
    required this.originalTask,
    required this.steps,
    this.moodNote,
    this.moodLabel,
  });

  final String originalTask;
  final List<String> steps;
  final String? moodNote;
  final String? moodLabel;
}

```

### lib\services\task_planner.dart

```dart
import '../models/mood_assessment.dart';
import '../models/task_breakdown_proposal.dart';

/// Transparent rule-based planner. Mood changes the size and pacing of steps.
class TaskPlanner {
  TaskBreakdownProposal createProposal(String task, {MoodAssessment? mood}) {
    final cleanedTask = task.trim();
    final moodPlan = _stepsForMood(cleanedTask, mood?.mood);

    return TaskBreakdownProposal(
      originalTask: cleanedTask,
      steps: moodPlan.steps,
      moodNote: moodPlan.note,
      moodLabel: mood?.label,
    );
  }

  ({List<String> steps, String? note}) _stepsForMood(String task, Mood? mood) {
    switch (mood) {
      case Mood.low:
        return (
          steps: [
            'Choose the smallest useful part of "$task".',
            'Gather only what you need for that part.',
            'Work on it for five minutes, or stop sooner if needed.',
            'Take a short pause and decide whether to continue.',
          ],
          note: 'A gentler, smaller plan based on the mood you chose.',
        );
      case Mood.stressed:
        return (
          steps: [
            'Take a 60-second pause before starting "$task".',
            'Write one sentence about what finished would look like.',
            'Choose the first action that takes less than five minutes.',
            'Do that action, then pause and choose the next step.',
          ],
          note: 'A lower-pressure plan based on the mood you chose.',
        );
      case Mood.frustrated:
        return (
          steps: [
            'Step away from "$task" for two minutes.',
            'Pick one specific part that is within your control.',
            'Try that part once using a simple approach.',
            'Pause and decide whether to continue or change approach.',
          ],
          note: 'A reset-first plan based on the mood you chose.',
        );
      case Mood.tired:
        return (
          steps: [
            'Decide whether you need a short rest before "$task".',
            'Prepare only the materials needed for the easiest part.',
            'Try that part for five minutes at a comfortable pace.',
            'Pause and reassess before choosing what comes next.',
          ],
          note: 'A lower-energy plan based on the mood you chose.',
        );
      case Mood.positive:
        return (
          steps: [
            'Gather what you need for "$task".',
            'Use your current momentum to do the first small part.',
            'Continue with the next part at a comfortable pace.',
            'Check what is finished and choose a next step.',
          ],
          note: 'A paced plan based on the mood you chose.',
        );
      case Mood.unsure:
      case null:
        return (
          steps: [
            'Gather what you need for "$task".',
            'Do the first small part.',
            'Continue with the next part.',
            'Check that it is finished.',
          ],
          note: null,
        );
    }
  }
}

```

### lib\screens\mood_check_in_screen.dart

```dart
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

```

### lib\screens\camera_capture_screen.dart

```dart
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

enum CameraMoodCue { smileDetected, noClearSmile, noFace }

/// Opens only after the user chooses the camera check-in and captures one still.
class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({super.key});

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen> {
  CameraController? _controller;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera is available.');
      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _captureAndCheck() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() => _busy = true);
    String? imagePath;
    FaceDetector? detector;
    try {
      final image = await controller.takePicture();
      imagePath = image.path;
      detector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      final faces = await detector.processImage(
        InputImage.fromFilePath(image.path),
      );
      if (!mounted) return;
      if (faces.isEmpty) {
        Navigator.of(context).pop(CameraMoodCue.noFace);
        return;
      }
      final smile = faces.first.smilingProbability;
      Navigator.of(context).pop(
        smile != null && smile >= 0.65
            ? CameraMoodCue.smileDetected
            : CameraMoodCue.noClearSmile,
      );
    } catch (error) {
      if (mounted)
        setState(() => _error = 'Could not analyze the photo: $error');
    } finally {
      await detector?.close();
      if (imagePath != null) {
        try {
          await File(imagePath).delete();
        } on FileSystemException {
          // Temporary capture cleanup is best effort if the platform already removed it.
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('Camera check-in'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Position your face in the frame, then take one photo. The app checks only for a smile cue; it cannot tell your mood.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: _error != null
                    ? Text(_error!, style: const TextStyle(color: Colors.white))
                    : controller == null || !controller.value.isInitialized
                    ? const CircularProgressIndicator()
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CameraPreview(controller),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: controller == null || _busy || _error != null
                  ? null
                  : _captureAndCheck,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_outlined),
              label: Text(_busy ? 'Checking…' : 'Take photo and check'),
            ),
          ],
        ),
      ),
    );
  }
}

```

### lib\screens\ai_planner_screen.dart

```dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/mood_assessment.dart';
import '../models/task_breakdown_proposal.dart';
import '../screens/mood_check_in_screen.dart';
import '../services/mood_context_store.dart';
import '../services/task_planner.dart';

class AiPlannerScreen extends StatefulWidget {
  const AiPlannerScreen({super.key});

  @override
  State<AiPlannerScreen> createState() => _AiPlannerScreenState();
}

class _AiPlannerScreenState extends State<AiPlannerScreen> {
  final TextEditingController _taskController = TextEditingController();
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  final MoodContextStore _moodContextStore = MoodContextStore();

  TaskBreakdownProposal? _proposal;
  Mood? _savedMood;
  bool _useMoodContext = false;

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
    final proposal = TaskPlanner().createProposal(task, mood: moodContext);
    setState(() => _proposal = proposal);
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
      final String? savedTasks = await _preferences.getString('task_list');
      final List<dynamic> tasks = savedTasks == null
          ? <dynamic>[]
          : jsonDecode(savedTasks) as List<dynamic>;

      final newTasks = proposal.steps
          .map((step) => step.trim())
          .where((step) => step.isNotEmpty)
          .map((step) => <String, dynamic>{'name': step, 'isComplete': false});

      tasks.addAll(newTasks);
      await _preferences.setString('task_list', jsonEncode(tasks));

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

```

## 10. Small configuration excerpts

### `pubspec.yaml`

```yaml
dependencies:
  camera: ^0.12.0+2
  google_mlkit_face_detection: ^0.14.0
```

### Android camera permission

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

### iOS camera usage description

```xml
<key>NSCameraUsageDescription</key>
<string>Task Force uses the camera only when you start an optional mood check-in.</string>
```

### Main menu connection in `lib/main.dart`

```dart
import 'screens/mood_check_in_screen.dart';

// Add to the main menu labels:
'Mood check-in',

// Add to the menu navigation branches:
} else if (item == 'Mood check-in') {
  screen = const MoodCheckInScreen();
}
```
