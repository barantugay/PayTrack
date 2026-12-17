import 'package:flutter_test/flutter_test.dart';
import 'package:paytrack/data/models/subscription.dart';
import 'package:paytrack/data/repositories/subscription_calculator.dart';

void main() {
  group('monthlyEquivalent', () {
    test('aylık tutar olduğu gibi kalır', () {
      expect(monthlyEquivalent(100, BillingCycle.monthly), 100);
    });

    test('yıllık tutar 12 aya bölünür', () {
      expect(monthlyEquivalent(1200, BillingCycle.yearly), 100);
    });

    test('haftalık tutar 52/12 ile çarpılır', () {
      expect(monthlyEquivalent(12, BillingCycle.weekly), closeTo(52, 1e-9));
    });

    test('sıfır tutar sıfır kalır', () {
      for (final cycle in BillingCycle.values) {
        expect(monthlyEquivalent(0, cycle), 0);
      }
    });
  });
}
