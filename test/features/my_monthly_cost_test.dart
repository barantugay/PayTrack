import 'package:flutter_test/flutter_test.dart';
import 'package:paytrack/data/models/group.dart';
import 'package:paytrack/data/models/subscription.dart';
import 'package:paytrack/features/subscriptions/subscription_view_model.dart';

Subscription _sub({
  double price = 90,
  BillingCycle cycle = BillingCycle.monthly,
  SubType type = SubType.personal,
  String? groupId,
}) {
  return Subscription(
    id: 's1',
    ownerId: 'u1',
    name: 'Test',
    price: price,
    currency: 'TRY',
    billingCycle: cycle,
    nextRenewalDate: DateTime(2026, 1, 10),
    category: Category.entertainment,
    type: type,
    groupId: groupId,
    updatedAt: DateTime(2026, 1, 1),
  );
}

Group _group(int members) {
  return Group(
    id: 'g1',
    name: 'Aile',
    ownerId: 'u1',
    memberIds: [for (var i = 0; i < members; i++) 'u$i'],
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('myMonthlyCost', () {
    test('kişisel abonelikte tutarın tamamı sayılır', () {
      expect(myMonthlyCost(_sub(), const []), 90);
    });

    test('paylaşımlı abonelikte tutar üye sayısına bölünür', () {
      final sub = _sub(type: SubType.shared, groupId: 'g1');
      expect(myMonthlyCost(sub, [_group(3)]), closeTo(30, 1e-9));
    });

    test('grup bulunamazsa tutarın tamamı sayılır', () {
      final sub = _sub(type: SubType.shared, groupId: 'yok');
      expect(myMonthlyCost(sub, [_group(3)]), 90);
    });

    test('yıllık paylaşımlı abonelik önce aylığa, sonra paya çevrilir', () {
      final sub = _sub(
        price: 1200,
        cycle: BillingCycle.yearly,
        type: SubType.shared,
        groupId: 'g1',
      );
      expect(myMonthlyCost(sub, [_group(2)]), closeTo(50, 1e-9));
    });
  });
}
