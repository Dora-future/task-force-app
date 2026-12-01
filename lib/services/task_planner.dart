import '../models/mood_assessment.dart';
import '../models/task_breakdown_proposal.dart';
import '../models/event_item.dart';

/// Transparent rule-based planner. Mood changes the size and pacing of steps.
class TaskPlanner {
  TaskBreakdownProposal createProposal(
    String task, {
    MoodAssessment? mood,
    DateTime? startDate,
    List<EventItem> events = const [],
  }) {
    final cleanedTask = task.trim();
    final moodPlan = _stepsForMood(cleanedTask, mood?.mood);

    return TaskBreakdownProposal(
      originalTask: cleanedTask,
      steps: moodPlan.steps,
      moodNote: moodPlan.note,
      moodLabel: mood?.label,
      scheduleNote: startDate == null ? null : _scheduleNote(startDate, events),
    );
  }

  String _scheduleNote(DateTime start, List<EventItem> events) {
    final dayEvents = events
        .where(
          (event) =>
              event.startsAt.year == start.year &&
              event.startsAt.month == start.month &&
              event.startsAt.day == start.day,
        )
        .length;
    if (dayEvents == 0) {
      return 'Calendar check: no existing events on the selected start date.';
    }
    return 'Calendar check: $dayEvents existing event${dayEvents == 1 ? '' : 's'} on the selected start date; review the task timing.';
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
