import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paytrack/data/models/app_user.dart';
import 'package:paytrack/data/repositories/auth_repository.dart';
import 'package:paytrack/features/auth/auth_providers.dart';

class _FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _currentUser;
  AuthException? nextError;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (nextError != null) throw nextError!;
    final user = AppUser(uid: 'u1', email: email, displayName: 'Baran');
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    if (nextError != null) throw nextError!;
    final user = AppUser(
      uid: 'u1',
      email: email,
      displayName: displayName ?? AppUser.fallbackNameFromEmail(email),
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    if (nextError != null) throw nextError!;
    _currentUser = null;
    _controller.add(null);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  late _FakeAuthRepository fakeRepo;
  late ProviderContainer container;

  setUp(() {
    fakeRepo = _FakeAuthRepository();
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
    );
  });

  tearDown(() {
    container.dispose();
    fakeRepo.dispose();
  });

  test('signIn succeeds and updates currentUser', () async {
    final vm = container.read(authViewModelProvider.notifier);

    final ok = await vm.signIn('baran@test.com', '123456');

    expect(ok, isTrue);
    expect(container.read(authViewModelProvider).hasError, isFalse);
    expect(fakeRepo.currentUser?.email, 'baran@test.com');
  });

  test('signIn stores AuthException message on failure', () async {
    fakeRepo.nextError = const AuthException('Incorrect email or password.');
    final vm = container.read(authViewModelProvider.notifier);

    final ok = await vm.signIn('baran@test.com', 'wrong');

    final state = container.read(authViewModelProvider);
    expect(ok, isFalse);
    expect(state.hasError, isTrue);
    expect(state.error, 'Incorrect email or password.');
  });

  test('register stores error on weak password and clearError resets it',
      () async {
    fakeRepo.nextError =
        const AuthException('Password is too weak. Use at least 6 characters.');
    final vm = container.read(authViewModelProvider.notifier);

    final ok = await vm.register('baran@test.com', '123', displayName: 'Baran');

    expect(ok, isFalse);
    expect(container.read(authViewModelProvider).hasError, isTrue);

    vm.clearError();
    expect(container.read(authViewModelProvider).hasError, isFalse);
  });

  test('register and signOut update user session cleanly', () async {
    final vm = container.read(authViewModelProvider.notifier);

    final registered = await vm.register(
      'arda@test.com',
      '123456',
      displayName: 'Arda',
    );
    expect(registered, isTrue);
    expect(fakeRepo.currentUser?.displayName, 'Arda');

    final signedOut = await vm.signOut();
    expect(signedOut, isTrue);
    expect(fakeRepo.currentUser, isNull);
  });
}
