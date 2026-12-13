enum PayStatus { paid, pending }

class PaymentRecord {
  final String id;
  final String subscriptionId;
  final String groupId;
  final String memberId;
  final String period;
  final double shareAmount;
  final PayStatus status;
  final DateTime? paidAt;
  final bool isDeleted;
  final DateTime updatedAt;

  const PaymentRecord({
    required this.id,
    required this.subscriptionId,
    required this.groupId,
    required this.memberId,
    required this.period,
    required this.shareAmount,
    this.status = PayStatus.pending,
    this.paidAt,
    this.isDeleted = false,
    required this.updatedAt,
  });

  PaymentRecord copyWith({
    String? id,
    String? subscriptionId,
    String? groupId,
    String? memberId,
    String? period,
    double? shareAmount,
    PayStatus? status,
    DateTime? paidAt,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return PaymentRecord(
      id: id ?? this.id,
      subscriptionId: subscriptionId ?? this.subscriptionId,
      groupId: groupId ?? this.groupId,
      memberId: memberId ?? this.memberId,
      period: period ?? this.period,
      shareAmount: shareAmount ?? this.shareAmount,
      status: status ?? this.status,
      paidAt: paidAt ?? this.paidAt,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'subscriptionId': subscriptionId,
      'groupId': groupId,
      'memberId': memberId,
      'period': period,
      'shareAmount': shareAmount,
      'status': status.name,
      'paidAt': paidAt?.millisecondsSinceEpoch,
      'isDeleted': isDeleted,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PaymentRecord.fromMap(Map<String, dynamic> map) {
    final paidAtMs = map['paidAt'] as int?;
    return PaymentRecord(
      id: map['id'] as String,
      subscriptionId: map['subscriptionId'] as String,
      groupId: map['groupId'] as String,
      memberId: map['memberId'] as String,
      period: map['period'] as String,
      shareAmount: (map['shareAmount'] as num).toDouble(),
      status: PayStatus.values.byName(map['status'] as String),
      paidAt: paidAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(paidAtMs),
      isDeleted: map['isDeleted'] as bool? ?? false,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }
}
