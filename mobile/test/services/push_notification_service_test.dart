import 'package:flutter_test/flutter_test.dart';
import 'package:tkmingle/core/services/push_notification_service.dart';

void main() {
  group('PushNotificationService Foreground & Deduplication Tests', () {
    test('Displays valid tea_post notification for non-author user', () {
      final seen = <String>{};
      final show = PushNotificationService.shouldDisplayForegroundBanner(
        currentUserId: 'user_alice',
        data: {
          'type': 'tea_post',
          'reference_id': 'tea-12345',
        },
        messageId: 'msg_001',
        seenMessageIds: seen,
      );

      expect(show, isTrue);
      expect(seen.contains('msg_001'), isTrue);
    });

    test('Suppresses duplicate FCM delivery with identical messageId', () {
      final seen = <String>{};

      final first = PushNotificationService.shouldDisplayForegroundBanner(
        currentUserId: 'user_alice',
        data: {'type': 'admin_notice', 'reference_id': 'v3.0'},
        messageId: 'msg_dup_1',
        seenMessageIds: seen,
      );
      final second = PushNotificationService.shouldDisplayForegroundBanner(
        currentUserId: 'user_alice',
        data: {'type': 'admin_notice', 'reference_id': 'v3.0'},
        messageId: 'msg_dup_1',
        seenMessageIds: seen,
      );

      expect(first, isTrue);
      expect(second, isFalse);
    });

    test('Suppresses notification meant for another logged-in account', () {
      final show = PushNotificationService.shouldDisplayForegroundBanner(
        currentUserId: 'user_alice',
        data: {
          'type': 'connection_request',
          'recipient_id': 'user_bob',
          'sender_id': 'user_carol',
        },
      );

      expect(show, isFalse);
    });

    test('Suppresses notification when current user is the sender', () {
      final show = PushNotificationService.shouldDisplayForegroundBanner(
        currentUserId: 'user_alice',
        data: {
          'type': 'new_message',
          'sender_id': 'user_alice',
          'conversation_id': 'conv_1',
        },
      );

      expect(show, isFalse);
    });

    test('Suppresses new_message banner when viewing that active conversation',
        () {
      final show = PushNotificationService.shouldDisplayForegroundBanner(
        currentUserId: 'user_alice',
        data: {
          'type': 'new_message',
          'sender_id': 'user_bob',
          'conversation_id': 'conv_42',
        },
        currentActiveConversationId: 'conv_42',
      );

      expect(show, isFalse);
    });
  });
}
