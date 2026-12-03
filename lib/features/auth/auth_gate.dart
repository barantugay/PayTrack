import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/app_user.dart';
import '../../shared/widgets/common_widgets.dart';
import 'auth_providers.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

final _authRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      pageBuilder: (context, state) => _fadeSlidePage(
        state,
        const SplashScreen(),
      ),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) => _fadeSlidePage(
        state,
        const LoginScreen(),
      ),
    ),
  ],
);

CustomTransitionPage<void> _fadeSlidePage(GoRouterState state, Widget child) {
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

/// Auth durumuna gore Splash, Login/Register veya ana appRouter'i gosterir.
/// Kisi 3'un app_router.dart dosyasina dokunmadan /splash ve /login akisini yonetir.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _pendingBannerMessage;
  bool _hadPreviousState = false;
  bool _wasAuthenticated = false;

  @override
  Widget build(BuildContext context) {
    final authAsync = ref.watch(authStateProvider);

    ref.listen<AsyncValue<AppUser?>>(authStateProvider, (previous, next) {
      if (next.isLoading) return;
      final isSignedIn = next.value != null;

      if (_hadPreviousState && isSignedIn != _wasAuthenticated) {
        _pendingBannerMessage =
            isSignedIn ? 'Signed in successfully' : 'Signed out';
      }
      _hadPreviousState = true;
      _wasAuthenticated = isSignedIn;
    });

    if (authAsync.isLoading && !authAsync.hasValue) {
      return MaterialApp(
        title: 'PayTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const SplashScreen(),
      );
    }

    final user = authAsync.value;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final currentLoc =
            _authRouter.routerDelegate.currentConfiguration.uri.path;
        if (currentLoc != '/login') {
          _authRouter.go('/login');
        }
      });
      return MaterialApp.router(
        key: const ValueKey('auth-router'),
        title: 'PayTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: _authRouter,
        builder: _withPendingSnackBar,
      );
    }

    return MaterialApp.router(
      key: const ValueKey('main-router'),
      title: 'PayTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
      builder: _withPendingSnackBar,
    );
  }

  Widget _withPendingSnackBar(BuildContext context, Widget? child) {
    final message = _pendingBannerMessage;
    if (message != null) {
      _pendingBannerMessage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showPayTrackSnackBar(context, message);
      });
    }
    return child ?? const SizedBox.shrink();
  }
}
