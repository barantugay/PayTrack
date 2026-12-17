import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/app_user.dart';
import '../models/group.dart';
import '../models/payment_record.dart';
import '../models/pending_change.dart';
import '../models/subscription.dart';
import 'remote_sync_gateway.dart';
import 'sync_local_store.dart';

abstract class NetworkStatusProvider {
  Future<bool> isOnline();
  Stream<bool> get onOnlineChanged;
}

class ConnectivityPlusNetworkStatus implements NetworkStatusProvider {
  final Connectivity _connectivity;

  ConnectivityPlusNetworkStatus({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  @override
  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _hasConnection(results);
  }

  @override
  Stream<bool> get onOnlineChanged {
    return _connectivity.onConnectivityChanged.map(_hasConnection).distinct();
  }
}

class SyncService {
  final SyncLocalStore local;
  final RemoteSyncGateway remote;
  final NetworkStatusProvider network;
  final _uuid = const Uuid();

  StreamSubscription<bool>? _networkSub;
  StreamSubscription<List<Group>>? _groupsSub;
  StreamSubscription<List<AppUser>>? _usersSub;
  final Map<String, StreamSubscription<List<PaymentRecord>>> _paymentSubs = {};
  StreamSubscription<List<Subscription>>? _ownedSubscriptionsSub;
  final Map<String, StreamSubscription<List<Subscription>>>
      _groupSubscriptionSubs = {};

  bool _isFlushing = false;
  bool _paused = false;
  String? _activeUserId;
  bool _usersLoaded = false;
  Set<String> _knownUserIds = {};

  SyncService({
    required this.local,
    required this.remote,
    required this.network,
  });

  /// Bulut senkronunu duraklatır: dinleyiciler durur, yazmalar kuyruğa girer.
  void pause() {
    _paused = true;
    _stopSyncListeners();
  }

  /// Duraklatılmış senkronu yeniden başlatır ve bekleyen değişiklikleri gönderir.
  void resume(String userId) {
    _paused = false;
    startForUser(userId);
    flushPendingChanges();
  }

  void startForUser(String userId) {
    if (_paused) return;
    if (_activeUserId == userId) return;
    _stopSyncListeners();
    _activeUserId = userId;

    _networkSub = network.onOnlineChanged.listen((online) {
      if (online) {
        flushPendingChanges();
      }
    });

    _usersSub = remote.watchUsers().listen(
      (users) async {
        _knownUserIds = users.map((u) => u.uid).toSet();
        _usersLoaded = true;
        await local.cacheUserProfiles(users);
        await _pruneUndefinedMembers(userId);
      },
      onError: (Object e) {
        debugPrint('Users snapshot error: $e');
      },
    );

    _ownedSubscriptionsSub = remote.watchOwnedSubscriptions(userId).listen(
      (subscriptions) async {
        for (final subscription in subscriptions) {
          await applyRemoteSubscription(subscription);
        }
      },
      onError: (Object e) {
        debugPrint('Subscriptions snapshot error: $e');
      },
    );

    _groupsSub = remote.watchUserGroups(userId).listen(
      (groups) async {
        final activeGroupIds = <String>{};
        for (final group in groups) {
          final cleaned = await _removeUndefinedMembersIfReady(group, userId);
          await applyRemoteGroup(cleaned);
          if (!cleaned.isDeleted) {
            activeGroupIds.add(cleaned.id);
          }
        }
        _syncPaymentListeners(activeGroupIds);
        _syncGroupSubscriptionListeners(activeGroupIds);
      },
      onError: (Object e) {
        debugPrint('Groups snapshot error: $e');
      },
    );

    unawaited(_flushIfOnline());
  }

  Future<void> _flushIfOnline() async {
    if (await network.isOnline()) {
      await flushPendingChanges();
    }
  }

  void _syncPaymentListeners(Set<String> groupIds) {
    final removed = _paymentSubs.keys
        .where((id) => !groupIds.contains(id))
        .toList();
    for (final id in removed) {
      _paymentSubs.remove(id)?.cancel();
    }

    for (final groupId in groupIds) {
      if (_paymentSubs.containsKey(groupId)) continue;
      _paymentSubs[groupId] = remote.watchGroupPayments(groupId).listen(
        (records) async {
          for (final record in records) {
            await applyRemotePayment(record);
          }
        },
        onError: (Object e) {
          debugPrint('Payments snapshot error ($groupId): $e');
        },
      );
    }
  }

  void _syncGroupSubscriptionListeners(Set<String> groupIds) {
    final removed = _groupSubscriptionSubs.keys
        .where((id) => !groupIds.contains(id))
        .toList();
    for (final id in removed) {
      _groupSubscriptionSubs.remove(id)?.cancel();
    }

    for (final groupId in groupIds) {
      if (_groupSubscriptionSubs.containsKey(groupId)) continue;
      _groupSubscriptionSubs[groupId] =
          remote.watchGroupSubscriptions(groupId).listen(
        (subscriptions) async {
          for (final subscription in subscriptions) {
            await applyRemoteSubscription(subscription);
          }
        },
        onError: (Object e) {
          debugPrint('Group subscriptions snapshot error ($groupId): $e');
        },
      );
    }
  }

  Future<bool> applyRemoteSubscription(Subscription remoteSubscription) {
    return local.upsertSubscription(remoteSubscription);
  }

  Future<bool> applyRemoteGroup(Group remoteGroup) {
    return local.upsertGroup(remoteGroup);
  }

  Future<bool> applyRemotePayment(PaymentRecord remotePayment) {
    return local.upsertPayment(remotePayment);
  }

  Future<void> writeGroup(Group group) async {
    await local.upsertGroup(group);
    await _pushOrQueue(
      entityType: SyncEntityType.group,
      entityId: group.id,
      operation: group.isDeleted ? SyncOperation.delete : SyncOperation.upsert,
      payload: group.toMap(),
      updatedAt: group.updatedAt,
      pushRemote: () => remote.pushGroup(group),
    );
  }

  Future<void> writePaymentRecord(PaymentRecord payment) async {
    await local.upsertPayment(payment);
    await _pushOrQueue(
      entityType: SyncEntityType.paymentRecord,
      entityId: payment.id,
      operation:
          payment.isDeleted ? SyncOperation.delete : SyncOperation.upsert,
      payload: payment.toMap(),
      updatedAt: payment.updatedAt,
      pushRemote: () => remote.pushPaymentRecord(payment),
    );
  }

  Future<void> writeSubscription(Subscription subscription) async {
    await local.upsertSubscription(subscription);
    await _pushOrQueue(
      entityType: SyncEntityType.subscription,
      entityId: subscription.id,
      operation:
          subscription.isDeleted ? SyncOperation.delete : SyncOperation.upsert,
      payload: subscription.toMap(),
      updatedAt: subscription.updatedAt,
      pushRemote: () => remote.pushSubscription(subscription),
    );
  }

  Future<void> softDeleteSubscription(Subscription subscription) {
    return writeSubscription(
      subscription.copyWith(isDeleted: true, updatedAt: DateTime.now()),
    );
  }

  Future<void> softDeleteGroup(Group group) {
    return writeGroup(
      group.copyWith(isDeleted: true, updatedAt: DateTime.now()),
    );
  }

  Future<void> softDeletePaymentRecord(PaymentRecord payment) {
    return writePaymentRecord(
      payment.copyWith(isDeleted: true, updatedAt: DateTime.now()),
    );
  }

  Future<void> _pushOrQueue({
    required SyncEntityType entityType,
    required String entityId,
    required SyncOperation operation,
    required Map<String, dynamic> payload,
    required DateTime updatedAt,
    required Future<void> Function() pushRemote,
  }) async {
    if (!_paused && await network.isOnline()) {
      try {
        await pushRemote();
        return;
      } catch (e) {
        debugPrint('Remote push failed, queuing change ($entityId): $e');
      }
    }

    await local.enqueueChange(
      PendingChange(
        id: _uuid.v4(),
        entityType: entityType,
        entityId: entityId,
        operation: operation,
        payload: payload,
        updatedAt: updatedAt,
      ),
    );
  }

  Future<int> flushPendingChanges() async {
    if (_isFlushing || _paused) return 0;
    if (!await network.isOnline()) return 0;

    _isFlushing = true;
    var flushedCount = 0;
    try {
      final changes = await local.getPendingChanges();
      for (final change in changes) {
        try {
          await _pushPendingChange(change);
          await local.removePendingChange(change.id);
          flushedCount++;
        } catch (e) {
          debugPrint('Flush stopped at ${change.id}: $e');
          break;
        }
      }
    } finally {
      _isFlushing = false;
    }
    return flushedCount;
  }

  Future<void> _pushPendingChange(PendingChange change) {
    switch (change.entityType) {
      case SyncEntityType.group:
        return remote.pushGroup(Group.fromMap(change.payload));
      case SyncEntityType.paymentRecord:
        return remote.pushPaymentRecord(PaymentRecord.fromMap(change.payload));
      case SyncEntityType.subscription:
        return remote.pushSubscription(Subscription.fromMap(change.payload));
    }
  }

  Future<void> _pruneUndefinedMembers(String userId) async {
    final currentGroups = await local.watchGroups(userId).first;
    for (final group in currentGroups) {
      await _removeUndefinedMembersIfReady(group, userId);
    }
  }

  Future<Group> _removeUndefinedMembersIfReady(
    Group group,
    String userId,
  ) async {
    if (!_usersLoaded || group.isDeleted || group.ownerId != userId) {
      return group;
    }

    final validMembers = group.memberIds
        .where((id) => id == group.ownerId || _knownUserIds.contains(id))
        .toList();
    if (validMembers.length == group.memberIds.length) {
      return group;
    }

    final cleaned = group.copyWith(
      memberIds: validMembers,
      updatedAt: DateTime.now(),
    );
    await writeGroup(cleaned);
    return cleaned;
  }

  void _stopSyncListeners() {
    _networkSub?.cancel();
    _networkSub = null;
    _usersSub?.cancel();
    _usersSub = null;
    _groupsSub?.cancel();
    _groupsSub = null;
    for (final sub in _paymentSubs.values) {
      sub.cancel();
    }
    _paymentSubs.clear();
    _ownedSubscriptionsSub?.cancel();
    _ownedSubscriptionsSub = null;
    for (final sub in _groupSubscriptionSubs.values) {
      sub.cancel();
    }
    _groupSubscriptionSubs.clear();
    _activeUserId = null;
    _usersLoaded = false;
    _knownUserIds = {};
  }

  void dispose() {
    _stopSyncListeners();
  }
}
