import 'package:flutter_test/flutter_test.dart';

import 'package:paytrack/data/repositories/share_calculator.dart';

void main() {
  test('199.99 split among 4 rounds down and keeps remainder on owner', () {
    final shares = calculateShares(
      totalPrice: 199.99,
      memberIds: ['owner', 'u2', 'u3', 'u4'],
      ownerId: 'owner',
    );

    expect(shares['owner'], 50.02);
    expect(shares['u2'], 49.99);
    expect(shares['u3'], 49.99);
    expect(shares['u4'], 49.99);

    final sum = shares.values.fold<double>(0, (acc, v) => acc + v);
    expect(double.parse(sum.toStringAsFixed(2)), 199.99);
  });

  test('even split assigns identical amounts without remainder', () {
    final shares = calculateShares(
      totalPrice: 100.00,
      memberIds: ['u1', 'u2', 'u3', 'u4'],
      ownerId: 'u1',
    );

    expect(shares.values.every((v) => v == 25.00), isTrue);
  });

  test('handles single member and empty list', () {
    expect(
      calculateShares(totalPrice: 59.99, memberIds: ['u1'], ownerId: 'u1'),
      {'u1': 59.99},
    );
    expect(
      calculateShares(totalPrice: 59.99, memberIds: [], ownerId: 'u1'),
      isEmpty,
    );
  });

  test('formatYearMonth pads single-digit months', () {
    expect(formatYearMonth(DateTime(2026, 5, 14)), '2026-05');
    expect(formatYearMonth(DateTime(2026, 11, 2)), '2026-11');
  });
}
