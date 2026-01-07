import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/auth_gate.dart';
import 'features/shell/app_shell.dart';
import 'features/feed/feed_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/create/create_post_screen.dart';
import 'features/reels/reels_screen.dart';
import 'features/profile/profile_screen.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const AuthGate(),
        ),
        ShellRoute(
          builder: (_, __, child) => AppShell(child: child),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const FeedScreen()),
            GoRoute(path: '/explore', builder: (_, __) => const ExploreScreen()),
            GoRoute(path: '/create', builder: (_, __) => const CreatePostScreen()),
            GoRoute(path: '/reels', builder: (_, __) => const ReelsScreen()),
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          ],
        ),
      ],
    );

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Vibegram',
      theme: ThemeData(useMaterial3: true),
      routerConfig: router,
    );
  }
}
