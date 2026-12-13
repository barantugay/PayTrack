import '../models/app_user.dart';

class AuthException implements Exception {
  final String message;
  final String? code;

  const AuthException(this.message, {this.code});

  @override
  String toString() => message;
}

abstract class AuthRepository {
  Stream<AppUser?> authStateChanges();
  AppUser? get currentUser;

  Future<AppUser> signIn(String email, String password);

  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  });

  Future<void> signOut();
}
