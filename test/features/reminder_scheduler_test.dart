import 'package:flutter_test/flutter_test.dart';
import 'package:paytrack/data/models/subscription.dart';
import 'package:paytrack/data/remote/reminder_notification_service.dart';
import 'package:paytrack/features/subscriptions/reminder_scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Scheduled {
  final int id;
  final String title;
  final String body;
  final DateTime when;

  _Scheduled(this.id, this.title, this.body, this.when);
}

class FakeNotificationService implements NotificationService {
  final List<_Scheduled> scheduled = [];
  final List<int> cancelled = [];

  @override
  Future<void> showPaymentReminder({
    required int id,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    scheduled.add(_Scheduled(id, title, body, when));
  }

  @override
  Future<void> cancelReminder(int id) async {
    cancelled.add(id);
  }
}

Subscription _sub({
  String id = 'sub-1',
  DateTime? renewal,
  bool isActive = true,
}) {
  return Subscription(
    id: id,
    ownerId: 'u1',
    name: 'Netflix',
    price: 100,
    currency: 'TRY',
    billingCycle: BillingCycle.monthly,
    nextRenewalDate: renewal ?? DateTime(2026, 1, 10),
    category: Category.entertainment,
    type: SubType.personal,
    isActive: isActive,
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  late FakeNotificationService fake;
  late SharedPreferences prefs;
  late ReminderScheduler scheduler;
  var now = DateTime(2026, 1, 1, 12);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    fake = FakeNotificationService();
    now = DateTime(2026, 1, 1, 12);
    scheduler = ReminderScheduler(fake, prefs, clock: () => now);
  });

  group('notificationId', () {
    test('aynı abonelik için her zaman aynı sayıyı verir', () {
      expect(
        ReminderScheduler.notificationId('abc', 1),
        ReminderScheduler.notificationId('abc', 1),
      );
    });

    test('dönemler ve abonelikler farklı kimlik alır', () {
      final ids = {
        for (var k = 0; k < 3; k++) ReminderScheduler.notificationId('a', k),
        for (var k = 0; k < 3; k++) ReminderScheduler.notificationId('b', k),
      };
      expect(ids.length, 6);
    });

    test('kimlik 32 bit işaretli tam sayıya sığar', () {
      final id = ReminderScheduler.notificationId('uzun-bir-abonelik-id', 3);
      expect(id, inInclusiveRange(0, 2147483647));
    });
  });

  group('sync', () {
    test('sıradaki 3 yenileme için sabah 09:00 hatırlatması kurar', () async {
      await scheduler.sync([_sub()], daysBefore: 1);

      expect(fake.scheduled.map((s) => s.when).toList(), [
        DateTime(2026, 1, 9, 9),
        DateTime(2026, 2, 9, 9),
        DateTime(2026, 3, 9, 9),
      ]);
      expect(
        fake.scheduled.map((s) => s.id).toList(),
        [for (var k = 0; k < 3; k++) ReminderScheduler.notificationId('sub-1', k)],
      );
      expect(fake.scheduled.first.title, 'Netflix renews soon');
    });

    test('hatırlatma günü 3 ise 3 gün önceye kurar', () async {
      await scheduler.sync([_sub()], daysBefore: 3);
      expect(fake.scheduled.first.when, DateTime(2026, 1, 7, 9));
    });

    test('geçmişte kalan hatırlatma atlanır', () async {
      now = DateTime(2026, 1, 9, 12); // 09:00 hatırlatması geçti
      await scheduler.sync([_sub()], daysBefore: 1);

      expect(fake.scheduled.length, 2);
      expect(fake.scheduled.first.when, DateTime(2026, 2, 9, 9));
    });

    test('pasif abonelik için bildirim kurulmaz', () async {
      await scheduler.sync([_sub(isActive: false)], daysBefore: 1);
      expect(fake.scheduled, isEmpty);
    });

    test('listeden çıkan abonelik iptal edilir', () async {
      await scheduler.sync([_sub()], daysBefore: 1);
      fake.cancelled.clear();

      await scheduler.sync(const [], daysBefore: 1);

      expect(
        fake.cancelled,
        [for (var k = 0; k < 3; k++) ReminderScheduler.notificationId('sub-1', k)],
      );
      expect(prefs.getStringList('scheduled_reminder_subscription_ids'), isEmpty);
    });
  });

  group('cancelFor / cancelAll', () {
    test('cancelFor yalnızca o aboneliğin bildirimlerini iptal eder', () async {
      await scheduler.sync([_sub(), _sub(id: 'sub-2')], daysBefore: 1);
      fake.cancelled.clear();

      await scheduler.cancelFor('sub-1');

      expect(
        fake.cancelled.toSet(),
        {for (var k = 0; k < 3; k++) ReminderScheduler.notificationId('sub-1', k)},
      );
      expect(
        prefs.getStringList('scheduled_reminder_subscription_ids'),
        ['sub-2'],
      );
    });

    test('cancelAll tüm abonelikleri iptal eder ve kaydı siler', () async {
      await scheduler.sync([_sub(), _sub(id: 'sub-2')], daysBefore: 1);
      fake.cancelled.clear();

      await scheduler.cancelAll();

      expect(fake.cancelled.length, 6);
      expect(prefs.getStringList('scheduled_reminder_subscription_ids'), isNull);
    });
  });
}
