import 'dart:math';
import '../models/circle_event_model.dart';
import '../models/club_head_request_model.dart';

abstract class CircleEventsRepository {
  Future<List<CircleEventModel>> getEventsForCircle(String circleId);
  Future<List<CircleEventModel>> getMyJoinedEvents(String userId);
  Future<CircleEventModel?> getEventByCode(String code);
  Future<CircleEventModel> joinEventByCode(
    String code, {
    required String userId,
    int customReminderMinutes = 15,
  });
  Future<void> leaveEvent(String eventId, String userId);
  Future<CircleEventModel> createEvent({
    required String circleId,
    required String circleName,
    required String title,
    required String description,
    required String venue,
    required DateTime startTime,
    required DateTime endTime,
    required String createdBy,
    String? customCode,
  });
  Future<ClubHeadRequestModel> requestClubHeadRole({
    required String circleId,
    required String circleName,
    required String userId,
    required String userName,
    required String userDept,
    required String reason,
  });
  Future<List<ClubHeadRequestModel>> getPendingClubHeadRequests();
  Future<void> approveClubHeadRequest(String requestId, bool approve);
  Future<bool> isUserClubHead(String circleId, String userId);
}

class LocalCircleEventsRepository implements CircleEventsRepository {
  final List<CircleEventModel> _events = [
    CircleEventModel(
      id: 'evt_iste_01',
      circleId: 'circle_iste_tkmce',
      circleName: 'ISTE TKMCE',
      title: 'Flutter & AI Mobile Dev Bootcamp',
      description:
          'Hands-on masterclass building production mobile apps with Riverpod, local alarms, and generative intelligence.',
      venue: 'Civil Seminar Hall, TKMCE',
      startTime: DateTime.now().add(const Duration(days: 2, hours: 3)),
      endTime: DateTime.now().add(const Duration(days: 2, hours: 6)),
      joinCode: 'ISTE-9842',
      createdBy: 'user_ananya',
      attendeeCount: 42,
    ),
    CircleEventModel(
      id: 'evt_ieee_01',
      circleId: 'circle_ieee_tkmce',
      circleName: 'IEEE TKMCE',
      title: 'Robotics & Hardware Hack Sprint',
      description:
          '36-hour sprint tackling embedded systems, microcontrollers, and IoT telemetry.',
      venue: 'APJ Kalam Hall, TKMCE',
      startTime: DateTime.now().add(const Duration(days: 5)),
      endTime: DateTime.now().add(const Duration(days: 6)),
      joinCode: 'IEEE-2026',
      createdBy: 'user_rahul',
      attendeeCount: 68,
    ),
  ];

  final Map<String, Set<String>> _eventAttendees = {
    'evt_iste_01': {'user_ananya', 'user_aditya'},
    'evt_ieee_01': {'user_rahul'},
  };

  final Map<String, Set<String>> _clubHeads = {
    'circle_iste_tkmce': {'user_ananya'},
    'circle_ieee_tkmce': {'user_rahul'},
  };

  final List<ClubHeadRequestModel> _headRequests = [];

  static String generateJoinCode(String circleName) {
    final prefix = circleName
        .replaceAll(RegExp(r'[^a-zA-Z]'), '')
        .toUpperCase()
        .padRight(4, 'TKM')
        .substring(0, min(4, circleName.length));
    final randomDigits = 1000 + Random().nextInt(9000);
    return '$prefix-$randomDigits';
  }

  @override
  Future<List<CircleEventModel>> getEventsForCircle(String circleId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return _events.where((e) => e.circleId == circleId).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  @override
  Future<List<CircleEventModel>> getMyJoinedEvents(String userId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final joinedEventIds = _eventAttendees.entries
        .where((e) => e.value.contains(userId))
        .map((e) => e.key)
        .toSet();

    return _events
        .where((e) => joinedEventIds.contains(e.id))
        .map((e) => e.copyWith(isAttending: true))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  @override
  Future<CircleEventModel?> getEventByCode(String code) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final normalized = code.trim().toUpperCase();
    try {
      return _events.firstWhere((e) => e.joinCode.toUpperCase() == normalized);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CircleEventModel> joinEventByCode(
    String code, {
    required String userId,
    int customReminderMinutes = 15,
  }) async {
    final event = await getEventByCode(code);
    if (event == null) {
      throw Exception('Invalid or expired event code: $code');
    }

    _eventAttendees.putIfAbsent(event.id, () => <String>{}).add(userId);
    final count = _eventAttendees[event.id]!.length;

    final updated = event.copyWith(
      attendeeCount: count,
      isAttending: true,
      customReminderMinutes: customReminderMinutes,
    );

    final idx = _events.indexWhere((e) => e.id == event.id);
    if (idx != -1) {
      _events[idx] = updated;
    }

    return updated;
  }

  @override
  Future<void> leaveEvent(String eventId, String userId) async {
    _eventAttendees[eventId]?.remove(userId);
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx != -1) {
      final current = _events[idx];
      _events[idx] = current.copyWith(
        attendeeCount: max(0, current.attendeeCount - 1),
        isAttending: false,
      );
    }
  }

  @override
  Future<CircleEventModel> createEvent({
    required String circleId,
    required String circleName,
    required String title,
    required String description,
    required String venue,
    required DateTime startTime,
    required DateTime endTime,
    required String createdBy,
    String? customCode,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final code = (customCode != null && customCode.trim().isNotEmpty)
        ? customCode.trim().toUpperCase()
        : generateJoinCode(circleName);

    final newEvent = CircleEventModel(
      id: 'evt_${DateTime.now().millisecondsSinceEpoch}',
      circleId: circleId,
      circleName: circleName,
      title: title,
      description: description,
      venue: venue,
      startTime: startTime,
      endTime: endTime,
      joinCode: code,
      createdBy: createdBy,
      attendeeCount: 1,
      isAttending: true,
    );

    _events.add(newEvent);
    _eventAttendees.putIfAbsent(newEvent.id, () => <String>{}).add(createdBy);
    return newEvent;
  }

  @override
  Future<ClubHeadRequestModel> requestClubHeadRole({
    required String circleId,
    required String circleName,
    required String userId,
    required String userName,
    required String userDept,
    required String reason,
  }) async {
    final req = ClubHeadRequestModel(
      id: 'req_${DateTime.now().millisecondsSinceEpoch}',
      circleId: circleId,
      circleName: circleName,
      userId: userId,
      userName: userName,
      userDept: userDept,
      reason: reason,
      status: 'pending',
    );
    _headRequests.add(req);
    return req;
  }

  @override
  Future<List<ClubHeadRequestModel>> getPendingClubHeadRequests() async {
    return _headRequests.where((r) => r.status == 'pending').toList();
  }

  @override
  Future<void> approveClubHeadRequest(String requestId, bool approve) async {
    final idx = _headRequests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      final req = _headRequests[idx];
      _headRequests[idx] = ClubHeadRequestModel(
        id: req.id,
        circleId: req.circleId,
        circleName: req.circleName,
        userId: req.userId,
        userName: req.userName,
        userDept: req.userDept,
        reason: req.reason,
        status: approve ? 'approved' : 'rejected',
        reviewedAt: DateTime.now(),
      );

      if (approve) {
        _clubHeads.putIfAbsent(req.circleId, () => <String>{}).add(req.userId);
      }
    }
  }

  @override
  Future<bool> isUserClubHead(String circleId, String userId) async {
    return _clubHeads[circleId]?.contains(userId) ?? false;
  }
}
