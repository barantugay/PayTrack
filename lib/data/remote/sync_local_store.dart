import 'dart:async';

import '../models/app_user.dart';
import '../models/group.dart';
import '../models/payment_record.dart';
import '../models/pending_change.dart';
import '../models/subscription.dart';

bool shouldApplyIncoming(
  DateTime? existingUpdatedAt,
  DateTime incomingUpdatedAt,
) {
  if (existingUpdatedAt == null) return true;
  return incomingUpdatedAt.isAfter(existingUpdatedAt);
}

abstract class SyncLocalStore {
  Stream<List<Group>> watchGroups(String userId);
  Future<Group?> getGroup(String id);
  Future<bool> upsertGroup(Group group);

  Stream<List<PaymentRecord>> watchPayments(String groupId, String period);
  Future<PaymentRecord?> getPayment(String id);
  Future<bool> upsertPayment(PaymentRecord payment);

  /// Kullanıcının görebildiği abonelikler: kendi oluşturdukları ve üyesi
  /// olduğu gruplardaki paylaşımlı olanlar. Silinenler (isDeleted) dönmez.
  Stream<List<Subscription>> watchSubscriptions(String userId);
  Future<Subscription?> getSubscription(String id);
  Future<bool> upsertSubscription(Subscription subscription);

  Future<void> enqueueChange(PendingChange change);
  Future<List<PendingChange>> getPendingChanges();
  Future<void> removePendingChange(String changeId);

  Future<void> cacheUserProfiles(List<AppUser> users);
  Future<String?> findCachedUserIdByEmail(String email);
  Future<void> cacheUserNames(Map<String, String> names);
  Future<Map<String, String>> getCachedUserNames(List<String> userIds);

  void dispose();
}

/// arayüz arkasında bellek içinde depo olarak çalışır.
class InMemorySyncLocalStore implements SyncLocalStore {
  final _changes = StreamController<void>.broadcast();
  final Map<String, Group> _groups = {};
  final Map<String, PaymentRecord> _payments = {};
  final Map<String, Subscription> _subscriptions = {};
  final Map<String, PendingChange> _pending = {};
  final Map<String, String> _userNames = {};
  final Map<String, String> _uidByEmail = {};

  @override
  Stream<List<Group>> watchGroups(String userId) async* {
    yield _visibleGroups(userId);
    await for (final _ in _changes.stream) {
      yield _visibleGroups(userId);
    }
  }

  @override
  Future<Group?> getGroup(String id) async {
    final group = _groups[id];
    if (group == null || group.isDeleted) return null;
    return group;
  }

  @override
  Future<bool> upsertGroup(Group group) async {
    final existing = _groups[group.id];
    if (!shouldApplyIncoming(existing?.updatedAt, group.updatedAt)) {
      return false;
    }
    _groups[group.id] = group;
    _notify();
    return true;
  }

  @override
  Stream<List<PaymentRecord>> watchPayments(
    String groupId,
    String period,
  ) async* {
    yield _paymentsOf(groupId, period);
    await for (final _ in _changes.stream) {
      yield _paymentsOf(groupId, period);
    }
  }

  @override
  Future<PaymentRecord?> getPayment(String id) async {
    final payment = _payments[id];
    if (payment == null || payment.isDeleted) return null;
    return payment;
  }

  @override
  Future<bool> upsertPayment(PaymentRecord payment) async {
    final existing = _payments[payment.id];
    if (!shouldApplyIncoming(existing?.updatedAt, payment.updatedAt)) {
      return false;
    }
    _payments[payment.id] = payment;
    _notify();
    return true;
  }

  @override
  Stream<List<Subscription>> watchSubscriptions(String userId) async* {
    yield _visibleSubscriptions(userId);
    await for (final _ in _changes.stream) {
      yield _visibleSubscriptions(userId);
    }
  }

  @override
  Future<Subscription?> getSubscription(String id) async {
    final subscription = _subscriptions[id];
    if (subscription == null || subscription.isDeleted) return null;
    return subscription;
  }

  @override
  Future<bool> upsertSubscription(Subscription subscription) async {
    final existing = _subscriptions[subscription.id];
    if (!shouldApplyIncoming(existing?.updatedAt, subscription.updatedAt)) {
      return false;
    }
    _subscriptions[subscription.id] = subscription;
    _notify();
    return true;
  }

  @override
  Future<void> enqueueChange(PendingChange change) async {
    final key = '${change.entityType.name}:${change.entityId}';
    final existing = _pending[key];
    if (existing != null &&
        !shouldApplyIncoming(existing.updatedAt, change.updatedAt)) {
      return;
    }
    _pending[key] = change;
  }

  @override
  Future<List<PendingChange>> getPendingChanges() async {
    final items = _pending.values.toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return items;
  }

  @override
  Future<void> removePendingChange(String changeId) async {
    _pending.removeWhere((_, item) => item.id == changeId);
  }

  @override
  Future<void> cacheUserProfiles(List<AppUser> users) async {
    for (final user in users) {
      final email = user.email.trim().toLowerCase();
      if (email.isNotEmpty) {
        _uidByEmail[email] = user.uid;
      }
      if (user.displayName.isNotEmpty) {
        _userNames[user.uid] = user.displayName;
      }
    }
  }

  @override
  Future<String?> findCachedUserIdByEmail(String email) async {
    return _uidByEmail[email.trim().toLowerCase()];
  }

  @override
  Future<void> cacheUserNames(Map<String, String> names) async {
    _userNames.addAll(names);
  }

  @override
  Future<Map<String, String>> getCachedUserNames(List<String> userIds) async {
    return {
      for (final id in userIds)
        if (_userNames.containsKey(id)) id: _userNames[id]!,
    };
  }

  List<Group> _visibleGroups(String userId) {
    return List.unmodifiable(
      _groups.values.where((g) => !g.isDeleted && g.memberIds.contains(userId)),
    );
  }

  List<Subscription> _visibleSubscriptions(String userId) {
    final myGroupIds = _groups.values
        .where((g) => !g.isDeleted && g.memberIds.contains(userId))
        .map((g) => g.id)
        .toSet();
    final items = _subscriptions.values.where(
      (s) =>
          !s.isDeleted &&
          (s.ownerId == userId ||
              (s.type == SubType.shared &&
                  s.groupId != null &&
                  myGroupIds.contains(s.groupId))),
    ).toList()
      ..sort((a, b) => a.nextRenewalDate.compareTo(b.nextRenewalDate));
    return List.unmodifiable(items);
  }

  List<PaymentRecord> _paymentsOf(String groupId, String period) {
    return List.unmodifiable(
      _payments.values.where(
        (p) => p.groupId == groupId && p.period == period && !p.isDeleted,
      ),
    );
  }

  void _notify() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }

  @override
  void dispose() {
    _changes.close();
  }
}
