import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  AppUser? get currentUser {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _mapFirebaseUser(user);
  }

  @override
  Stream<AppUser?> authStateChanges() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      return _loadOrBuildUser(user);
    });
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    final normalizedEmail = email.trim();
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Sign in failed. Please try again.');
      }
      final appUser = await _loadOrBuildUser(user);
      await _syncUserDocument(appUser);
      return appUser;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), code: e.code);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Unable to sign in. Please try again.');
    }
  }

  @override
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    final normalizedEmail = email.trim();
    final trimmedName = displayName?.trim() ?? '';
    final resolvedName = trimmedName.isNotEmpty
        ? trimmedName
        : AppUser.fallbackNameFromEmail(normalizedEmail);

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Registration failed. Please try again.');
      }

      await user.updateDisplayName(resolvedName);
      final appUser = AppUser(
        uid: user.uid,
        email: user.email ?? normalizedEmail,
        displayName: resolvedName,
      );
      await _syncUserDocument(appUser, required: true);
      return appUser;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), code: e.code);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Unable to create account. Please try again.');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {
      throw const AuthException('Unable to sign out. Please try again.');
    }
  }

  Future<AppUser> _loadOrBuildUser(User user) async {
    final fallback = _mapFirebaseUser(user);
    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && doc.data() != null) {
        return AppUser.fromMap(doc.data()!, uid: user.uid);
      }
    } catch (e) {
      debugPrint('Failed to load user profile from Firestore: $e');
    }
    return fallback;
  }

  Future<void> _syncUserDocument(AppUser user, {bool required = false}) async {
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'email': user.email.trim().toLowerCase(),
        'displayName': user.displayName,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Failed to sync user document to Firestore: $e');
      if (required) {
        throw const AuthException(
          'Account created, but profile sync failed. Please sign in again.',
        );
      }
    }
  }

  AppUser _mapFirebaseUser(User user) {
    final email = user.email ?? '';
    final name = user.displayName?.trim() ?? '';
    return AppUser(
      uid: user.uid,
      email: email,
      displayName:
          name.isNotEmpty ? name : AppUser.fallbackNameFromEmail(email),
    );
  }

  String _mapAuthError(FirebaseAuthException e) {
    final raw = e.message?.trim() ?? '';
    if (raw.contains('CONFIGURATION_NOT_FOUND')) {
      return 'Email/Password sign-in is not enabled in Firebase Console.';
    }

    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      case 'channel-error':
        return 'Please fill in all fields and try again.';
      case 'internal-error':
      case 'unknown':
        if (raw.isEmpty || raw.toLowerCase() == 'error') {
          return 'Auth error (${e.code}). Check that Email/Password is enabled in Firebase Console and device has internet.';
        }
        return '$raw (${e.code})';
      default:
        if (raw.isEmpty || raw.toLowerCase() == 'error') {
          return 'Authentication failed (${e.code}). Please try again.';
        }
        return raw;
    }
  }
}
