import 'package:flutter_test/flutter_test.dart';
import 'package:paytrack/data/models/subscription.dart';
import 'package:paytrack/features/subscriptions/subscription_ui_helpers.dart';

void main() {
  group('upcomingRenewal', () {
    test('gelecekteki tarih değişmeden döner', () {
      final result = upcomingRenewal(
        DateTime(2026, 5, 20),
        BillingCycle.monthly,
        now: DateTime(2026, 1, 1),
      );
      expect(result, DateTime(2026, 5, 20));
    });

    test('bugünkü tarih aynen döner', () {
      final result = upcomingRenewal(
        DateTime(2026, 1, 10),
        BillingCycle.monthly,
        now: DateTime(2026, 1, 10, 18),
      );
      expect(result, DateTime(2026, 1, 10));
    });

    test('aylık: geçmiş tarih bir sonraki aya atlar', () {
      final result = upcomingRenewal(
        DateTime(2026, 1, 5),
        BillingCycle.monthly,
        now: DateTime(2026, 3, 20),
      );
      expect(result, DateTime(2026, 4, 5));
    });

    test('aylık: 31 Ocak şubatta ayın son gününe düşer', () {
      final result = upcomingRenewal(
        DateTime(2026, 1, 31),
        BillingCycle.monthly,
        now: DateTime(2026, 2, 10),
      );
      expect(result, DateTime(2026, 2, 28));
    });

    test('aylık: 31 Ocak mart ayında tekrar 31 olur', () {
      final result = upcomingRenewal(
        DateTime(2026, 1, 31),
        BillingCycle.monthly,
        now: DateTime(2026, 3, 10),
      );
      expect(result, DateTime(2026, 3, 31));
    });

    test('yıllık: geçmiş tarih bir sonraki yıla atlar', () {
      final result = upcomingRenewal(
        DateTime(2024, 3, 15),
        BillingCycle.yearly,
        now: DateTime(2026, 1, 1),
      );
      expect(result, DateTime(2026, 3, 15));
    });

    test('yıllık: 29 Şubat artık olmayan yılda 28 Şubat olur', () {
      final result = upcomingRenewal(
        DateTime(2024, 2, 29),
        BillingCycle.yearly,
        now: DateTime(2025, 3, 1),
      );
      expect(result, DateTime(2026, 2, 28));
    });

    test('haftalık: 7 günlük adımlarla ilerler', () {
      final result = upcomingRenewal(
        DateTime(2026, 1, 1),
        BillingCycle.weekly,
        now: DateTime(2026, 1, 10),
      );
      expect(result, DateTime(2026, 1, 15));
    });
  });

  group('daysUntil / renewalText', () {
    test('gün farkını saatten bağımsız hesaplar', () {
      expect(
        daysUntil(DateTime(2026, 1, 4), now: DateTime(2026, 1, 1, 23, 30)),
        3,
      );
    });

    test('bugün için 0 döner', () {
      expect(
        daysUntil(DateTime(2026, 1, 1), now: DateTime(2026, 1, 1, 8)),
        0,
      );
    });

    test('metinler günlere göre değişir', () {
      expect(renewalText(0), 'Renews today');
      expect(renewalText(1), 'Renews tomorrow');
      expect(renewalText(5), 'Renews in 5 days');
    });
  });
}
