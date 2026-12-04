import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/group.dart';
import '../../data/models/payment_record.dart';
import '../../data/repositories/group_repository.dart';
import '../auth/auth_providers.dart';

final currentUserIdProvider = Provider<String>((ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  return uid ?? 'local-user';
});

final paymentPeriodProvider = Provider<String>((ref) {
  return FakeGroupRepository.seedPeriod;
});

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  return FakeGroupRepository(currentUserId: ref.watch(currentUserIdProvider));
});

final groupsProvider = StreamProvider<List<Group>>((ref) {
  return ref.watch(groupRepositoryProvider).watchGroups();
});

final groupProvider = FutureProvider.family<Group?, String>((ref, groupId) {
  return ref.watch(groupRepositoryProvider).getById(groupId);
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

final memberNamesProvider =
    FutureProvider.family<Map<String, String>, String>((ref, groupId) async {
  final repository = ref.watch(groupRepositoryProvider);
  final group = await repository.getById(groupId);
  if (group == null) return {};
  return repository.getMemberNames(group.memberIds);
});

// Kisi 1'in SubscriptionRepository'si hazir olana kadar gecici sahte adlar.
final subscriptionNameProvider =
    Provider.family<String, String>((ref, subscriptionId) {
  const names = {
    'sub-g-flatmates': 'Netflix Premium',
    'sub-g-family': 'Spotify Family',
    'sub-g-study': 'Notion Team',
  };
  return names[subscriptionId] ?? 'Shared subscription';
});

class GroupViewModel extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() => null;

  Future<Group?> createGroup(String name, List<String> memberEmails) async {
    state = const AsyncLoading();
    try {
      final group =
          await ref.read(groupRepositoryProvider).create(name, memberEmails);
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

  Future<bool> userExists(String email) async {
    final uid =
        await ref.read(groupRepositoryProvider).findUserIdByEmail(email);
    return uid != null;
  }

  void clearError() {
    if (state.hasError) {
      state = const AsyncData(null);
    }
  }
}

final groupViewModelProvider =
    AsyncNotifierProvider<GroupViewModel, void>(GroupViewModel.new);
