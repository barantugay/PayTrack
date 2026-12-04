import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:paytrack/data/models/app_user.dart';
import 'package:paytrack/data/models/group.dart';
import 'package:paytrack/data/models/payment_record.dart';
import 'package:paytrack/data/models/subscription.dart';
import 'package:paytrack/data/remote/remote_sync_gateway.dart';
import 'package:paytrack/data/remote/sync_local_store.dart';
import 'package:paytrack/data/remote/sync_service.dart';

class _FakeNetworkStatus implements NetworkStatusProvider {
  bool online;
  final _controller = StreamController<bool>.broadcast();

  _FakeNetworkStatus({required this.online});

  void setOnline(bool value) {
    online = value;
    _controller.add(value);
  }

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onOnlineChanged => _controller.stream;

  void dispose() => _controller.close();
}

class _FakeRemoteSyncGateway implements RemoteSyncGateway {
  final _usersController = StreamController<List<AppUser>>.broadcast();
  final _groupsController = StreamController<List<Group>>.broadcast();
  final _paymentsController = StreamController<List<PaymentRecord>>.broadcast();

  final List<Group> pushedGroups = [];
  final List<PaymentRecord> pushedPayments = [];

  @override
  Stream<List<AppUser>> watchUsers() => _usersController.stream;

  @override
  Stream<List<Group>> watchUserGroups(String userId) =>
      _groupsController.stream;

  @override
  Stream<List<PaymentRecord>> watchGroupPayments(String groupId) =>
      _paymentsController.stream;

  @override
  Future<void> pushGroup(Group group) async {
    pushedGroups.add(group);
  }

  @override
  Future<void> pushPaymentRecord(PaymentRecord payment) async {
    pushedPayments.add(payment);
  }

  @override
  Future<void> pushSubscription(Subscription subscription) async {}

  @override
  Future<String?> findUserIdByEmail(String email) async => null;

  @override
  Future<Map<String, String>> getUserNames(List<String> userIds) async => {};

  void dispose() {
    _usersController.close();
    _groupsController.close();
    _paymentsController.close();
  }
}

void main() {
  late InMemorySyncLocalStore local;
  late _FakeRemoteSyncGateway remote;
  late _FakeNetworkStatus network;
  late SyncService syncService;

  setUp(() {
    local = InMemorySyncLocalStore();
    remote = _FakeRemoteSyncGateway();
    network = _FakeNetworkStatus(online: false);
    syncService = SyncService(local: local, remote: remote, network: network);
  });

  tearDown(() {
    syncService.dispose();
    local.dispose();
    remote.dispose();
    network.dispose();
  });

  test('older updatedAt must not overwrite newer local group or payment',
      () async {
    final newerTime = DateTime(2026, 12, 4, 12, 0);
    final olderTime = DateTime(2026, 12, 4, 11, 0);

    final newerGroup = Group(
      id: 'g1',
      name: 'New Name',
      ownerId: 'u1',
      memberIds: ['u1'],
      updatedAt: newerTime,
    );
    await local.upsertGroup(newerGroup);

    final olderRemoteGroup = Group(
      id: 'g1',
      name: 'Stale Name',
      ownerId: 'u1',
      memberIds: ['u1'],
      updatedAt: olderTime,
    );
    final appliedGroup = await syncService.applyRemoteGroup(olderRemoteGroup);

    expect(appliedGroup, isFalse);
    expect((await local.getGroup('g1'))?.name, 'New Name');

    final newerPayment = PaymentRecord(
      id: 'p1',
      subscriptionId: 's1',
      groupId: 'g1',
      memberId: 'u1',
      period: '2026-12',
      shareAmount: 50,
      status: PayStatus.paid,
      paidAt: newerTime,
      updatedAt: newerTime,
    );
    await local.upsertPayment(newerPayment);

    final olderRemotePayment = newerPayment.copyWith(
      status: PayStatus.pending,
      updatedAt: olderTime,
    );
    final appliedPayment =
        await syncService.applyRemotePayment(olderRemotePayment);

    expect(appliedPayment, isFalse);
    expect((await local.getPayment('p1'))?.status, PayStatus.paid);
  });

  test('offline writes queue locally and flush automatically when online',
      () async {
    syncService.startForUser('u1');

    final group = Group(
      id: 'g-offline',
      name: 'Offline Group',
      ownerId: 'u1',
      memberIds: ['u1'],
      updatedAt: DateTime(2026, 12, 4, 15, 0),
    );

    await syncService.writeGroup(group);

    expect(remote.pushedGroups, isEmpty);
    expect((await local.getPendingChanges()).length, 1);
    expect((await local.getGroup('g-offline'))?.name, 'Offline Group');

    network.setOnline(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(remote.pushedGroups.length, 1);
    expect(remote.pushedGroups.first.id, 'g-offline');
    expect(await local.getPendingChanges(), isEmpty);
  });

  test('softDeleteGroup marks isDeleted instead of physical removal',
      () async {
    network.online = true;
    final group = Group(
      id: 'g-del',
      name: 'Temp Group',
      ownerId: 'u1',
      memberIds: ['u1'],
      updatedAt: DateTime(2026, 12, 4, 10, 0),
    );
    await syncService.writeGroup(group);
    await syncService.softDeleteGroup(group);

    expect(await local.getGroup('g-del'), isNull);
    expect(remote.pushedGroups.last.isDeleted, isTrue);
  });
}
