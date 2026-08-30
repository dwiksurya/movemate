import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'data/notifications/notification_service.dart';
import 'data/notifications/reminder_coordinator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Needed before any reminder math runs (tz.local); idempotent.
  await NotificationService.initTimezone();
  runApp(const ProviderScope(child: MoveMateApp()));
}

class MoveMateApp extends ConsumerWidget {
  const MoveMateApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep-alive: re-applies workout reminders whenever the schedule or
    // reminder settings change (PRD §36, PLAN §5 M5).
    ref.watch(reminderSyncProvider);
    final themeMode = ref.watch(themeModeProvider).valueOrNull ?? ThemeMode.system;

    return MaterialApp.router(
      title: 'MoveMate',
      theme: MoveMateTheme.light,
      darkTheme: MoveMateTheme.dark,
      themeMode: themeMode,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
