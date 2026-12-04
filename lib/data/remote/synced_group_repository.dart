import 'package:uuid/uuid.dart';

import '../models/app_user.dart';
import '../models/group.dart';
import '../models/payment_record.dart';
import '../models/subscription.dart';
import '../repositories/group_repository.dart';
import '../repositories/share_calculator.dart';
import 'remote_sync_gateway.dart';
import 'reminder_notification_service.dart';
import 'sync_local_store.dart';
import 'sync_service.dart';

class SyncedGroupRepository implements GroupRepository {
  final String currentUserId;
  final String currentUserName;
  final SyncLocalStore local;
  final RemoteSyncGateway remote;
  final SyncService syncService;
  final NetworkStatusProvider network;
  final NotificationService? notificationService;

  final _uuid = const Uuid();

  SyncedGroupRepository({
    required this.currentUserId,
    required this.currentUserName,
    required this.local,
    required this.remote,
    required this.syncService,
    required this.network,
    this.notificationService,
  });

  @override
  Stream<List<Group>> watchGroups() {
    return local.watchGroups(currentUserId);
  }

  @override
  Future<Group?> getById(String id) {
    return local.getGroup(id);
  }

  @override
  Future<Group> create(String name, List<String> memberEmails) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const GroupException('Group name is required.');
    }

    final memberIds = <String>{currentUserId};
    for (final email in memberEmails) {
      final uid = await findUserIdByEmail(email);
      if (uid == null) {
        throw GroupException('User not found: ${email.trim()}');
      }
      memberIds.add(uid);
    }

    final group = Group(
      id: _uuid.v4(),
      name: trimmedName,
      ownerId: currentUserId,
      memberIds: memberIds.toList(),
      updatedAt: DateTime.now(),
    );

    await syncService.writeGroup(group);
    return group;
  }

  @override
  Stream<List<PaymentRecord>> watchPayments(String groupId, String period) {
    return local.watchPayments(groupId, period);
  }

  @override
  Future<List<PaymentRecord>> generatePaymentRecords(
    Subscription subscription,
    Group group, {
    DateTime? now,
  }) async {
    if (group.memberIds.isEmpty) {
      throw const GroupException('Group has no members.');
    }

    final timestamp = now ?? DateTime.now();
    final period = formatYearMonth(timestamp);
    final existing = await local.watchPayments(group.id, period).first;
    final shares = calculateShares(
      totalPrice: subscription.price,
      memberIds: group.memberIds,
      ownerId: group.ownerId,
    );

    final created = <PaymentRecord>[];
    for (final entry in shares.entries) {
      final alreadyExists = existing.any(
        (p) =>
            !p.isDeleted &&
            p.subscriptionId == subscription.id &&
            p.memberId == entry.key,
      );
      if (alreadyExists) continue;

      final record = PaymentRecord(
        id: _uuid.v4(),
        subscriptionId: subscription.id,
        groupId: group.id,
        memberId: entry.key,
        period: period,
        shareAmount: entry.value,
        status: PayStatus.pending,
        updatedAt: timestamp,
      );
      await syncService.writePaymentRecord(record);
      created.add(record);
    }
    return created;
  }

  @override
  Future<void> markAsPaid(String paymentId) async {
    final existing = await local.getPayment(paymentId);
    if (existing == null) {
      throw const GroupException('Payment record not found.');
    }

    final now = DateTime.now();
    final updated = existing.copyWith(
      status: PayStatus.paid,
      paidAt: now,
      updatedAt: now,
    );
    await syncService.writePaymentRecord(updated);
  }

  @override
  Future<void> sendReminder(String paymentId) async {
    final record = await local.getPayment(paymentId);
    if (record == null) {
      throw const GroupException('Payment record not found.');
    }
    if (record.status == PayStatus.paid) {
      throw const GroupException('This payment is already marked as paid.');
    }

    final group = await getById(record.groupId);
    final names = await getMemberNames([record.memberId]);
    final memberName = names[record.memberId] ?? 'Member';
    final groupName = group?.name ?? 'PayTrack';
    final amountText = record.shareAmount.toStringAsFixed(2);

    await notificationService?.showPaymentReminder(
      id: record.id.hashCode & 0x7FFFFFFF,
      title: 'Payment reminder · $groupName',
      body: '$memberName owes ₺$amountText for ${record.period}.',
    );
  }

  @override
  Future<String?> findUserIdByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    final cachedUid = await local.findCachedUserIdByEmail(normalized);
    if (cachedUid != null) {
      return cachedUid;
    }

    if (!await network.isOnline()) {
      throw const GroupException(
        'Offline: user is not in local cache yet.',
      );
    }
    try {
      final uid = await remote.findUserIdByEmail(normalized);
      if (uid != null) {
        final names = await remote.getUserNames([uid]);
        final displayName = names[uid] ?? normalized;
        await local.cacheUserProfiles([
          AppUser(uid: uid, email: normalized, displayName: displayName),
        ]);
      }
      return uid;
    } catch (_) {
      throw const GroupException('Could not verify email. Check connection.');
    }
  }

  @override
  Future<Map<String, String>> getMemberNames(List<String> memberIds) async {
    final cached = await local.getCachedUserNames(memberIds);
    final result = <String, String>{
      ...cached,
      currentUserId: currentUserName,
    };

    final missing = memberIds
        .where((id) => !result.containsKey(id))
        .toList();
    if (missing.isNotEmpty && await network.isOnline()) {
      try {
        final fetched = await remote.getUserNames(missing);
        if (fetched.isNotEmpty) {
          await local.cacheUserNames(fetched);
          result.addAll(fetched);
        }
      } catch (_) {
        // Offline durumda yereldeki mevcut isimlerle devam et.
      }
    }

    return {
      for (final id in memberIds) id: result[id] ?? id,
    };
  }
}
