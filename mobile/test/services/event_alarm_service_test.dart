import 'package:flutter_test/flutter_test.dart';
import 'package:tkmingle/core/services/event_alarm_service.dart';
import 'package:tkmingle/data/models/circle_event_model.dart';

void main() {
  group('v3.0 Smart Event Alarm & Reminder Engine Tests', () {
    final fixedNow = DateTime(2026, 11, 24, 10, 0, 0); // Nov 24, 10:00 AM

    test(
        'Schedules all 3 tiers (1 day, 30m, 15m) when event is 3 days in future',
        () {
      final event = CircleEventModel(
        id: 'evt_test_future',
        circleId: 'circle_iste_tkmce',
        circleName: 'ISTE TKMCE',
        title: 'Campus Hackathon 2026',
        description: 'Flagship engineering hackathon',
        venue: 'Civil Seminar Hall',
        startTime: fixedNow.add(const Duration(days: 3)), // Nov 27, 10:00 AM
        endTime: fixedNow.add(const Duration(days: 3, hours: 4)),
        joinCode: 'ISTE-9842',
        createdBy: 'user_ananya',
      );

      final schedules = EventAlarmService.calculateSchedules(
        event,
        customMinutes: 15,
        now: fixedNow,
      );

      expect(schedules.length, equals(3));

      // Tier 1: 1 Day before (Nov 26, 10:00 AM)
      expect(schedules[0].tier, equals(1));
      expect(schedules[0].isFuture, isTrue);
      expect(
          schedules[0].scheduledTime, equals(DateTime(2026, 11, 26, 10, 0, 0)));
      expect(schedules[0].title, contains('Tomorrow'));

      // Tier 2: 30 Mins before (Nov 27, 9:30 AM)
      expect(schedules[1].tier, equals(2));
      expect(schedules[1].isFuture, isTrue);
      expect(
          schedules[1].scheduledTime, equals(DateTime(2026, 11, 27, 9, 30, 0)));
      expect(schedules[1].title, contains('30 Mins Reminder'));

      // Tier 3: 15 Mins before (Nov 27, 9:45 AM)
      expect(schedules[2].tier, equals(3));
      expect(schedules[2].isFuture, isTrue);
      expect(
          schedules[2].scheduledTime, equals(DateTime(2026, 11, 27, 9, 45, 0)));
      expect(schedules[2].title, contains('15 Mins'));
    });

    test('Short notice join (20 mins before event) filters out past triggers',
        () {
      final event = CircleEventModel(
        id: 'evt_test_imminent',
        circleId: 'circle_iste_tkmce',
        circleName: 'ISTE TKMCE',
        title: 'Flash AI Demo',
        description: 'Short notice gathering',
        venue: 'APJ Hall',
        startTime:
            fixedNow.add(const Duration(minutes: 20)), // 20 mins from now
        endTime: fixedNow.add(const Duration(hours: 1)),
        joinCode: 'ISTE-2026',
        createdBy: 'user_ananya',
      );

      final schedules = EventAlarmService.calculateSchedules(
        event,
        customMinutes: 15,
        now: fixedNow,
      );

      expect(schedules.length, equals(3));
      // 1 day before is in the past
      expect(schedules[0].isFuture, isFalse);
      // 30 mins before is in the past (was 10 mins ago)
      expect(schedules[1].isFuture, isFalse);
      // 15 mins before is still in the future (5 mins from now)
      expect(schedules[2].isFuture, isTrue);
      expect(schedules[2].scheduledTime,
          equals(fixedNow.add(const Duration(minutes: 5))));
    });

    test('Custom minutes parameter adjusts Tier 3 final call reminder', () {
      final event = CircleEventModel(
        id: 'evt_test_custom',
        circleId: 'circle_iste_tkmce',
        circleName: 'ISTE TKMCE',
        title: 'Robotics Workshop',
        description: 'Hardware lab',
        venue: 'Robotics Lab',
        startTime: fixedNow.add(const Duration(hours: 2)),
        endTime: fixedNow.add(const Duration(hours: 4)),
        joinCode: 'ROBO-1234',
        createdBy: 'user_ananya',
      );

      // User chooses 45 minutes prior reminder
      final schedules = EventAlarmService.calculateSchedules(
        event,
        customMinutes: 45,
        now: fixedNow,
      );

      expect(schedules[2].scheduledTime,
          equals(event.startTime.subtract(const Duration(minutes: 45))));
      expect(schedules[2].title, contains('45 Mins'));
      expect(schedules[2].isFuture, isTrue);
    });

    test('Notification IDs are distinct and deterministic per tier', () {
      final eventA = CircleEventModel(
        id: 'event_alpha',
        circleId: 'c1',
        circleName: 'ISTE',
        title: 'A',
        description: '',
        startTime: fixedNow.add(const Duration(days: 1)),
        endTime: fixedNow.add(const Duration(days: 1, hours: 1)),
        joinCode: 'CODE-A',
        createdBy: 'u1',
      );

      final schedules = EventAlarmService.calculateSchedules(eventA);
      final id1 = schedules[0].notificationId;
      final id2 = schedules[1].notificationId;
      final id3 = schedules[2].notificationId;

      expect(id1, isNot(equals(id2)));
      expect(id2, isNot(equals(id3)));
      expect(id1 % 10, equals(1));
      expect(id2 % 10, equals(2));
      expect(id3 % 10, equals(3));
    });
  });
}
