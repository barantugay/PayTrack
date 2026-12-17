import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/database_provider.dart';
import '../../data/models/group.dart';
import '../../data/models/payment_record.dart';
import '../../data/models/subscription.dart';
import '../../data/remote/drift_sync_local_store.dart';
import '../../data/remote/remote_sync_gateway.dart';
import '../../data/remote/reminder_notification_service.dart';
import '../../data/remote/sync_local_store.dart';
import '../../data/remote/sync_service.dart';
import '../../data/remote/synced_group_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/share_calculator.dart';
import '../auth/auth_providers.dart';
import '../settings/settings_providers.dart';
import '../subscriptions/subscription_providers.dart';

// Oturum Durumu
final currentUserIdProvider = Provider<String>((ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  return uid ?? 'local-user';
});

final currentUserNameProvider = Provider<String>((ref) {
  final name = ref.watch(
    authStateProvider.select((auth) => auth.value?.displayName),
  );
  return (name != null && name.isNotEmpty) ? name : 'You';
});

final paymentPeriodProvider = Provider<String>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == 'local-user') {
    return FakeGroupRepository.seedPeriod;
  }
  return formatYearMonth(DateTime.now());
});

//Bildirim sağlar bu da
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return FlutterLocalNotificationService();
});

final syncLocalStoreProvider = Provider<SyncLocalStore>((ref) {
  // Kalıcı SQLite (Drift) deposu. Testlerde InMemorySyncLocalStore kullanılabilir.
  final store = DriftSyncLocalStore(ref.watch(appDatabaseProvider));
  ref.onDispose(store.dispose);
  return store;
});

final networkStatusProvider = Provider<NetworkStatusProvider>((ref) {
  return ConnectivityPlusNetworkStatus();
});

final remoteSyncGatewayProvider = Provider<RemoteSyncGateway>((ref) {
  return FirestoreSyncGateway();
});

final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    local: ref.watch(syncLocalStoreProvider),
    remote: ref.watch(remoteSyncGatewayProvider),
    network: ref.watch(networkStatusProvider),
  );
  if (!ref.read(cloudSyncEnabledProvider)) service.pause();
  ref.onDispose(service.dispose);
  return service;
});

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final userName = ref.watch(currentUserNameProvider);
  final notificationService = ref.watch(notificationServiceProvider);

  if (userId == 'local-user') {
    return FakeGroupRepository(
      currentUserId: userId,
      currentUserName: userName,
      notificationService: notificationService,
    );
  }

  final syncService = ref.watch(syncServiceProvider);
  syncService.startForUser(userId);

  return SyncedGroupRepository(
    currentUserId: userId,
    currentUserName: userName,
    local: ref.watch(syncLocalStoreProvider),
    remote: ref.watch(remoteSyncGatewayProvider),
    syncService: syncService,
    network: ref.watch(networkStatusProvider),
    notificationService: notificationService,
  );
});

final groupsProvider = StreamProvider<List<Group>>((ref) {
  return ref.watch(groupRepositoryProvider).watchGroups();
});

//Grupları listelemek için
final groupProvider = Provider.family<AsyncValue<Group?>, String>((
  ref,
  groupId,
) {
  return ref
      .watch(groupsProvider)
      .whenData((groups) => groups.where((g) => g.id == groupId).firstOrNull);
});

final groupPaymentsProvider =
    StreamProvider.family<List<PaymentRecord>, String>((ref, groupId) {
      final repository = ref.watch(groupRepositoryProvider);
      final period = ref.watch(paymentPeriodProvider);
      return repository.watchPayments(groupId, period);
    });

final myShareProvider = Provider.family<double?, String>((ref, groupId) {
  final myId = ref.watch(currentUserIdProvider);
  final payments = ref.watch(groupPaymentsProvider(groupId)).value ?? const [];
  return payments
      .where((p) => p.memberId == myId)
      .map((p) => p.shareAmount)
      .firstOrNull;
});

final memberNamesProvider = FutureProvider.family<Map<String, String>, String>((
  ref,
  groupId,
) async {
  final repository = ref.watch(groupRepositoryProvider);
  final group = ref.watch(groupProvider(groupId)).value;
  if (group == null) return {};
  return repository.getMemberNames(group.memberIds);
});

// Paylasimli aboneligin adi (yerel veritabanindaki gercek abonelikten).
final subscriptionNameProvider = Provider.family<String, String>((
  ref,
  subscriptionId,
) {
  final subscriptions =
      ref.watch(subscriptionsProvider).value ?? const <Subscription>[];
  for (final subscription in subscriptions) {
    if (subscription.id == subscriptionId) return subscription.name;
  }
  return 'Shared subscription';
});

class GroupViewModel extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() => null;

  Future<Group?> createGroup(String name, List<String> memberEmails) async {
    state = const AsyncLoading();
    try {
      final group = await ref
          .read(groupRepositoryProvider)
          .create(name, memberEmails);
      state = const AsyncData(null);
      return group;
    } on GroupException catch (e, st) {
      state = AsyncError(e.message, st);
      return null;
    } catch (_, st) {
      state = AsyncError('Could not create group. Please try again.', st);
      return null;
    }
  }

  Future<bool> markAsPaid(String paymentId) {
    return _runAction(
      () => ref.read(groupRepositoryProvider).markAsPaid(paymentId),
      fallbackMessage: 'Could not update payment status.',
    );
  }

  Future<bool> sendReminder(String paymentId) {
    return _runAction(
      () => ref.read(groupRepositoryProvider).sendReminder(paymentId),
      fallbackMessage: 'Could not send reminder.',
    );
  }

  //Gruplara pay etmek için bu fonksiyonu kullanırsın
  //diğer fonksiyon (share_calculator.dart) dosyası içinde
  Future<List<PaymentRecord>> generatePaymentRecords(
    Subscription subscription,
    Group group,
  ) async {
    state = const AsyncLoading();
    try {
      final records = await ref
          .read(groupRepositoryProvider)
          .generatePaymentRecords(subscription, group);
      state = const AsyncData(null);
      return records;
    } on GroupException catch (e, st) {
      state = AsyncError(e.message, st);
      return const [];
    } catch (_, st) {
      state = AsyncError('Could not generate payment records.', st);
      return const [];
    }
  }

  Future<bool> _runAction(
    Future<void> Function() action, {
    required String fallbackMessage,
  }) async {
    state = const AsyncLoading();
    try {
      await action();
      state = const AsyncData(null);
      return true;
    } on GroupException catch (e, st) {
      state = AsyncError(e.message, st);
      return false;
    } catch (_, st) {
      state = AsyncError(fallbackMessage, st);
      return false;
    }
  }

  Future<String?> checkMemberEmail(String email) async {
    try {
      final uid = await ref
          .read(groupRepositoryProvider)
          .findUserIdByEmail(email);
      return uid != null ? null : 'User not found.';
    } on GroupException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not verify email.';
    }
  }

  void clearError() {
    if (state.hasError) {
      state = const AsyncData(null);
    }
  }
}

final groupViewModelProvider = AsyncNotifierProvider<GroupViewModel, void>(
  GroupViewModel.new,
);
