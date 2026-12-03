import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:paytrack/data/models/app_user.dart';
import 'package:paytrack/data/repositories/auth_repository.dart';
import 'package:paytrack/features/auth/auth_gate.dart';
import 'package:paytrack/features/auth/auth_providers.dart';

class _FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _currentUser;
  bool shouldFailSignIn = false;

  void emitUser(AppUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (shouldFailSignIn) {
      throw const AuthException('Incorrect email or password.');
    }
    final user = AppUser(uid: 'u1', email: email, displayName: 'Baran');
    emitUser(user);
    return user;
  }

  @override
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    final user = AppUser(
      uid: 'u1',
      email: email,
      displayName: displayName ?? 'Baran',
    );
    emitUser(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    emitUser(null);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('unauthenticated user sees LoginScreen and shows error on failure',
      (tester) async {
    final fakeRepo = _FakeAuthRepository()..shouldFailSignIn = true;
    addTearDown(fakeRepo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
        child: const AuthGate(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PayTrack'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'baran@test.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrongpass');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password.'), findsWidgets);
  });

  testWidgets('valid signIn navigates into main app shell', (tester) async {
    final fakeRepo = _FakeAuthRepository();
    addTearDown(fakeRepo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
        child: const AuthGate(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'baran@test.com');
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Subscriptions'), findsWidgets);
  });
}
