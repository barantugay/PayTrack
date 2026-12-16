import '../models/subscription.dart';

/// Faturalama periyodundaki tutarı aylık karşılığına çevirir.
/// Yıllık: tutar / 12, haftalık: tutar * 52 / 12.
double monthlyEquivalent(double amount, BillingCycle cycle) {
  return switch (cycle) {
    BillingCycle.monthly => amount,
    BillingCycle.yearly => amount / 12,
    BillingCycle.weekly => amount * 52 / 12,
  };
}
