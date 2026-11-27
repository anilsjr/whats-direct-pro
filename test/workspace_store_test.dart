import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_direct_pro/utils/workspace_store.dart';

void main() {
  group('MessageTemplate', () {
    test('detects personalization and applies placeholders', () {
      const tpl = MessageTemplate(
        id: 't1',
        title: 'Meeting',
        body: 'Hi {name}, see you on {date} at {time}.',
      );
      expect(tpl.isPersonalized, isTrue);

      final result = tpl.apply(
        name: 'Amit',
        now: DateTime(2026, 11, 27, 14, 5),
      );
      expect(result, 'Hi Amit, see you on 2026-11-27 at 2:05 PM.');
    });

    test('falls back to "there" when name is empty', () {
      const tpl = MessageTemplate(
        id: 't2',
        title: 'Greeting',
        body: 'Hello {name}!',
      );
      expect(tpl.apply(), 'Hello there!');
    });
  });

  group('FollowUpReminder', () {
    test('computes due and upcoming status accurately', () {
      final past = DateTime.now()
          .subtract(const Duration(minutes: 10))
          .millisecondsSinceEpoch;
      final future = DateTime.now()
          .add(const Duration(minutes: 30))
          .millisecondsSinceEpoch;

      final due = FollowUpReminder(
        id: 'r1',
        notificationId: 2001,
        digits: '919876543210',
        isoCode: 'IN',
        scheduledAtMs: past,
      );
      expect(due.isDue, isTrue);
      expect(due.isUpcoming, isFalse);
      expect(due.copyWith(completed: true).isDue, isFalse);

      final upcoming = FollowUpReminder(
        id: 'r2',
        notificationId: 2002,
        digits: '919876543210',
        isoCode: 'IN',
        scheduledAtMs: future,
      );
      expect(upcoming.isUpcoming, isTrue);
      expect(upcoming.isDue, isFalse);
    });
  });

  group('BulkContact', () {
    test('formats initials and displayName', () {
      const named = BulkContact(
        id: 'c1',
        name: 'Amit Tiwari',
        digits: '919876543210',
        isoCode: 'IN',
      );
      expect(named.initials, 'AT');
      expect(named.displayName, 'Amit Tiwari');

      const unnamed = BulkContact(
        id: 'c2',
        digits: '919876543210',
        isoCode: 'IN',
      );
      expect(unnamed.initials, '#');
      expect(unnamed.displayName, '+919876543210');
    });
  });
}
