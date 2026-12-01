class TaskBreakdownProposal {
  const TaskBreakdownProposal({
    required this.originalTask,
    required this.steps,
    this.moodNote,
    this.moodLabel,
    this.scheduleNote,
  });

  final String originalTask;
  final List<String> steps;
  final String? moodNote;
  final String? moodLabel;
  final String? scheduleNote;
}
