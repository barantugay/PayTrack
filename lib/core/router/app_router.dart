import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/catalog/catalog_screen.dart';
import '../../features/groups/create_group_screen.dart';
import '../../features/groups/group_detail_screen.dart';
import '../../features/groups/groups_list_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/statistics/statistics_screen.dart';
import '../../features/subscriptions/subscription_detail_screen.dart';
import '../../features/subscriptions/subscription_form_screen.dart';
import '../../features/subscriptions/subscriptions_screen.dart';

/// Derine inerken SAĞDAN gelen geçiş (Detay, Katalog vb.)
CustomTransitionPage<void> _slideFromRight(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final tween = Tween(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic));
      return SlideTransition(position: animation.drive(tween), child: child);
    },
  );
}

/// Yeni oluştururken ALTTAN gelen geçiş (Add Subscription, Create Group vb.)
CustomTransitionPage<void> _slideFromBottom(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final tween = Tween(
        begin: const Offset(0.0, 1.0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic));
      return SlideTransition(position: animation.drive(tween), child: child);
    },
  );
}

final GoRouter appRouter = GoRouter(
  initialLocation: '/subscriptions',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return _MainShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/subscriptions',
              builder: (context, state) => const SubscriptionsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/groups',
              builder: (context, state) => const GroupsListScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/statistics',
              builder: (context, state) => const StatisticsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/add-subscription',
      pageBuilder: (context, state) =>
          _slideFromBottom(state, const SubscriptionFormScreen()),
    ),
    GoRoute(
      path: '/edit-subscription/:id',
      pageBuilder: (context, state) => _slideFromBottom(
        state,
        SubscriptionFormScreen(subscriptionId: state.pathParameters['id']),
      ),
    ),
    GoRoute(
      path: '/create-group',
      pageBuilder: (context, state) => _slideFromBottom(
        state,
        const CreateGroupScreen(),
      ),
    ),
    GoRoute(
      path: '/catalog',
      pageBuilder: (context, state) =>
          _slideFromRight(state, const CatalogScreen()),
    ),
    GoRoute(
      path: '/subscription/:id',
      pageBuilder: (context, state) => _slideFromRight(
        state,
        SubscriptionDetailScreen(subscriptionId: state.pathParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/group/:id',
      pageBuilder: (context, state) => _slideFromRight(
        state,
        GroupDetailScreen(groupId: state.pathParameters['id']!),
      ),
    ),
  ],
);

class _MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _MainShell({required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.subscriptions_outlined),
            selectedIcon: Icon(Icons.subscriptions),
            label: 'Subscriptions',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Statistics',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
