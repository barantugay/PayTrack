import '../models/subscription.dart';

class SubscriptionException implements Exception {
  final String message;

  const SubscriptionException(this.message);

  @override
  String toString() => message;
}

abstract class SubscriptionRepository {
  /// Kullanıcının görebildiği abonelikler (yenileme tarihine göre sıralı).
  Stream<List<Subscription>> watchSubscriptions();

  Future<Subscription?> getById(String id);

  /// Yeni abonelik oluşturur. id, ownerId ve updatedAt repository tarafından
  /// atanır. Doğrulama hatasında [SubscriptionException] fırlatır.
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
  });

  /// Aboneliği günceller. Yalnızca sahibi güncelleyebilir.
  Future<Subscription> update(Subscription subscription);

  /// Aboneliği siler (soft delete: isDeleted = true, sync için kayıt kalır).
  /// Yalnızca sahibi silebilir.
  Future<void> delete(String id);
}
