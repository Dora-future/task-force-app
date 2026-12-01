# Mood-aware AI planning and approval flow

## Goal

Use a mood category only when the user explicitly opts in, to adjust the size and pacing of suggested task steps. The app's existing planner is a transparent rule-based prototype, not a connected generative AI model. Mood context only changes proposal wording and step order.

## User flow

1. On Mood Check-in, the user enters text, chooses a mood, or confirms the optional camera's positive cue.
2. The user may enable **Save my chosen mood for AI planning**. This stores only the selected mood category on the device. It is off by default; typed text and camera images are never stored by this flow.
3. The saved category expires after 24 hours. The user can turn the switch off to remove the stored category.
4. AI Task Planner shows an optional **Use saved mood** switch, off by default. The user can open Mood Check-in from this screen to make or update a saved selection.
5. When enabled, `TaskPlanner.createProposal` uses the category to adjust the suggested steps for low, stressed, frustrated, tired, or positive moods. An unknown/unsure mood uses the ordinary task breakdown.
6. The user can edit every proposed step. The app does not create tasks until the user taps **Approve and add tasks** and confirms in the dialog. Only the reviewed steps are added to the existing local Task Manager list.

## Code changes

- `lib/services/mood_context_store.dart`: stores and reads only the mood enum name and a timestamp via `SharedPreferencesAsync`; removes expired data after 24 hours and clears data when the user opts out.
- `lib/screens/mood_check_in_screen.dart`: adds the explicit save opt-in, restores an unexpired saved category, and persists the selected category without retaining the user's typed sentence or photo.
- `lib/services/task_planner.dart`: accepts an optional `MoodAssessment` and creates mood-specific, smaller or paced task steps. The planner remains deterministic and local.
- `lib/models/task_breakdown_proposal.dart`: carries an optional explanation and mood label so the interface can explain why the proposal differs.
- `lib/screens/ai_planner_screen.dart`: loads local mood context, lets the user separately enable its use for a proposal, displays an explanation, and retains editing plus confirmation before task creation.

## Copy shown in the app

Mood storage switch: “Save my chosen mood for AI planning” and “Stores only the mood category on this device. Off by default.”

Planner control: “Use saved mood: [mood]” and “Off by default. It only adjusts the suggested steps; review them before adding.”

Proposal note: “A [gentler/lower-pressure/reset-first/lower-energy/paced] plan based on the mood you chose. Mood is optional context; change it or turn it off any time.”

## Scope and limitations

This implementation is a rule-based prototype. It does not send mood data to a model or backend, diagnose emotion, infer negative mood from a face, schedule breaks, or create reminders automatically. The only automation is adding user-reviewed task steps to the existing local task list after explicit approval. Run analyzer and device tests before treating the feature as validated.
