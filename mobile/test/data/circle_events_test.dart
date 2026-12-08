import 'package:flutter_test/flutter_test.dart';
import 'package:tkmingle/data/repositories/circle_events_repository.dart';

void main() {
  group('v3.0 Circle Events & Club Head Management Tests', () {
    late LocalCircleEventsRepository eventRepo;

    setUp(() {
      eventRepo = LocalCircleEventsRepository();
    });

    test('Join code normalization and event lookup is case-insensitive',
        () async {
      // Lookup with lowercase and whitespace
      final event = await eventRepo.getEventByCode('  iste-9842  ');
      expect(event, isNotNull);
      expect(event!.title, contains('Flutter & AI'));
      expect(event.circleName, equals('ISTE TKMCE'));
      expect(event.joinCode, equals('ISTE-9842'));
    });

    test('Join event by code registers attendee and marks isAttending true',
        () async {
      const studentUser = 'user_current';
      final joined = await eventRepo.joinEventByCode(
        'iste-9842',
        userId: studentUser,
        customReminderMinutes: 30,
      );

      expect(joined.isAttending, isTrue);
      expect(joined.customReminderMinutes, equals(30));
      expect(joined.attendeeCount, greaterThanOrEqualTo(3));

      // Verify user's joined events list
      final myEvents = await eventRepo.getMyJoinedEvents(studentUser);
      expect(myEvents.any((e) => e.joinCode == 'ISTE-9842'), isTrue);
    });

    test('Invalid or expired event code throws clear exception', () async {
      expect(
        () => eventRepo.joinEventByCode('NON_EXISTENT_CODE',
            userId: 'user_current'),
        throwsA(isA<Exception>()),
      );
    });

    test('Club Head nomination and campus admin approval flow', () async {
      const applicantUser = 'user_gautham';
      const circleId = 'circle_iste_tkmce';

      // 1. Initially user is not a club head
      final initialIsHead =
          await eventRepo.isUserClubHead(circleId, applicantUser);
      expect(initialIsHead, isFalse);

      // 2. Student submits nomination to be Club Head
      final req = await eventRepo.requestClubHeadRole(
        circleId: circleId,
        circleName: 'ISTE TKMCE',
        userId: applicantUser,
        userName: 'Gautham S.',
        userDept: 'Mechanical Engineering',
        reason: 'Elected as student secretary for academic year 2026-27',
      );
      expect(req.status, equals('pending'));

      // 3. Admin views pending requests
      final pending = await eventRepo.getPendingClubHeadRequests();
      expect(pending.any((r) => r.id == req.id), isTrue);

      // 4. Admin approves the nomination
      await eventRepo.approveClubHeadRequest(req.id, true);

      // 5. User is now elevated to Club Head for ISTE TKMCE
      final afterApproveIsHead =
          await eventRepo.isUserClubHead(circleId, applicantUser);
      expect(afterApproveIsHead, isTrue);

      // 6. Newly approved Club Head logs a new event and gets a unique code
      final newEvent = await eventRepo.createEvent(
        circleId: circleId,
        circleName: 'ISTE TKMCE',
        title: 'ISTE National Tech Symposium',
        description: 'Flagship annual technical festival',
        venue: 'Main Auditorium, TKMCE',
        startTime: DateTime.now().add(const Duration(days: 10)),
        endTime: DateTime.now().add(const Duration(days: 10, hours: 8)),
        createdBy: applicantUser,
      );

      expect(newEvent.joinCode, startsWith('ISTE-'));
      expect(newEvent.isAttending, isTrue);

      // Another student joins using newly generated code
      final joined = await eventRepo.joinEventByCode(newEvent.joinCode,
          userId: 'user_devika');
      expect(joined.title, equals('ISTE National Tech Symposium'));
    });
  });
}
