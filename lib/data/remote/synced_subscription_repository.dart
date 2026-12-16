import 'package:uuid/uuid.dart';

import '../models/subscription.dart';
import '../repositories/subscription_repository.dart';
import 'sync_local_store.dart';
import 'sync_service.dart';

/// Önce yerel veritabanına yazar, internet varsa Firestore'a gönderir,
/// yoksa bekleyen değişiklik kuyruğuna alır (SyncService.writeSubscription).
class SyncedSubscriptionRepository implements SubscriptionRepository {
  final String currentUserId;
  final SyncLocalStore local;
  final SyncService syncService;
  final DateTime Function() _now;

  final _uuid = const Uuid();

  SyncedSubscriptionRepository({
    required this.currentUserId,
    required this.local,
    required this.syncService,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  @override
  Stream<List<Subscription>> watchSubscriptions() {
    return local.watchSubscriptions(currentUserId);
  }

  @override
  Future<Subscription?> getById(String id) {
    return local.getSubscription(id);
  }

  @override
  Future<Subscription> add({
    required String name,
    required double price,
    required String currency,
    required BillingCycle billingCycle,
    required DateTime nextRenewalDate,
    required Category category,
    required SubType type,
    String? groupId,
    String? logoAsset,
  }) async {
    final subscription = Subscription(
      id: _uuid.v4(),
      ownerId: currentUserId,
      name: name.trim(),
      price: price,
      currency: currency.trim().toUpperCase(),
      billingCycle: billingCycle,
      nextRenewalDate: nextRenewalDate,
      category: category,
      type: type,
      groupId: type == SubType.shared ? groupId : null,
      logoAsset: logoAsset,
      updatedAt: _now(),
    );
    _validate(subscription);
    await syncService.writeSubscription(subscription);
    return subscription;
  }

  @override
  Future<Subscription> update(Subscription subscription) async {
    final existing = await local.getSubscription(subscription.id);
    if (existing == null) {
      throw const SubscriptionException('Subscription not found.');
    }
    _requireOwner(existing);

    // copyWith groupId'yi null'a çekemediği için nesne doğrudan kurulur
    // (paylaşımlıdan kişiselye geçişte grup bağı temizlenmeli).
    final updated = Subscription(
      id: existing.id,
      ownerId: existing.ownerId,
      name: subscription.name.trim(),
      price: subscription.price,
      currency: subscription.currency.trim().toUpperCase(),
      billingCycle: subscription.billingCycle,
      nextRenewalDate: subscription.nextRenewalDate,
      category: subscription.category,
      type: subscription.type,
      groupId:
          subscription.type == SubType.shared ? subscription.groupId : null,
      logoAsset: subscription.logoAsset,
      isActive: subscription.isActive,
      isDeleted: false,
      updatedAt: _now(),
    );
    _validate(updated);
    await syncService.writeSubscription(updated);
    return updated;
  }

  @override
  Future<void> delete(String id) async {
    final existing = await local.getSubscription(id);
    if (existing == null) {
      throw const SubscriptionException('Subscription not found.');
    }
    _requireOwner(existing);
    await syncService.writeSubscription(
      existing.copyWith(isDeleted: true, updatedAt: _now()),
    );
  }

  void _requireOwner(Subscription subscription) {
    if (subscription.ownerId != currentUserId) {
      throw const SubscriptionException(
        'Only the owner can change this subscription.',
      );
    }
  }

  void _validate(Subscription s) {
    if (s.name.isEmpty) {
      throw const SubscriptionException('Name is required.');
    }
    if (!s.price.isFinite || s.price <= 0) {
      throw const SubscriptionException('Price must be greater than zero.');
    }
    if (s.currency.isEmpty) {
      throw const SubscriptionException('Currency is required.');
    }
    if (s.type == SubType.shared && (s.groupId == null || s.groupId!.isEmpty)) {
      throw const SubscriptionException(
        'Select a group for a shared subscription.',
      );
    }
  }
}
