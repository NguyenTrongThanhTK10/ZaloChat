import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/presentation/pages/auth_page.dart';
import '../features/auth/presentation/providers/auth_providers.dart';
import '../features/chat/presentation/pages/chat_page.dart';
import '../features/chat/presentation/providers/message_providers.dart';
import '../features/conversations/presentation/pages/conversations_page.dart';
import '../features/conversations/presentation/providers/conversation_providers.dart';
import '../features/contacts/presentation/pages/people_page.dart';
import '../features/contacts/presentation/pages/person_detail_page.dart';
import '../features/profile/presentation/pages/profile_page.dart';
import '../features/profile/presentation/pages/edit_profile_page.dart';
import 'theme_mode_provider.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final signedIn = ref.watch(
    currentUserProvider.select((user) => user != null),
  );
  final router = GoRouter(
    initialLocation: signedIn ? '/' : '/login',
    redirect: (_, state) {
      final path = state.uri.path;
      final isAuthRoute = path == '/login' || path == '/register';
      if (!signedIn && !isAuthRoute) return '/login';
      if (signedIn && isAuthRoute) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const AuthPage()),
      GoRoute(
        path: '/register',
        builder: (_, _) => const AuthPage(register: true),
      ),
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const AppShell(selectedIndex: 0, child: ConversationsPage()),
      ),
      GoRoute(
        path: '/people',
        builder: (_, _) =>
            const AppShell(selectedIndex: 1, child: PeoplePage()),
      ),
      GoRoute(
        path: '/profile',
        builder: (_, _) =>
            const AppShell(selectedIndex: 2, child: ProfilePage()),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (_, state) => EditProfilePage(
          selectPhotoOnOpen: state.uri.queryParameters['photo'] == 'true',
        ),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) =>
            ChatPage(conversationId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/people/:id',
        builder: (_, state) =>
            PersonDetailPage(userId: state.pathParameters['id']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class ChatApp extends ConsumerWidget {
  const ChatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authProvider);
    if (auth.isLoading) {
      return MaterialApp(
        title: 'Lumi Chat',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    ref.watch(outboxSyncProvider);
    ref.watch(conversationListProvider);
    return MaterialApp.router(
      title: 'Lumi Chat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.selectedIndex, required this.child});

  static const _destinations = [
    (
      path: '/',
      label: 'Tin nhắn',
      icon: Icons.chat_bubble_outline_rounded,
      selectedIcon: Icons.chat_bubble_rounded,
    ),
    (
      path: '/people',
      label: 'Mọi người',
      icon: Icons.people_outline_rounded,
      selectedIcon: Icons.people_rounded,
    ),
    (
      path: '/profile',
      label: 'Cá nhân',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  final int selectedIndex;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final unreadCount = ref.watch(unreadCountProvider);

    Widget destinationIcon(int index, IconData icon) {
      if (index != 0 || unreadCount == 0) return Icon(icon);
      return Semantics(
        label: '$unreadCount tin nhắn chưa đọc',
        excludeSemantics: true,
        child: Badge(
          label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          child: Icon(icon),
        ),
      );
    }

    void select(int index) {
      if (selectedIndex != index) context.go(_destinations[index].path);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840 && constraints.maxHeight >= 480) {
          return Scaffold(
            body: Row(
              children: [
                ColoredBox(
                  color: scheme.surface,
                  child: SafeArea(
                    right: false,
                    child: NavigationRail(
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: Icon(
                          Icons.forum_rounded,
                          color: scheme.primary,
                          size: 28,
                          semanticLabel: 'Lumi Chat',
                        ),
                      ),
                      selectedIndex: selectedIndex,
                      onDestinationSelected: select,
                      destinations: [
                        for (final (index, destination)
                            in _destinations.indexed)
                          NavigationRailDestination(
                            icon: destinationIcon(index, destination.icon),
                            selectedIcon: destinationIcon(
                              index,
                              destination.selectedIcon,
                            ),
                            label: Text(destination.label),
                          ),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 792),
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: child,
          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: select,
            destinations: [
              for (final (index, destination) in _destinations.indexed)
                NavigationDestination(
                  icon: destinationIcon(index, destination.icon),
                  selectedIcon: destinationIcon(
                    index,
                    destination.selectedIcon,
                  ),
                  label: destination.label,
                ),
            ],
          ),
        );
      },
    );
  }
}
