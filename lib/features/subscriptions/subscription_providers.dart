import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/subscription.dart';
import '../../data/remote/synced_subscription_repository.dart';
import '../../data/repositories/subscription_repository.dart';
import '../groups/group_view_model.dart';

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final syncService = ref.watch(syncServiceProvider);
  if (userId != 'local-user') {
    // startForUser aynı kullanıcı için tekrar çağrılırsa bir şey yapmaz;
    // gruplar ekranı açılmadan da abonelik senkronu başlasın diye burada da çağrılır.
    syncService.startForUser(userId);
  }
  return SyncedSubscriptionRepository(
    currentUserId: userId,
    local: ref.watch(syncLocalStoreProvider),
    syncService: syncService,
  );
});

/// Kullanıcının görebildiği tüm abonelikler (kendi + gruplardaki paylaşımlı).
final subscriptionsProvider = StreamProvider<List<Subscription>>((ref) {
  return ref.watch(subscriptionRepositoryProvider).watchSubscriptions();
});

/// Detay / düzenleme ekranları için tek abonelik.
final subscriptionByIdProvider =
    Provider.family<AsyncValue<Subscription?>, String>((ref, id) {
  return ref.watch(subscriptionsProvider).whenData(
        (list) => list.where((s) => s.id == id).firstOrNull,
      );
});
