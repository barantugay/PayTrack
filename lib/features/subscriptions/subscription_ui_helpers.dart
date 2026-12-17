import 'package:flutter/material.dart';

import '../../data/models/subscription.dart';

const supportedCurrencies = ['TRY', 'USD', 'EUR', 'GBP'];

String currencySymbol(String code) {
  switch (code) {
    case 'TRY':
      return '₺';
    case 'USD':
      return r'$';
    case 'EUR':
      return '€';
    case 'GBP':
      return '£';
    default:
      return '$code ';
  }
}

/// 229.9 TRY -> ₺229,90 (grup ekranlarındaki formatMoney ile aynı biçim).
String formatAmount(double value, String currency) {
  final text = value.toStringAsFixed(2).replaceAll('.', ',');
  return '${currencySymbol(currency)}$text';
}

String priceToText(double price) {
  return price == price.roundToDouble()
      ? price.toStringAsFixed(0)
      : price.toString();
}

String cycleLabel(BillingCycle cycle) {
  switch (cycle) {
    case BillingCycle.monthly:
      return 'Monthly';
    case BillingCycle.yearly:
      return 'Yearly';
    case BillingCycle.weekly:
      return 'Weekly';
  }
}

String cycleSuffix(BillingCycle cycle) {
  switch (cycle) {
    case BillingCycle.monthly:
      return '/mo';
    case BillingCycle.yearly:
      return '/yr';
    case BillingCycle.weekly:
      return '/wk';
  }
}

String categoryLabel(Category category) {
  switch (category) {
    case Category.entertainment:
      return 'Entertainment';
    case Category.music:
      return 'Music';
    case Category.education:
      return 'Education';
    case Category.software:
      return 'Software';
    case Category.other:
      return 'Other';
  }
}

IconData categoryIcon(Category category) {
  switch (category) {
    case Category.entertainment:
      return Icons.movie_outlined;
    case Category.music:
      return Icons.music_note_outlined;
    case Category.education:
      return Icons.school_outlined;
    case Category.software:
      return Icons.apps_outlined;
    case Category.other:
      return Icons.category_outlined;
  }
}

/// Katalogdaki kategori adlarını (Cloud, Gaming...) uygulamadaki enum'a çevirir.
Category categoryFromCatalog(String value) {
  switch (value.toLowerCase()) {
    case 'entertainment':
      return Category.entertainment;
    case 'music':
      return Category.music;
    case 'education':
      return Category.education;
    case 'cloud':
    case 'productivity':
    case 'software':
      return Category.software;
    default:
      return Category.other;
  }
}

BillingCycle cycleFromCatalog(String value) {
  switch (value.toLowerCase()) {
    case 'yearly':
    case 'annual':
      return BillingCycle.yearly;
    case 'weekly':
      return BillingCycle.weekly;
    default:
      return BillingCycle.monthly;
  }
}

String formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

DateTime _addMonths(DateTime date, int months) {
  final total = date.year * 12 + (date.month - 1) + months;
  final year = total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, date.day > lastDay ? lastDay : date.day);
}

/// Kayıtlı yenileme tarihi geçmişse, periyoda göre bugünden sonraki ilk
/// yenileme tarihini hesaplar (veritabanındaki tarih değişmez).
DateTime upcomingRenewal(
  DateTime stored,
  BillingCycle cycle, {
  DateTime? now,
}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final origin = DateTime(stored.year, stored.month, stored.day);
  if (!origin.isBefore(today)) return origin;

  if (cycle == BillingCycle.weekly) {
    final weeks = (today.difference(origin).inDays / 7).ceil();
    return DateTime(origin.year, origin.month, origin.day + weeks * 7);
  }

  final step = cycle == BillingCycle.yearly ? 12 : 1;
  var k = 1;
  while (true) {
    final candidate = _addMonths(origin, k * step);
    if (!candidate.isBefore(today)) return candidate;
    k++;
  }
}

int daysUntil(DateTime date, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime.utc(n.year, n.month, n.day);
  final target = DateTime.utc(date.year, date.month, date.day);
  return target.difference(today).inDays;
}

String renewalText(int days) {
  if (days <= 0) return 'Renews today';
  if (days == 1) return 'Renews tomorrow';
  return 'Renews in $days days';
}
