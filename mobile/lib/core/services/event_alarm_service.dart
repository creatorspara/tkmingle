import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../data/models/circle_event_model.dart';

class EventReminderSchedule {
  final int notificationId;
  final int tier; // 1: 1 Day, 2: 30 Mins, 3: Custom/15 Mins
  final DateTime scheduledTime;
  final String title;
  final String body;
  final bool isFuture;

  EventReminderSchedule({
    required this.notificationId,
    required this.tier,
    required this.scheduledTime,
    required this.title,
    required this.body,
    required this.isFuture,
  });
}

class EventAlarmService {
  static final EventAlarmService _instance = EventAlarmService._internal();
  factory EventAlarmService() => _instance;
  EventAlarmService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String channelId = 'tkmingle_event_reminders';
  static const String channelName = 'TKMingle Campus Event Alarms';
  static const String channelDescription =
      'Smart reminders and alarms 1 day, 30m, and 15m before club events';

  /// Pure computation for scheduling times (used in both unit tests and runtime)
  static List<EventReminderSchedule> calculateSchedules(
    CircleEventModel event, {
    int customMinutes = 15,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final baseHash = (event.id.hashCode.abs() % 100000) * 10;
    final List<EventReminderSchedule> schedules = [];

    // Tier 1: 1 Day (24 hours) Before
    final oneDayBefore = event.startTime.subtract(const Duration(days: 1));
    schedules.add(
      EventReminderSchedule(
        notificationId: baseHash + 1,
        tier: 1,
        scheduledTime: oneDayBefore,
        title: '📅 Tomorrow: ${event.title}',
        body:
            '${event.circleName} event starts tomorrow at ${_formatTime(event.startTime)} (${event.venue})!',
        isFuture: oneDayBefore.isAfter(current),
      ),
    );

    // Tier 2: 30 Minutes Before
    final thirtyMinsBefore =
        event.startTime.subtract(const Duration(minutes: 30));
    schedules.add(
      EventReminderSchedule(
        notificationId: baseHash + 2,
        tier: 2,
        scheduledTime: thirtyMinsBefore,
        title: '⏰ 30 Mins Reminder: ${event.title}',
        body:
            'Starting in 30 minutes! Venue: ${event.venue}. Don\'t be late!',
        isFuture: thirtyMinsBefore.isAfter(current),
      ),
    );

    // Tier 3: Custom / 15 Minutes Before (Final Call)
    final finalCallBefore =
        event.startTime.subtract(Duration(minutes: customMinutes));
    schedules.add(
      EventReminderSchedule(
        notificationId: baseHash + 3,
        tier: 3,
        scheduledTime: finalCallBefore,
        title: '🚨 Starting in $customMinutes Mins: ${event.title}',
        body: 'Head over to ${event.venue} now! The event is beginning shortly.',
        isFuture: finalCallBefore.isAfter(current),
      ),
    );

    return schedules;
  }

  static String _formatTime(DateTime dt) {
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute $period';
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      tz.initializeTimeZones();
    } catch (_) {}

    if (Platform.isAndroid || Platform.isIOS) {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _notifications.initialize(initSettings);

      final androidImpl = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
            showBadge: true,
          ),
        );
      }
    }
  }

  /// Schedules all valid future alarms for a joined circle event
  Future<int> scheduleEventAlarms(
    CircleEventModel event, {
    int customMinutes = 15,
  }) async {
    await initialize();

    final schedules = calculateSchedules(event, customMinutes: customMinutes);
    int scheduledCount = 0;

    for (final schedule in schedules) {
      if (!schedule.isFuture) continue;

      try {
        final tzScheduledTime =
            tz.TZDateTime.from(schedule.scheduledTime, tz.local);

        await _notifications.zonedSchedule(
          schedule.notificationId,
          schedule.title,
          schedule.body,
          tzScheduledTime,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              channelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
              styleInformation: BigTextStyleInformation(''),
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: 'event_reminder:${event.id}:${schedule.tier}',
        );
        scheduledCount++;
      } catch (e) {
        debugPrint('Failed to schedule alarm tier ${schedule.tier}: $e');
      }
    }

    return scheduledCount;
  }

  /// Cancels all scheduled reminder alarms for an event
  Future<void> cancelEventAlarms(String eventId) async {
    final baseHash = (eventId.hashCode.abs() % 100000) * 10;
    await _notifications.cancel(baseHash + 1);
    await _notifications.cancel(baseHash + 2);
    await _notifications.cancel(baseHash + 3);
  }
}
