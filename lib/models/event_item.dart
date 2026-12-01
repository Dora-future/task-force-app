class EventItem {
  const EventItem({
    required this.id,
    required this.title,
    required this.startsAt,
    this.notes = '',
    this.reminderAt,
    this.sourceVoiceNoteId,
  });

  final String id;
  final String title;
  final DateTime startsAt;
  final String notes;
  final DateTime? reminderAt;
  final String? sourceVoiceNoteId;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'startsAt': startsAt.toIso8601String(),
      'notes': notes,
      'reminderAt': reminderAt?.toIso8601String(),
      if (sourceVoiceNoteId != null) 'sourceVoiceNoteId': sourceVoiceNoteId,
    };
  }

  factory EventItem.fromJson(Map<String, dynamic> json) {
    return EventItem(
      id: json['id'] as String,
      title: json['title'] as String,
      startsAt: DateTime.parse(json['startsAt'] as String),
      notes: json['notes'] as String? ?? '',
      reminderAt: json['reminderAt'] == null
          ? null
          : DateTime.parse(json['reminderAt'] as String),
      sourceVoiceNoteId: json['sourceVoiceNoteId'] as String?,
    );
  }
}
