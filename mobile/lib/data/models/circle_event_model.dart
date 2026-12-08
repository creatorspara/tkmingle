class CircleEventModel {
  final String id;
  final String circleId;
  final String circleName;
  final String title;
  final String description;
  final String venue;
  final String? bannerUrl;
  final DateTime startTime;
  final DateTime endTime;
  final String joinCode;
  final String createdBy;
  final String status;
  final int attendeeCount;
  final bool isAttending;
  final int customReminderMinutes;
  final DateTime createdAt;

  CircleEventModel({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.title,
    required this.description,
    this.venue = 'TKMCE Campus',
    this.bannerUrl,
    required this.startTime,
    required this.endTime,
    required this.joinCode,
    required this.createdBy,
    this.status = 'scheduled',
    this.attendeeCount = 1,
    this.isAttending = false,
    this.customReminderMinutes = 15,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isUpcoming => startTime.isAfter(DateTime.now());
  bool get isLive =>
      DateTime.now().isAfter(startTime) && DateTime.now().isBefore(endTime);
  bool get isEnded => DateTime.now().isAfter(endTime);

  Duration get timeUntilStart => startTime.difference(DateTime.now());

  CircleEventModel copyWith({
    String? id,
    String? circleId,
    String? circleName,
    String? title,
    String? description,
    String? venue,
    String? bannerUrl,
    DateTime? startTime,
    DateTime? endTime,
    String? joinCode,
    String? createdBy,
    String? status,
    int? attendeeCount,
    bool? isAttending,
    int? customReminderMinutes,
    DateTime? createdAt,
  }) {
    return CircleEventModel(
      id: id ?? this.id,
      circleId: circleId ?? this.circleId,
      circleName: circleName ?? this.circleName,
      title: title ?? this.title,
      description: description ?? this.description,
      venue: venue ?? this.venue,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      joinCode: joinCode ?? this.joinCode,
      createdBy: createdBy ?? this.createdBy,
      status: status ?? this.status,
      attendeeCount: attendeeCount ?? this.attendeeCount,
      isAttending: isAttending ?? this.isAttending,
      customReminderMinutes:
          customReminderMinutes ?? this.customReminderMinutes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'circle_id': circleId,
      'circle_name': circleName,
      'title': title,
      'description': description,
      'venue': venue,
      'banner_url': bannerUrl,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime.toIso8601String(),
      'join_code': joinCode,
      'created_by': createdBy,
      'status': status,
      'attendee_count': attendeeCount,
      'is_attending': isAttending,
      'custom_reminder_minutes': customReminderMinutes,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory CircleEventModel.fromJson(Map<String, dynamic> json) {
    return CircleEventModel(
      id: json['id'] as String? ?? json['event_id'] as String? ?? '',
      circleId: json['circle_id'] as String? ?? '',
      circleName: json['circle_name'] as String? ?? 'Campus Circle',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      venue: json['venue'] as String? ?? 'TKMCE Campus',
      bannerUrl: json['banner_url'] as String?,
      startTime: json['start_time'] != null
          ? DateTime.parse(json['start_time'] as String)
          : DateTime.now().add(const Duration(days: 1)),
      endTime: json['end_time'] != null
          ? DateTime.parse(json['end_time'] as String)
          : DateTime.now().add(const Duration(days: 1, hours: 2)),
      joinCode: (json['join_code'] as String? ?? '').toUpperCase().trim(),
      createdBy: json['created_by'] as String? ?? '',
      status: json['status'] as String? ?? 'scheduled',
      attendeeCount: json['attendee_count'] as int? ?? 1,
      isAttending: json['is_attending'] as bool? ?? false,
      customReminderMinutes: json['custom_reminder_minutes'] as int? ?? 15,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }
}
