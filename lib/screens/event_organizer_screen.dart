import 'package:flutter/material.dart';

import '../models/event_item.dart';
import '../services/app_preferences.dart';
import '../services/reminder_service.dart';
import '../services/taskforce_data_store.dart';
import '../widgets/reminder_offset_picker.dart';

class EventOrganizerScreen extends StatefulWidget {
  const EventOrganizerScreen({super.key});

  @override
  State<EventOrganizerScreen> createState() => _EventOrganizerScreenState();
}

class _EventOrganizerScreenState extends State<EventOrganizerScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TaskForceDataStore _store = TaskForceDataStore.instance;
  final List<EventItem> _events = [];

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  ReminderOffset _reminderOffset = ReminderOffset.none;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onEventsChanged);
    _loadEvents();
  }

  void _loadEvents() {
    _onEventsChanged();
    if (mounted) setState(() => _isLoading = false);
  }

  void _onEventsChanged() {
    if (!mounted) return;
    setState(() {
      _events
        ..clear()
        ..addAll(_store.events);
    });
  }

  Future<void> _saveEvents() => _store.saveEvents(_events);

  Future<void> _chooseDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (pickedDate == null) {
      return;
    }

    setState(() {
      _selectedDate = pickedDate;
    });
  }

  Future<void> _chooseTime() async {
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );

    if (pickedTime == null) {
      return;
    }

    setState(() {
      _selectedTime = pickedTime;
    });
  }

  Future<void> _addEvent() async {
    final String title = _titleController.text.trim();

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an event name first.')),
      );
      return;
    }

    final DateTime startTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final reminderAt = _reminderOffset.before(startTime);
    if (reminderAt != null && reminderAt.isAfter(DateTime.now())) {
      if (!await ReminderService.instance.requestPermission()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Allow notifications before receiving this reminder.')),
        );
      } else {
        await TaskForcePreferences.instance.setValue('reminders_enabled', true);
      }
    }

    final EventItem event = EventItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      startsAt: startTime,
      notes: _notesController.text.trim(),
      reminderAt: reminderAt,
    );

    setState(() {
      _events.add(event);
      _titleController.clear();
      _notesController.clear();
    });

    await _saveEvents();
  }

  Future<void> _deleteEvent(EventItem event) async {
    setState(() {
      _events.removeWhere((savedEvent) => savedEvent.id == event.id);
    });

    await _saveEvents();
  }

  @override
  void dispose() {
    _store.removeListener(_onEventsChanged);
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('Event organiser'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Event name',
                      labelStyle: TextStyle(color: Colors.white70),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white54),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      labelStyle: TextStyle(color: Colors.white70),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white54),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _chooseDate,
                          icon: const Icon(Icons.calendar_month),
                          label: Text(
                            '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _chooseTime,
                          icon: const Icon(Icons.access_time),
                          label: Text(_selectedTime.format(context)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ReminderOffsetPicker(
                    initial: _reminderOffset,
                    onChanged: (value) => setState(() => _reminderOffset = value),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _addEvent,
                    icon: const Icon(Icons.add),
                    label: const Text('Add event'),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Your events',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_events.isEmpty)
                    const Text(
                      'No events yet. Add one above.',
                      style: TextStyle(color: Colors.white70),
                    )
                  else
                    ..._events.map(
                      (event) => Card(
                        color: const Color(0xFF163A70),
                        child: ListTile(
                          title: Text(
                            event.title,
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            '${event.startsAt.day}/${event.startsAt.month}/${event.startsAt.year}'
                            ' at ${TimeOfDay.fromDateTime(event.startsAt).format(context)}'
                            '${event.reminderAt == null ? '' : '\nReminder: ${event.reminderAt!.day}/${event.reminderAt!.month} at ${TimeOfDay.fromDateTime(event.reminderAt!).format(context)}'}'
                            '${event.notes.isEmpty ? '' : '\n${event.notes}'}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete event',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.white70,
                            ),
                            onPressed: () => _deleteEvent(event),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
