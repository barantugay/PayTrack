import 'package:flutter_test/flutter_test.dart';

import 'package:paytrack/data/models/payment_record.dart';
import 'package:paytrack/data/models/subscription.dart';
import 'package:paytrack/data/remote/reminder_notification_service.dart';
import 'package:paytrack/data/repositories/group_repository.dart';

class _FakeNotificationService implements NotificationService {
  final List<({int id, String title, String body})> sent = [];

  @override
  Future<void> showPaymentReminder({
    required int id,
    required String title,
    required String body,
  }) async {
    sent.add((id: id, title: title, body: body));
  }
}

void main() {
  late _FakeNotificationService notifications;
  late FakeGroupRepository repository;

  setUp(() {
    notifications = _FakeNotificationService();
    repository = FakeGroupRepository(
      currentUserId: 'owner-1',
      currentUserName: 'Baran',
      notificationService: notifications,
    );
  });

  test('create adds group with owner and resolved members', () async {
    final group = await repository.create('New Group', ['ayse@mail.com']);

    expect(group.name, 'New Group');
    expect(group.ownerId, 'owner-1');
    expect(group.memberIds, containsAll(['owner-1', 'u-ayse']));

    final fetched = await repository.getById(group.id);
    expect(fetched?.name, 'New Group');
  });

  test('create throws GroupException for unknown email', () async {
    expect(
      () => repository.create('Invalid Group', ['unknown@mail.com']),
      throwsA(isA<GroupException>()),
    );
  });

  test('generatePaymentRecords splits 199.99 among 4 and avoids duplicates',
      () async {
    final group = await repository.create(
      'Netflix Squad',
      ['ayse@mail.com', 'mert@mail.com', 'can@mail.com'],
    );
    final subscription = Subscription(
      id: 'sub-netflix',
      ownerId: 'owner-1',
      name: 'Netflix',
      price: 199.99,
      currency: 'TRY',
      billingCycle: BillingCycle.monthly,
      nextRenewalDate: DateTime(2026, 12, 1),
      category: Category.entertainment,
      type: SubType.shared,
      groupId: group.id,
      updatedAt: DateTime(2026, 11, 1),
    );

    final created = await repository.generatePaymentRecords(
      subscription,
      group,
      now: DateTime(2026, 12, 4),
    );

    expect(created.length, 4);
    expect(created.every((r) => r.period == '2026-12'), isTrue);
    expect(created.every((r) => r.status == PayStatus.pending), isTrue);

    final ownerRecord = created.firstWhere((r) => r.memberId == 'owner-1');
    expect(ownerRecord.shareAmount, 50.02);

    final duplicateRun = await repository.generatePaymentRecords(
      subscription,
      group,
      now: DateTime(2026, 12, 10),
    );
    expect(duplicateRun, isEmpty);
  });

  test('markAsPaid sets status, paidAt and blocks duplicate reminders',
      () async {
    final pendingPayments = await repository
        .watchPayments('g-flatmates', FakeGroupRepository.seedPeriod)
        .first;
    final mertPending =
        pendingPayments.firstWhere((p) => p.memberId == 'u-mert');

    await repository.sendReminder(mertPending.id);
    expect(notifications.sent.length, 1);
    expect(notifications.sent.first.title, contains('Flat mates'));

    await repository.markAsPaid(mertPending.id);

    final updatedList = await repository
        .watchPayments('g-flatmates', FakeGroupRepository.seedPeriod)
        .first;
    final mertUpdated =
        updatedList.firstWhere((p) => p.id == mertPending.id);
    expect(mertUpdated.status, PayStatus.paid);
    expect(mertUpdated.paidAt, isNotNull);

    expect(
      () => repository.sendReminder(mertPending.id),
      throwsA(isA<GroupException>()),
    );
  });
}
