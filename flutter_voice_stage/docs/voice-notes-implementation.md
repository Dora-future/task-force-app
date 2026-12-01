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

`lib/screens/settings_screen.dart`, `_SettingsScreenState._header()`: the header uses the neutral **Settings** title rather than a profile-based greeting, so a developer default is not presented as the current viewer's identity.

## Voice note to task, calendar event, and reminder automation

### User flow

1. Open **Voice notes** and record/save a note as before.
2. Each saved note now offers **Create task** and **Add event** actions.
3. Choose one action. The dialog starts with the note title and a suggested time of tomorrow at 9:00 AM. Edit the title, add notes, choose the date/time, and choose whether a reminder should fire at the scheduled time or 5, 10, 30, or 60 minutes before it.
4. Save. The item is written to the shared local schedule. Tasks appear in Task Manager and on their date in Calendar. Events appear in Calendar and Event Organiser's shared schedule.
5. If a reminder is selected, the app requests OS/browser notification permission at that point. On grant, it enables reminders and syncs the local schedule through the existing reminder service. If permission is declined, the item is still saved but no notification is promised.
6. The note action changes to **Task added** or **Event added** to avoid duplicate creation. The data store also uses the voice note ID as an idempotency key.

### Task notes to calendar

Task Manager now has an optional **Task notes** field. That text is saved as `notes` on the task record. Calendar's dated task tile displays the saved notes. Tasks with dates already share the calendar and are eligible for the reminder scheduler; when no explicit task reminder exists, the existing scheduler uses 9:00 AM on the due date.

### Code, step by step

1. `lib/screens/voice_notes_screen.dart` imports `TaskForceDataStore`, `ReminderService`, and `TaskForcePreferences`. Its `_scheduleNote` method opens the editable scheduling dialog. A selected reminder first requests permission; a grant flips `reminders_enabled` to true. Then the method calls one of the store creation methods. Audio is still local and isn't transcribed; the user must review the title and enter any details.
2. `lib/services/taskforce_data_store.dart` adds `createTaskFromVoiceNote` and `createEventFromVoiceNote`. Each checks `sourceVoiceNoteId` before adding a record, writes through the existing `saveTasks`/`saveEvents` functions, and therefore uses the established persistence and reminder-sync path.
3. `lib/models/event_item.dart` adds the optional `sourceVoiceNoteId` field. Serialization omits it when absent and deserialization accepts old records without it, preserving backward compatibility.
4. `lib/main.dart` adds a notes controller to Task Manager and includes `notes` when serializing and loading `_TaskEntry`. Existing records default to an empty note.
5. `lib/screens/calendar_screen.dart` shows task notes and indicates when an explicit reminder exists. Events continue to show their notes/reminder status.
6. `lib/services/reminder_service.dart` is reused unchanged. It schedules event `reminderAt`, task explicit `reminderAt`, or (if none exists) task due date at 9 AM when reminders are enabled. On web and desktop, the current implementation uses foreground timers, so the app must remain open; native mobile scheduling uses the platform notification scheduler.

### Scope and limitations

- This is automatic transfer after the user reviews and confirms a schedule; it does not silently interpret the audio. Voice transcription is not implemented.
- The calendar is the app's shared on-device calendar, not Google Calendar/Outlook sync. External provider OAuth is still separate work.
- Notifications require permission and the reminders setting. Web/desktop timers may not fire after closing the app; this project does not yet have a server/background push scheduler.
- The suggested tomorrow-at-9 time is only a starting value and is editable before saving.
