enum BillingCycle { monthly, yearly, weekly }

enum Category { entertainment, music, education, software, other }

enum SubType { personal, shared }

class Subscription {
  final String id;
  final String ownerId;
  final String name;
  final double price;
  final String currency;
  final BillingCycle billingCycle;
  final DateTime nextRenewalDate;
  final Category category;
  final SubType type;
  final String? groupId;
  final String? logoAsset;
  final bool isActive;
  final bool isDeleted;
  final DateTime updatedAt;

  const Subscription({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.price,
    required this.currency,
    required this.billingCycle,
    required this.nextRenewalDate,
    required this.category,
    required this.type,
    this.groupId,
    this.logoAsset,
    this.isActive = true,
    this.isDeleted = false,
    required this.updatedAt,
  });

  Subscription copyWith({
    String? id,
    String? ownerId,
    String? name,
    double? price,
    String? currency,
    BillingCycle? billingCycle,
    DateTime? nextRenewalDate,
    Category? category,
    SubType? type,
    String? groupId,
    String? logoAsset,
    bool? isActive,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return Subscription(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      name: name ?? this.name,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      billingCycle: billingCycle ?? this.billingCycle,
      nextRenewalDate: nextRenewalDate ?? this.nextRenewalDate,
      category: category ?? this.category,
      type: type ?? this.type,
      groupId: groupId ?? this.groupId,
      logoAsset: logoAsset ?? this.logoAsset,
      isActive: isActive ?? this.isActive,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerId': ownerId,
      'name': name,
      'price': price,
      'currency': currency,
      'billingCycle': billingCycle.name,
      'nextRenewalDate': nextRenewalDate.millisecondsSinceEpoch,
      'category': category.name,
      'type': type.name,
      'groupId': groupId,
      'logoAsset': logoAsset,
      'isActive': isActive,
      'isDeleted': isDeleted,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory Subscription.fromMap(Map<String, dynamic> map) {
    return Subscription(
      id: map['id'] as String,
      ownerId: map['ownerId'] as String,
      name: map['name'] as String,
      price: (map['price'] as num).toDouble(),
      currency: map['currency'] as String,
      billingCycle: BillingCycle.values.byName(map['billingCycle'] as String),
      nextRenewalDate:
          DateTime.fromMillisecondsSinceEpoch(map['nextRenewalDate'] as int),
      category: Category.values.byName(map['category'] as String),
      type: SubType.values.byName(map['type'] as String),
      groupId: map['groupId'] as String?,
      logoAsset: map['logoAsset'] as String?,
      isActive: map['isActive'] as bool? ?? true,
      isDeleted: map['isDeleted'] as bool? ?? false,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }
}
