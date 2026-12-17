import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/subscription.dart';
import '../../data/remote/reminder_notification_service.dart';
import '../groups/group_view_model.dart';
import '../settings/settings_providers.dart';
import 'subscription_providers.dart';
import 'subscription_ui_helpers.dart';

/// Aboneliklerin yenileme tarihinden [daysBefore] gün önce, sabah 09:00'da
/// yerel bildirim zamanlar. Her abonelik için sıradaki [occurrences] yenileme
/// planlanır; uygulama açılmasa bile ilk birkaç dönem hatırlatılır.
class ReminderScheduler {
  static const _prefsKey = 'scheduled_reminder_subscription_ids';
  static const occurrences = 3;
  static const reminderHour = 9;

  final NotificationService _notifications;
  final SharedPreferences _prefs;
  final DateTime Function() _now;

  // Eşzamanlı çağrılar sırayla çalışsın diye zincirlenir.
  Future<void> _tail = Future<void>.value();

  ReminderScheduler(
    this._notifications,
    this._prefs, {
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  /// Bildirim kimliği: abonelik id'sinden kararlı (çalıştırmalar arası aynı)
  /// bir sayı + dönem sırası. Sonuç 32 bit işaretli tam sayıya sığar.
  static int notificationId(String subscriptionId, int occurrence) {
    var hash = 0x811c9dc5;
    for (final unit in subscriptionId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return (hash % 500000000) * 4 + occurrence;
  }

  /// Verilen aboneliklere göre tüm hatırlatmaları yeniden planlar; artık
  /// listede olmayan (silinen ya da pasif) abonelikleri iptal eder.
  Future<void> sync(
    List<Subscription> subscriptions, {
    required int daysBefore,
  }) {
    return _enqueue(() => _sync(subscriptions, daysBefore));
  }

  Future<void> cancelFor(String subscriptionId) {
    return _enqueue(() async {
      await _cancelOccurrences(subscriptionId);
      final ids = [...(_prefs.getStringList(_prefsKey) ?? const <String>[])]
        ..remove(subscriptionId);
      await _prefs.setStringList(_prefsKey, ids);
    });
  }

  /// Çıkış yapılırken: bu cihazda planlanmış tüm hatırlatmaları kaldırır.
  Future<void> cancelAll() {
    return _enqueue(() async {
      final ids = _prefs.getStringList(_prefsKey) ?? const <String>[];
      for (final id in ids) {
        await _cancelOccurrences(id);
      }
      await _prefs.remove(_prefsKey);
    });
  }

  Future<void> _enqueue(Future<void> Function() action) {
    _tail = _tail.then((_) => action()).catchError((Object error) {
      debugPrint('Reminder scheduler error: $error');
    });
    return _tail;
  }

  Future<void> _sync(List<Subscription> subscriptions, int daysBefore) async {
    final previous = _prefs.getStringList(_prefsKey) ?? const <String>[];
    final active = subscriptions
        .where((s) => s.isActive && !s.isDeleted)
        .toList();
    final activeIds = active.map((s) => s.id).toSet();

    if (active.isEmpty && previous.isEmpty) return;

    for (final id in previous) {
      if (!activeIds.contains(id)) {
        await _cancelOccurrences(id);
      }
    }

    final now = _now();
    for (final subscription in active) {
      await _cancelOccurrences(subscription.id);

      var renewal = upcomingRenewal(
        subscription.nextRenewalDate,
        subscription.billingCycle,
        now: now,
      );
      for (var k = 0; k < occurrences; k++) {
        final remindAt = DateTime(
          renewal.year,
          renewal.month,
          renewal.day - daysBefore,
          reminderHour,
        );
        if (remindAt.isAfter(now)) {
          await _notifications.scheduleReminder(
            id: notificationId(subscription.id, k),
            title: '${subscription.name} renews soon',
            body: _body(subscription, daysBefore),
            when: remindAt,
          );
        }
        // Bir sonraki yenileme: bu yenilemeden ertesi günden sonraki ilk tarih.
        renewal = upcomingRenewal(
          subscription.nextRenewalDate,
          subscription.billingCycle,
          now: DateTime(renewal.year, renewal.month, renewal.day + 1),
        );
      }
    }

    await _prefs.setStringList(_prefsKey, activeIds.toList());
  }

  Future<void> _cancelOccurrences(String subscriptionId) async {
    for (var k = 0; k < occurrences; k++) {
      await _notifications.cancelReminder(notificationId(subscriptionId, k));
    }
  }

  String _body(Subscription subscription, int daysBefore) {
    final when = daysBefore == 1 ? 'tomorrow' : 'in $daysBefore days';
    return '${formatAmount(subscription.price, subscription.currency)} '
        'will be charged $when.';
  }
}

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  return ReminderScheduler(
    ref.watch(notificationServiceProvider),
    ref.watch(sharedPreferencesProvider),
  );
});

/// Abonelikler ya da hatırlatma günü değiştikçe hatırlatmaları yeniden planlar.
/// Uygulama açıkken canlı kalması için Subscriptions ekranında izlenir.
final reminderSyncProvider = Provider<void>((ref) {
  final subscriptions = ref.watch(subscriptionsProvider).value;
  final daysBefore = ref.watch(reminderDaysProvider);
  if (subscriptions == null) return;
  unawaited(
    ref
        .read(reminderSchedulerProvider)
        .sync(subscriptions, daysBefore: daysBefore),
  );
});
