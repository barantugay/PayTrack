import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/app_user.dart';
import 'auth_providers.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _isLoadingNotifier = ValueNotifier<bool>(true);
  late final GoRouter _authRouter;
  bool? _wasAuthenticated;

  @override
  void initState() {
    super.initState();
    _authRouter = GoRouter(
      initialLocation: '/splash',
      refreshListenable: _isLoadingNotifier,
      redirect: (context, state) {
        return _isLoadingNotifier.value ? '/splash' : '/login';
      },
      routes: [
        GoRoute(
          path: '/splash',
          pageBuilder: (context, state) =>
              _fadePage(state, const SplashScreen()),
        ),
        GoRoute(
          path: '/login',
          pageBuilder: (context, state) =>
              _fadePage(state, const LoginScreen()),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _authRouter.dispose();
    _isLoadingNotifier.dispose();
    super.dispose();
  }

  CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 250),
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }

  void _showStatusSnackBar(String message) {
    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authAsync = ref.watch(authStateProvider);
    final isLoading = authAsync.isLoading && !authAsync.hasValue;
    if (_isLoadingNotifier.value != isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _isLoadingNotifier.value = isLoading;
      });
    }

    ref.listen<AsyncValue<AppUser?>>(authStateProvider, (previous, next) {
      if (next.isLoading) return;
      final isSignedIn = next.value != null;
      if (_wasAuthenticated != null && _wasAuthenticated != isSignedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _showStatusSnackBar(
            isSignedIn ? 'Signed in successfully' : 'Signed out',
          );
        });
      }
      _wasAuthenticated = isSignedIn;
    });

    final user = authAsync.value;
    if (isLoading || user == null) {
      return MaterialApp.router(
        key: const ValueKey('auth-router'),
        scaffoldMessengerKey: _messengerKey,
        title: 'PayTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: _authRouter,
      );
    }

    return MaterialApp.router(
      key: const ValueKey('main-router'),
      scaffoldMessengerKey: _messengerKey,
      title: 'PayTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
    );
  }
}
