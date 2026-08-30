import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/settings_repository.dart';

/// Profile tab — timer & feedback preferences for now (PRD §23/§26);
/// statistics arrive in M4, reminders in M5.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(playerSettingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: settings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load settings: $e')),
        data: (s) {
          final repo = ref.read(settingsRepositoryProvider);
          return ListView(
            children: [
              _SectionHeader('Timer'),
              SwitchListTile(
                secondary: const Icon(Icons.timer),
                title: const Text('Pre-exercise countdown'),
                subtitle: const Text('Get Ready before each exercise'),
                value: s.prepEnabled,
                onChanged: (v) =>
                    repo.setBool(SettingsRepository.prepEnabledKey, v),
              ),
              if (s.prepEnabled)
                ListTile(
                  leading: const SizedBox(width: 24),
                  title: const Text('Countdown length'),
                  trailing: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 3, label: Text('3s')),
                      ButtonSegment(value: 5, label: Text('5s')),
                      ButtonSegment(value: 10, label: Text('10s')),
                    ],
                    selected: {s.prepSeconds},
                    onSelectionChanged: (selection) => repo.setInt(
                        SettingsRepository.prepSecondsKey, selection.first),
                  ),
                ),
              const SizedBox(height: 8),
              _SectionHeader('Feedback'),
              SwitchListTile(
                secondary: const Icon(Icons.volume_up),
                title: const Text('Sound'),
                subtitle: const Text('Countdown beeps, rest end, completion'),
                value: s.soundEnabled,
                onChanged: (v) =>
                    repo.setBool(SettingsRepository.soundEnabledKey, v),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.vibration),
                title: const Text('Vibration'),
                subtitle: const Text('Haptic cues at the same moments'),
                value: s.vibrationEnabled,
                onChanged: (v) =>
                    repo.setBool(SettingsRepository.vibrationEnabledKey, v),
              ),
              const SizedBox(height: 8),
              _SectionHeader('Statistics'),
              ListTile(
                leading: const Icon(Icons.insights),
                title: const Text('Workout history & progress'),
                subtitle: const Text('Arrives in M4'),
                enabled: false,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'MoveMate keeps all your data on this device.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;

  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
