import 'dart:convert';

import 'package:http/http.dart' as http;

typedef RatesMap = Map<String, double>;

class CurrencyService {
  static const String _baseUrl = 'https://open.er-api.com/v6/latest';

  static const RatesMap _fallbackRates = {
    'USD': 1.0,
    'TRY': 35.0,
    'EUR': 0.92,
    'GBP': 0.79,
  };

  Future<RatesMap> fetchRates({String baseCurrency = 'USD'}) async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/$baseCurrency'))
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final rates = data['rates'] as Map<String, dynamic>;
        return rates.map(
          (key, value) => MapEntry(key, (value as num).toDouble()),
        );
      }
      return _fallbackRates;
    } catch (_) {
      return _fallbackRates;
    }
  }

  double convert({
    required double amount,
    required String from,
    required String to,
    required RatesMap rates,
  }) {
    if (from == to) return amount;
    final fromRate = rates[from] ?? _fallbackRates[from] ?? 1.0;
    final toRate = rates[to] ?? _fallbackRates[to] ?? 1.0;
    return (amount / fromRate) * toRate;
  }
}
