import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/auth_repository.dart';
import 'auth_providers.dart';

class AuthViewModel extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() => null;

  Future<bool> signIn(String email, String password) {
    return _runAction(
      () => ref.read(authRepositoryProvider).signIn(email, password),
      fallbackMessage: 'Sign in failed. Please try again.',
    );
  }

  Future<bool> register(String email, String password, {String? displayName}) {
    return _runAction(
      () => ref
          .read(authRepositoryProvider)
          .register(email, password, displayName: displayName),
      fallbackMessage: 'Registration failed. Please try again.',
    );
  }

  //Setting ekranına çıkış butonu ekledikten sonra bu fonksiyonu kullanabilirsiniz
  Future<bool> signOut() {
    return _runAction(
      () => ref.read(authRepositoryProvider).signOut(),
      fallbackMessage: 'Sign out failed. Please try again.',
    );
  }

  Future<bool> _runAction(
    Future<void> Function() action, {
    required String fallbackMessage,
  }) async {
    state = const AsyncLoading();
    try {
      await action();
      state = const AsyncData(null);
      return true;
    } on AuthException catch (e, st) {
      state = AsyncError(e.message, st);
      return false;
    } catch (_, st) {
      state = AsyncError(fallbackMessage, st);
      return false;
    }
  }

  void clearError() {
    if (state.hasError) {
      state = const AsyncData(null);
    }
  }
}
