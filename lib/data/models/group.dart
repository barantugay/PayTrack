class Group {
  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final bool isDeleted;
  final DateTime updatedAt;

  const Group({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    this.isDeleted = false,
    required this.updatedAt,
  });

  Group copyWith({
    String? id,
    String? name,
    String? ownerId,
    List<String>? memberIds,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return Group(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerId: ownerId ?? this.ownerId,
      memberIds: memberIds ?? this.memberIds,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'ownerId': ownerId,
      'memberIds': memberIds,
      'isDeleted': isDeleted,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory Group.fromMap(Map<String, dynamic> map) {
    return Group(
      id: map['id'] as String,
      name: map['name'] as String,
      ownerId: map['ownerId'] as String,
      memberIds: List<String>.from(map['memberIds'] as List),
      isDeleted: map['isDeleted'] as bool? ?? false,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }
}
