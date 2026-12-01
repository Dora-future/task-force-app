import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/event_item.dart';
import '../services/app_preferences.dart';
import '../services/reminder_service.dart';
import '../services/taskforce_data_store.dart';

class VoiceNotesScreen extends StatefulWidget {
  const VoiceNotesScreen({super.key});

  @override
  State<VoiceNotesScreen> createState() => _VoiceNotesScreenState();
}

class _VoiceNotesScreenState extends State<VoiceNotesScreen> {
  static const String _storageKey = 'voice_notes_audio_v1';
  static const int _sampleRate = 16000;
  static const int _maxSeconds = 60;
  static const Color _navy = Color(0xFF0B1330);
  static const Color _blue = Color(0xFF163A70);
  static const Color _gold = Color(0xFFF4C95D);

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  final TaskForceDataStore _dataStore = TaskForceDataStore.instance;
  final TextEditingController _titleController = TextEditingController();
  final List<_VoiceNote> _notes = [];
  final BytesBuilder _audioBuffer = BytesBuilder(copy: false);

  StreamSubscription<Uint8List>? _audioSubscription;
  StreamSubscription<void>? _playerCompleteSubscription;
  Timer? _recordingTimer;
  Duration _recordingDuration = Duration.zero;
  bool _isRecording = false;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _playingNoteId;
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadNotes();
    _playerCompleteSubscription = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingNoteId = null);
    });
  }

  Future<void> _loadNotes() async {
    try {
      final String? saved = await _preferences.getString(_storageKey);
      if (saved != null) {
        final List<dynamic> decoded = jsonDecode(saved) as List<dynamic>;
        _notes
          ..clear()
          ..addAll(decoded.map(
            (dynamic value) => _VoiceNote.fromJson(
              value as Map<String, dynamic>,
            ),
          ));
      }
    } catch (_) {
      _message = 'Saved recordings could not be loaded from this device.';
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _startRecording() async {
    if (_isRecording || _isSaving) return;
    try {
      if (!await _recorder.hasPermission()) {
        setState(() => _message = 'Allow microphone access to record a note.');
        return;
      }

      _audioBuffer.clear();
      _recordingDuration = Duration.zero;
      final Stream<Uint8List> stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
        ),
      );
      _audioSubscription = stream.listen(
        _audioBuffer.add,
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _message = 'Recording stopped because the microphone failed.';
              _isRecording = false;
            });
          }
        },
      );
      setState(() {
        _isRecording = true;
        _message = 'Recording on this device. Stop when you are ready.';
      });
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        setState(() => _recordingDuration += const Duration(seconds: 1));
        if (_recordingDuration.inSeconds >= _maxSeconds) {
          unawaited(_stopRecording());
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _message = 'Could not start recording. Check microphone permission.';
        });
      }
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    try {
      await _audioSubscription?.cancel();
      _audioSubscription = null;
      await _recorder.stop();
      final Uint8List pcm = _audioBuffer.takeBytes();
      if (pcm.isEmpty) {
        setState(() {
          _isRecording = false;
          _message = 'No audio was captured. Try recording again.';
        });
        return;
      }
      setState(() {
        _isRecording = false;
        _isSaving = true;
        _message = 'Saving your voice note on this device…';
      });

      final String title = _titleController.text.trim().isEmpty
          ? 'Voice note ${DateTime.now().toLocal().toString().substring(0, 16)}'
          : _titleController.text.trim();
      final _VoiceNote note = _VoiceNote(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        createdAt: DateTime.now(),
        durationSeconds: _recordingDuration.inSeconds,
        audioBase64: base64Encode(_makeWav(pcm)),
      );
      final List<_VoiceNote> updated = [note, ..._notes];
      final String encoded = jsonEncode(updated.map((item) => item.toJson()).toList());
      // Keep browser-backed preferences below typical local-storage limits.
      if (utf8.encode(encoded).length > 3800000) {
        throw StateError('Storage is full. Delete older notes and try again.');
      }
      await _preferences.setString(_storageKey, encoded);
      _notes
        ..clear()
        ..addAll(updated);
      _titleController.clear();
      setState(() {
        _isSaving = false;
        _message = 'Voice note saved. It stays on this device.';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _isSaving = false;
          _message = error is StateError
              ? error.message
              : 'Could not save the recording. Free some device storage and retry.';
        });
      }
    }
  }

  Uint8List _makeWav(Uint8List pcm) {
    const int channels = 1;
    const int bitsPerSample = 16;
    final ByteData header = ByteData(44);
    void writeLabel(int offset, String label) {
      for (int i = 0; i < label.length; i++) {
        header.setUint8(offset + i, label.codeUnitAt(i));
      }
    }

    writeLabel(0, 'RIFF');
    header.setUint32(4, 36 + pcm.length, Endian.little);
    writeLabel(8, 'WAVE');
    writeLabel(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, _sampleRate, Endian.little);
    header.setUint32(28, _sampleRate * channels * bitsPerSample ~/ 8, Endian.little);
    header.setUint16(32, channels * bitsPerSample ~/ 8, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    writeLabel(36, 'data');
    header.setUint32(40, pcm.length, Endian.little);
    return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm]);
  }

  Future<void> _play(_VoiceNote note) async {
    try {
      if (_playingNoteId == note.id) {
        await _player.stop();
        setState(() => _playingNoteId = null);
        return;
      }
      setState(() => _playingNoteId = note.id);
      await _player.play(
        BytesSource(base64Decode(note.audioBase64), mimeType: 'audio/wav'),
      );
    } catch (_) {
      setState(() {
        _playingNoteId = null;
        _message = 'This recording could not be played on this device.';
      });
    }
  }

  Future<void> _delete(_VoiceNote note) async {
    final List<_VoiceNote> updated = _notes
        .where((item) => item.id != note.id)
        .toList();
    try {
      await _preferences.setString(
        _storageKey,
        jsonEncode(updated.map((item) => item.toJson()).toList()),
      );
      setState(() {
        _notes
          ..clear()
          ..addAll(updated);
        _message = 'Voice note deleted from this device.';
      });
    } catch (_) {
      setState(() => _message = 'Could not delete the voice note.');
    }
  }

  Future<void> _scheduleNote(_VoiceNote note, {required bool asEvent}) async {
    final title = TextEditingController(text: note.title);
    final details = TextEditingController();
    DateTime scheduled = DateTime.now().add(const Duration(days: 1));
    scheduled = DateTime(scheduled.year, scheduled.month, scheduled.day, 9);
    TimeOfDay time = TimeOfDay.fromDateTime(scheduled);
    int reminderMinutes = 10;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(asEvent ? 'Plan event from voice note' : 'Create task from voice note'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, autofocus: true, decoration: InputDecoration(labelText: asEvent ? 'Event name' : 'Task name')),
              TextField(controller: details, maxLines: 3, decoration: const InputDecoration(labelText: 'Notes (optional)')),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: Text('Date: ${scheduled.day}/${scheduled.month}/${scheduled.year}')),
                TextButton(onPressed: () async {
                  final picked = await showDatePicker(context: context, initialDate: scheduled, firstDate: DateTime.now(), lastDate: DateTime(2100));
                  if (picked != null) setDialog(() => scheduled = DateTime(picked.year, picked.month, picked.day, time.hour, time.minute));
                }, child: const Text('Choose')),
              ]),
              TextButton.icon(onPressed: () async {
                final picked = await showTimePicker(context: context, initialTime: time);
                if (picked != null) setDialog(() { time = picked; scheduled = DateTime(scheduled.year, scheduled.month, scheduled.day, time.hour, time.minute); });
              }, icon: const Icon(Icons.schedule), label: Text(time.format(context))),
              DropdownButtonFormField<int>(
                initialValue: reminderMinutes,
                decoration: const InputDecoration(labelText: 'Reminder'),
                items: const [
                  DropdownMenuItem(value: -1, child: Text('No reminder')),
                  DropdownMenuItem(value: 0, child: Text('At scheduled time')),
                  DropdownMenuItem(value: 5, child: Text('5 minutes before')),
                  DropdownMenuItem(value: 10, child: Text('10 minutes before')),
                  DropdownMenuItem(value: 30, child: Text('30 minutes before')),
                  DropdownMenuItem(value: 60, child: Text('1 hour before')),
                ],
                onChanged: (value) { if (value != null) setDialog(() => reminderMinutes = value); },
              ),
              const SizedBox(height: 8),
              const Text('Audio is not transcribed. Review the title and add any details before saving.', style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(asEvent ? 'Add to calendar' : 'Create task')),
          ],
        ),
      ),
    );
    if (result == true && title.text.trim().isNotEmpty) {
      final reminderAt = reminderMinutes < 0 ? null : scheduled.subtract(Duration(minutes: reminderMinutes));
      if (reminderAt != null && reminderAt.isAfter(DateTime.now())) {
        final granted = await ReminderService.instance.requestPermission();
        if (granted) await TaskForcePreferences.instance.setValue('reminders_enabled', true);
      }
      if (asEvent) {
        await _dataStore.createEventFromVoiceNote(voiceNoteId: note.id, title: title.text.trim(), notes: details.text.trim(), startsAt: scheduled, reminderAt: reminderAt);
      } else {
        await _dataStore.createTaskFromVoiceNote(voiceNoteId: note.id, title: title.text.trim(), notes: details.text.trim(), dueAt: scheduled, reminderAt: reminderAt);
      }
      if (mounted) setState(() => _message = asEvent ? 'Event added to calendar.' : 'Task added to task manager and calendar.');
    }
    title.dispose();
    details.dispose();
  }

  String _formatDuration(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _recordingTimer?.cancel();
    unawaited(_audioSubscription?.cancel());
    unawaited(_playerCompleteSubscription?.cancel());
    unawaited(_recorder.dispose());
    unawaited(_player.dispose());
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      appBar: AppBar(
        backgroundColor: _blue,
        foregroundColor: Colors.white,
        title: const Text('Voice notes'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CAPTURE NOW · REVISIT ANYTIME',
                style: TextStyle(
                  color: _gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Capture a thought',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Record a spoken thought without needing to type. Your audio is saved on this device and is not uploaded.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 18),
              _buildRecorderCard(),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Saved voice notes',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_notes.length}',
                    style: const TextStyle(color: Colors.white60),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(color: _gold),
                  ),
                )
              else if (_notes.isEmpty)
                _buildEmptyState()
              else
                ..._notes.map(_buildNoteCard),
              if (_message != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _message!,
                    style: const TextStyle(color: _gold, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecorderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF214679), Color(0xFF192F54)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF5378AE)),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: _isRecording ? const Color(0xFFFF6D6D) : _gold,
            child: Icon(
              _isRecording ? Icons.graphic_eq : Icons.mic_none_rounded,
              color: _navy,
              size: 30,
            ),
          ),
          const SizedBox(height: 11),
          Text(
            _isRecording ? 'Recording your note' : 'Record a voice note',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _isRecording
                ? '${_formatDuration(_recordingDuration.inSeconds)} / 01:00 · tap stop when ready'
                : 'Up to 60 seconds. Stop whenever you are ready.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: _titleController,
            maxLength: 80,
            style: const TextStyle(color: Colors.black87),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Give this note a title (optional)',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSaving
                  ? null
                  : _isRecording
                      ? _stopRecording
                      : _startRecording,
              style: FilledButton.styleFrom(
                backgroundColor: _isRecording ? const Color(0xFFFF7777) : _gold,
                foregroundColor: _navy,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: Icon(_isRecording ? Icons.stop_rounded : Icons.mic_rounded),
              label: Text(
                _isSaving
                    ? 'Saving…'
                    : _isRecording
                        ? 'Stop and save'
                        : 'Start recording',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'Microphone access is requested only when you start recording.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF17264A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: const Column(
        children: [
          Icon(Icons.library_music_outlined, color: _gold, size: 30),
          SizedBox(height: 9),
          Text(
            'No recordings yet',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 4),
          Text(
            'Your saved notes will appear here. Press Start recording to make your first one.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteCard(_VoiceNote note) {
    final bool playing = _playingNoteId == note.id;
    final bool hasTask = _dataStore.tasks.any((task) => task['sourceVoiceNoteId'] == note.id);
    final bool hasEvent = _dataStore.events.any((event) => event.sourceVoiceNoteId == note.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF17264A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Row(
        children: [
          IconButton(
            tooltip: playing ? 'Stop playback' : 'Play voice note',
            onPressed: () => _play(note),
            icon: Icon(
              playing ? Icons.stop_circle_outlined : Icons.play_circle_fill,
              color: _gold,
              size: 34,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${note.createdAt.toLocal().toString().substring(0, 16)} · ${_formatDuration(note.durationSeconds)}',
                  style: const TextStyle(color: Colors.white60, fontSize: 10),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete voice note',
            onPressed: () => _delete(note),
            icon: const Icon(Icons.delete_outline, color: Colors.white70),
          ),
        ],
      ),
          Wrap(spacing: 8, runSpacing: 2, children: [
            OutlinedButton.icon(onPressed: hasTask ? null : () => _scheduleNote(note, asEvent: false), icon: const Icon(Icons.add_task, size: 17), label: Text(hasTask ? 'Task added' : 'Create task')),
            OutlinedButton.icon(onPressed: hasEvent ? null : () => _scheduleNote(note, asEvent: true), icon: const Icon(Icons.event_available, size: 17), label: Text(hasEvent ? 'Event added' : 'Add event')),
          ]),
        ],
      ),
    );
  }
}

class _VoiceNote {
  const _VoiceNote({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.durationSeconds,
    required this.audioBase64,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final int durationSeconds;
  final String audioBase64;

  Map<String, Object> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'durationSeconds': durationSeconds,
        'audioBase64': audioBase64,
      };

  factory _VoiceNote.fromJson(Map<String, dynamic> json) => _VoiceNote(
        id: json['id'] as String,
        title: json['title'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        durationSeconds: json['durationSeconds'] as int,
        audioBase64: json['audioBase64'] as String,
      );
}
