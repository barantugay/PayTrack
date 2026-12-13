class AppUser {
  final String uid;
  final String email;
  final String displayName;

  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
  });

  AppUser copyWith({
    String? uid,
    String? email,
    String? displayName,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
    };
  }

  factory AppUser.fromMap(Map<String, dynamic> map, {String? uid}) {
    final resolvedUid = uid ?? (map['uid'] as String? ?? '');
    final email = map['email'] as String? ?? '';
    final rawName = map['displayName'] as String? ?? '';
    return AppUser(
      uid: resolvedUid,
      email: email,
      displayName:
          rawName.isNotEmpty ? rawName : fallbackNameFromEmail(email),
    );
  }

  static String fallbackNameFromEmail(String email) {
    final atIndex = email.indexOf('@');
    if (atIndex > 0) return email.substring(0, atIndex);
    return 'User';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUser &&
        other.uid == uid &&
        other.email == email &&
        other.displayName == displayName;
  }

  @override
  int get hashCode => Object.hash(uid, email, displayName);
}
