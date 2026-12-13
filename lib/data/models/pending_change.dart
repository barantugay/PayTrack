enum SyncEntityType { group, paymentRecord, subscription }

enum SyncOperation { upsert, delete }

class PendingChange {
  final String id;
  final SyncEntityType entityType;
  final String entityId;
  final SyncOperation operation;
  final Map<String, dynamic> payload;
  final DateTime updatedAt;

  const PendingChange({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'entityType': entityType.name,
      'entityId': entityId,
      'operation': operation.name,
      'payload': payload,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PendingChange.fromMap(Map<String, dynamic> map) {
    return PendingChange(
      id: map['id'] as String,
      entityType: SyncEntityType.values.byName(map['entityType'] as String),
      entityId: map['entityId'] as String,
      operation: SyncOperation.values.byName(map['operation'] as String),
      payload: Map<String, dynamic>.from(map['payload'] as Map),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }
}
