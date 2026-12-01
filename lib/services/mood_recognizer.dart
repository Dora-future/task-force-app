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
