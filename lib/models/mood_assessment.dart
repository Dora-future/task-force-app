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
