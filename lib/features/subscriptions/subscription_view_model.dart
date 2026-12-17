import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/currency_service.dart';
import '../../data/models/group.dart';
import '../../data/models/subscription.dart';
import '../../data/repositories/subscription_calculator.dart';
import '../../data/repositories/subscription_repository.dart';
import '../groups/group_view_model.dart';
import '../settings/settings_providers.dart';
import 'reminder_scheduler.dart';
import 'subscription_providers.dart';
import 'subscription_ui_helpers.dart';

enum SubscriptionFilter { all, personal, shared }

class SubscriptionFilterNotifier extends Notifier<SubscriptionFilter> {
  @override
  SubscriptionFilter build() => SubscriptionFilter.all;

  void select(SubscriptionFilter filter) => state = filter;
}

final subscriptionFilterProvider =
    NotifierProvider<SubscriptionFilterNotifier, SubscriptionFilter>(
      SubscriptionFilterNotifier.new,
    );

/// Toplamların ve istatistiklerin gösterileceği para birimi (Ayarlar'dan
/// seçilir, SharedPreferences'ta saklanır; varsayılan TRY).
class DisplayCurrencyNotifier extends Notifier<String> {
  static const key = 'display_currency';

  @override
  String build() {
    final saved = ref.read(sharedPreferencesProvider).getString(key);
    return supportedCurrencies.contains(saved) ? saved! : 'TRY';
  }

  Future<void> select(String currency) async {
    state = currency;
    await ref.read(sharedPreferencesProvider).setString(key, currency);
  }
}

final displayCurrencyProvider =
    NotifierProvider<DisplayCurrencyNotifier, String>(
      DisplayCurrencyNotifier.new,
    );

/// Canlı kurlar; API'ye ulaşılamazsa CurrencyService yedek kurları döner.
final exchangeRatesProvider = FutureProvider<RatesMap>((ref) {
  return CurrencyService().fetchRates();
});

final filteredSubscriptionsProvider =
    Provider<AsyncValue<List<Subscription>>>((ref) {
      final filter = ref.watch(subscriptionFilterProvider);
      return ref.watch(subscriptionsProvider).whenData((items) {
        switch (filter) {
          case SubscriptionFilter.all:
            return items;
          case SubscriptionFilter.personal:
            return items.where((s) => s.type == SubType.personal).toList();
          case SubscriptionFilter.shared:
            return items.where((s) => s.type == SubType.shared).toList();
        }
      });
    });

/// Kullanıcının aylık maliyeti: paylaşımlı aboneliklerde tutar grup üye
/// sayısına bölünür (eşit pay yaklaşımı), kişisel olanlarda tamamı sayılır.
double myMonthlyCost(Subscription subscription, List<Group> groups) {
  var amount = monthlyEquivalent(subscription.price, subscription.billingCycle);
  if (subscription.type == SubType.shared) {
    final group = groups
        .where((g) => g.id == subscription.groupId)
        .firstOrNull;
    if (group != null && group.memberIds.isNotEmpty) {
      amount /= group.memberIds.length;
    }
  }
  return amount;
}

/// Filtrelenmiş listenin aylık toplamı, seçili para biriminde.
final monthlyTotalProvider = Provider<double>((ref) {
  final items =
      ref.watch(filteredSubscriptionsProvider).value ?? const <Subscription>[];
  final groups = ref.watch(groupsProvider).value ?? const <Group>[];
  final rates = ref.watch(exchangeRatesProvider).value ?? const <String, double>{};
  final target = ref.watch(displayCurrencyProvider);
  final service = CurrencyService();

  var total = 0.0;
  for (final item in items) {
    if (!item.isActive) continue;
    total += service.convert(
      amount: myMonthlyCost(item, groups),
      from: item.currency,
      to: target,
      rates: rates,
    );
  }
  return total;
});

/// İstatistikler: aylık maliyetin kategoriye göre dağılımı (kullanıcının payı,
/// seçili para biriminde). Pasif abonelikler dahil edilmez.
final categorySpendingProvider = Provider<Map<Category, double>>((ref) {
  final items = ref.watch(subscriptionsProvider).value ?? const <Subscription>[];
  final groups = ref.watch(groupsProvider).value ?? const <Group>[];
  final rates = ref.watch(exchangeRatesProvider).value ?? const <String, double>{};
  final target = ref.watch(displayCurrencyProvider);
  final service = CurrencyService();

  final totals = <Category, double>{};
  for (final item in items) {
    if (!item.isActive) continue;
    final converted = service.convert(
      amount: myMonthlyCost(item, groups),
      from: item.currency,
      to: target,
      rates: rates,
    );
    totals[item.category] = (totals[item.category] ?? 0) + converted;
  }
  return totals;
});

/// Ekle / düzenle / sil işlemleri. Her metot hata mesajı döner (başarılıysa null).
class SubscriptionViewModel extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<String?> addSubscription({
    required String name,
    required double price,
    required String currency,
    required BillingCycle billingCycle,
    required DateTime nextRenewalDate,
    required Category category,
    required SubType type,
    String? groupId,
    String? logoAsset,
  }) {
    return _run(() async {
      final created = await ref
          .read(subscriptionRepositoryProvider)
          .add(
            name: name,
            price: price,
            currency: currency,
            billingCycle: billingCycle,
            nextRenewalDate: nextRenewalDate,
            category: category,
            type: type,
            groupId: groupId,
            logoAsset: logoAsset,
          );
      await _generateGroupPayments(created);
    });
  }

  Future<String?> updateSubscription(Subscription subscription) {
    return _run(() async {
      final updated = await ref
          .read(subscriptionRepositoryProvider)
          .update(subscription);
      await _generateGroupPayments(updated);
    });
  }

  Future<String?> deleteSubscription(String id) {
    return _run(() async {
      await ref.read(subscriptionRepositoryProvider).delete(id);
      await ref.read(reminderSchedulerProvider).cancelFor(id);
    });
  }

  /// Paylaşımlı abonelikte bu ayın ödeme kayıtlarını üretir (zaten varsa
  /// GroupRepository tekrar oluşturmaz). Mevcut kayıtların tutarı güncellenmez.
  Future<void> _generateGroupPayments(Subscription subscription) async {
    final groupId = subscription.groupId;
    if (subscription.type != SubType.shared || groupId == null) return;
    final groups = ref.read(groupsProvider).value ?? const <Group>[];
    final group = groups.where((g) => g.id == groupId).firstOrNull;
    if (group == null) return;
    await ref
        .read(groupViewModelProvider.notifier)
        .generatePaymentRecords(subscription, group);
  }

  Future<String?> _run(Future<void> Function() action) async {
    state = const AsyncLoading();
    try {
      await action();
      state = const AsyncData(null);
      return null;
    } on SubscriptionException catch (e) {
      state = const AsyncData(null);
      return e.message;
    } catch (_) {
      state = const AsyncData(null);
      return 'Something went wrong. Please try again.';
    }
  }
}

final subscriptionViewModelProvider =
    AsyncNotifierProvider<SubscriptionViewModel, void>(
      SubscriptionViewModel.new,
    );
