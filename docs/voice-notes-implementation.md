# Flutter voice notes implementation

## User flow

1. From the Home menu, choose **Voice notes**.
2. The page shows a clear recorder panel and a saved-notes section. When there are no notes, the page explains how to create the first one.
3. Optionally enter a title, then press **Start recording**. The app requests microphone permission at that point only.
4. Speak for up to 60 seconds and press **Stop and save**. The recorder captures mono 16 kHz PCM audio, wraps it in a WAV header, and saves it on the current device.
5. The new note appears with its title, timestamp, duration, and play/delete controls. Playback reads the saved WAV bytes from local preferences; delete removes that entry from local storage.

## Code map

- `lib/screens/voice_notes_screen.dart` defines `VoiceNotesScreen` and the local `_VoiceNote` model.
- `lib/main.dart` imports the page and routes the Home menu's **Voice notes** item to it.
- `pubspec.yaml` adds `record` for microphone capture and `audioplayers` for playback.
- Android `RECORD_AUDIO` and iOS `NSMicrophoneUsageDescription` declare why the operating system can request microphone access.

The UI displays recording state, elapsed time, errors and a saved-note empty state. Audio remains local: this feature does not upload recordings or generate an automatic transcript. The 60-second limit and storage-size guard avoid unbounded browser local-storage use. If the local preference store is full, the page reports that and asks the user to remove older recordings.

## Important limits

Recordings are stored as base64 WAV strings in the existing shared-preferences store to work with the project's current cross-platform storage, including Flutter web. This is suitable for short prototype notes but is not a production audio archive. A production version should use files or object storage with per-user encryption, retention/deletion rules, backup policy, and a database index. Browser microphone capture requires localhost/HTTPS and the user must grant permission. No transcription is included.

## Dependencies

- `record: ^6.2.1` — official package API uses `AudioRecorder.hasPermission`, `startStream(RecordConfig(...))`, `stop`, and `dispose`.
- `audioplayers: ^6.7.1` — playback of stored WAV bytes uses `AudioPlayer.play(BytesSource(..., mimeType: 'audio/wav'))`.

Reference docs: [record package](https://pub.dev/packages/record), [audioplayers package](https://pub.dev/packages/audioplayers).

## Settings screen personalization change


## Voice note automation implementation

See `docs/voice-notes-implementation.md`, section “Voice note to task, calendar event, and reminder automation”, for the step-by-step user flow, code map, implementation sequence, and limitations. In brief: each saved recording offers an editable task/event schedule dialog; items are linked to their source note and deduplicated; task notes are persisted and shown on calendar; reminders reuse the existing local notification service after permission is granted. Audio transcription and third-party calendar account sync are not implemented. Web/desktop reminders currently require the app to remain open.

## Task Management screen reference update

`TaskManagerScreen` now follows the supplied mobile reference: purple action strip, current-month date grid, blue Task management menu card, Task Force artwork with caption, and a fixed gold bottom navigation with Tasks selected. The layout is centered to 430 px on larger viewports and uses the available width on phones.

The calendar day can be selected. **New task** opens an editable title/notes dialog and saves the task with that selected day as its due date. **Scheduled task**, **Monthly view**, and **Calendar** open the shared calendar; **Voice notes** and **Events** open their existing screens; **Daily task** lists tasks due on the selected day; **Daily view** opens the calendar's daily mode. Saved tasks remain visible below the reference composition with completion checkboxes. This keeps the reference screen functional while preserving saved task access.

Implementation: `lib/main.dart`, `_TaskManagerScreenState.build`, `_calendarDate`, `_quickAddTask`, and `_openTaskMenu`. The image reuses `lib/assets/images/2.jpg`; the caption is rendered as a Flutter overlay. The code was formatted and `dart analyze lib/main.dart` returned no issues.

## Calendar day, week, month, and year modes

The Calendar screen now includes a segmented Day / Week / Month / Year selector. Day shows one selected date and its task/event agenda with day navigation. Week displays selectable dates for Monday through Sunday and an agenda for the selected weekday. Month is the activity-dot calendar. Year displays all twelve months with task/event counts; selecting a month opens that month grid. All modes read the same TaskForceDataStore records.

Task Management shortcuts now include **Daily task**, **Daily view**, **Monthly view**, **Weekly view**, and **Yearly view**. They seed calendar navigation with the selected date from the Task Management mini calendar; Daily task opens the day's task list and Daily view opens the selected day's calendar agenda. Implementation is in `lib/screens/calendar_screen.dart` (`_viewSelector`, `_calendarView`, `_dailyHeader`, `_weekView`, `_monthGrid`, `_yearView`) and `lib/main.dart` (`_openTaskMenu`). Dart analysis completed with no issues after the style cleanup.

## Expanded reminder choices

The reusable `lib/widgets/reminder_offset_picker.dart` supports none, at-time, 5/10/30 minutes, 1 hour, 8 hours, 1 day, 1 week, 1 month, and custom offset. Custom reminders accept 1–999 units of minutes, hours, days, weeks, or months. Month arithmetic is calendar-aware with the day clamped to the destination month's last day.

The picker is connected to Calendar event/task creation, Event Organiser, and voice-note-to-task/event planning. Each form calculates a reminder timestamp relative to its scheduled time (tasks default to 9:00 AM on the due date). Future reminders request notification permission; after a grant, `reminders_enabled` is set and the shared store invokes the existing reminder sync. A denial still allows the task/event to be saved. Web and desktop delivery remains foreground-only and requires the app to stay open.

Code flow: `ReminderOffsetPicker` returns a `ReminderOffset`; each form calls `before(scheduledDateTime)` and saves the result as `reminderAt`; `TaskForceDataStore.saveTasks/saveEvents` persists the record and synchronizes the reminder service. Dart analysis passed for all affected screens and the shared picker.

## Responsive, clickable Task Management mini-calendar

The Task Management mini-calendar now uses `_calendarMonth` for month navigation and `_selectedDay` for its active date. It renders six week rows, making every month fit, and each date cell is fully clickable. Selected days are highlighted, adjacent-month dates are dimmed, and a dot marks saved task/event activity. Selecting an adjacent-month date also moves the displayed month.

The month/date title opens a custom date picker, then updates the mini-calendar and selection together. The selected-day strip shows task/event counts, opens the shared CalendarScreen in daily mode, and offers one-tap task creation for the selected date. The **Daily task** and **Daily view** menu items use that selected date; month/week/year shortcuts pass it through to the corresponding CalendarScreen view. The calendar width remains capped at 430 px on desktop and fills narrow phone layouts; the page scrolls vertically.

Implementation: `lib/main.dart`, `_selectedDay`, `_calendarMonth`, `_chooseCustomDay`, `_selectedDayAgenda`, `_calendarDate`, and `_openTaskMenu`. Dart formatting ran and analyzer reported no issues.

## Hot-reload initialization safety

The Task Management mini-calendar date fields now use nullable backing storage with computed defaults. Flutter hot reload can preserve an old `State` instance after a field is added; defaulting `_selectedDay` and `_calendarMonth` through getters prevents `.year` access on an uninitialized date after reload. User selections are retained in the backing fields during normal app state. Analyzer reports no issues for `lib/main.dart`.
