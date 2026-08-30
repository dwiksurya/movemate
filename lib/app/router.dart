import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/exercises/exercise_detail_screen.dart';
import '../features/exercises/exercises_screen.dart';
import '../features/history/history_screen.dart';
import '../features/history/session_detail_screen.dart';
import '../features/home/home_screen.dart';
import '../features/player/complete_screen.dart';
import '../features/player/player_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/workouts/exercise_picker_screen.dart';
import '../features/workouts/workout_edit_screen.dart';
import '../features/workouts/workouts_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/workouts',
                builder: (_, _) => const WorkoutsScreen(),
                routes: [
                  GoRoute(
                    path: 'edit/:id',
                    builder: (_, state) => WorkoutEditScreen(
                      workoutId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'pick-exercise',
                    builder: (_, _) => const ExercisePickerScreen(),
                  ),
                  GoRoute(
                    path: 'history',
                    builder: (_, _) => const HistoryScreen(),
                  ),
                  GoRoute(
                    path: 'history/:id',
                    builder: (_, state) => SessionDetailScreen(
                      sessionId: state.pathParameters['id']!,
                    ),
                  ),
                ]),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/exercises',
              builder: (_, _) => const ExercisesScreen(),
              routes: [
                GoRoute(
                  path: 'detail/:id',
                  builder: (_, state) => ExerciseDetailScreen(
                    exerciseId:
                        Uri.decodeComponent(state.pathParameters['id']!),
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen()),
          ]),
        ],
      ),
      // Full-screen routes outside the tab shell (PLAN §5 M0).
      GoRoute(path: '/player', builder: (_, _) => const PlayerScreen()),
      GoRoute(path: '/complete', builder: (_, _) => const CompleteScreen()),
    ],
  );
});

class _HomeShell extends StatelessWidget {
  final StatefulNavigationShell shell;

  const _HomeShell({required this.shell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month), label: 'Workouts'),
          NavigationDestination(
              icon: Icon(Icons.fitness_center), label: 'Exercises'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
