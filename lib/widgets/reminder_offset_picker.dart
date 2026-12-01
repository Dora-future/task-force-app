import 'package:flutter/material.dart';

/// A reminder offset that can represent calendar months as well as durations.
class ReminderOffset {
  const ReminderOffset._(this.id, this.label, this.amount, this.unit);

  final String id;
  final String label;
  final int amount;
  final String unit;

  static const none = ReminderOffset._('none', 'No reminder', 0, 'minutes');
  static const atTime = ReminderOffset._('at', 'At scheduled time', 0, 'minutes');
  static const fiveMinutes = ReminderOffset._('5m', '5 minutes before', 5, 'minutes');
  static const tenMinutes = ReminderOffset._('10m', '10 minutes before', 10, 'minutes');
  static const thirtyMinutes = ReminderOffset._('30m', '30 minutes before', 30, 'minutes');
  static const oneHour = ReminderOffset._('1h', '1 hour before', 1, 'hours');
  static const eightHours = ReminderOffset._('8h', '8 hours before', 8, 'hours');
  static const oneDay = ReminderOffset._('1d', '1 day before', 1, 'days');
  static const oneWeek = ReminderOffset._('1w', '1 week before', 1, 'weeks');
  static const oneMonth = ReminderOffset._('1mo', '1 month before', 1, 'months');

  factory ReminderOffset.custom(int amount, String unit) => ReminderOffset._(
    'custom:$amount:$unit', '$amount $unit before (custom)', amount, unit,
  );

  DateTime? before(DateTime scheduled) {
    if (id == 'none') return null;
    if (id == 'at') return scheduled;
    if (unit == 'months') {
      final targetMonth = DateTime(scheduled.year, scheduled.month - amount, 1);
      final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
      return DateTime(targetMonth.year, targetMonth.month,
          scheduled.day.clamp(1, lastDay), scheduled.hour, scheduled.minute);
    }
    final duration = switch (unit) {
      'minutes' => Duration(minutes: amount),
      'hours' => Duration(hours: amount),
      'days' => Duration(days: amount),
      'weeks' => Duration(days: amount * 7),
      _ => Duration(minutes: amount),
    };
    return scheduled.subtract(duration);
  }
}

class ReminderOffsetPicker extends StatefulWidget {
  const ReminderOffsetPicker({super.key, this.initial = ReminderOffset.tenMinutes, required this.onChanged});

  final ReminderOffset initial;
  final ValueChanged<ReminderOffset> onChanged;

  @override
  State<ReminderOffsetPicker> createState() => _ReminderOffsetPickerState();
}

class _ReminderOffsetPickerState extends State<ReminderOffsetPicker> {
  late ReminderOffset _selected = widget.initial;

  static const List<ReminderOffset> _presets = [
    ReminderOffset.none, ReminderOffset.atTime, ReminderOffset.fiveMinutes,
    ReminderOffset.tenMinutes, ReminderOffset.thirtyMinutes, ReminderOffset.oneHour,
    ReminderOffset.eightHours, ReminderOffset.oneDay, ReminderOffset.oneWeek,
    ReminderOffset.oneMonth,
  ];

  Future<void> _select(String id) async {
    ReminderOffset? next = _presets.where((item) => item.id == id).firstOrNull;
    if (id == 'custom') next = await _customOffset();
    if (next == null || !mounted) return;
    setState(() => _selected = next!);
    widget.onChanged(next);
  }

  Future<ReminderOffset?> _customOffset() async {
    final amount = TextEditingController(text: '2');
    String unit = 'hours';
    final result = await showDialog<ReminderOffset>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
        title: const Text('Custom reminder'),
        content: Row(children: [
          Expanded(child: TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'How long before?'))),
          const SizedBox(width: 10),
          DropdownButton<String>(value: unit, items: const [
            DropdownMenuItem(value: 'minutes', child: Text('minutes')),
            DropdownMenuItem(value: 'hours', child: Text('hours')),
            DropdownMenuItem(value: 'days', child: Text('days')),
            DropdownMenuItem(value: 'weeks', child: Text('weeks')),
            DropdownMenuItem(value: 'months', child: Text('months')),
          ], onChanged: (value) { if (value != null) setDialog(() => unit = value); }),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () { final n = int.tryParse(amount.text); if (n != null && n > 0 && n <= 999) Navigator.pop(context, ReminderOffset.custom(n, unit)); }, child: const Text('Apply')),
        ],
      )),
    );
    amount.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: _selected.id.startsWith('custom:') ? 'custom' : _selected.id,
    decoration: const InputDecoration(labelText: 'Reminder'),
    items: [
      for (final option in _presets) DropdownMenuItem(value: option.id, child: Text(option.label)),
      DropdownMenuItem(value: 'custom', child: Text(_selected.id.startsWith('custom:') ? _selected.label : 'Custom…')),
    ],
    onChanged: (value) { if (value != null) _select(value); },
  );
}
