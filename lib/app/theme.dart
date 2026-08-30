import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/providers.dart';
import '../data/repositories/settings_repository.dart';

abstract final class MoveMateTheme {
  static ThemeData get light => _base(Brightness.light);
  static ThemeData get dark => _base(Brightness.dark);

  static ThemeData _base(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF00897B), // teal
      brightness: brightness,
    );
    return ThemeData(useMaterial3: true, colorScheme: scheme);
  }
}

/// User-selected appearance (PRD §48 nice-to-have dark mode), persisted in
/// `app_settings`; defaults to following the system.
ThemeMode parseThemeMode(String? value) => switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

final themeModeProvider = StreamProvider<ThemeMode>((ref) {
  return ref.watch(settingsRepositoryProvider).watchAll().map(
        (settings) => parseThemeMode(settings[SettingsRepository.themeModeKey]),
      );
});
