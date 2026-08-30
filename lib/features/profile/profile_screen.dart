import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/notifications/reminder_coordinator.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/settings_repository.dart';
import '../history/history_providers.dart';

/// Profile tab (PRD §48 "User profile"): name, statistics (§37), reminders
/// (§36), appearance, and timer & feedback preferences (§23/§26).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(playerSettingsProvider);
    final stats = ref.watch(sessionStatsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: settings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load settings: $e')),
        data: (s) {
          final repo = ref.read(settingsRepositoryProvider);
          final userName = ref.watch(userNameProvider).valueOrNull;
          return ListView(
            children: [
              _SectionHeader('Profile'),
              ListTile(
                leading: const Icon(Icons.person),
                title: Text(
                  userName ?? 'Set your name',
                  style: userName == null
                      ? theme.textTheme.bodyLarge
                          ?.copyWith(color: theme.colorScheme.outline)
                      : null,
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editName(context, ref),
              ),
              const SizedBox(height: 8),
              _SectionHeader('Progress'),
              stats.maybeWhen(
                data: (st) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _StatCard(label: 'This Week', value: st.thisWeek),
                      _StatCard(label: 'This Month', value: st.thisMonth),
                      _StatCard(label: 'Total', value: st.total),
                    ],
                  ),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Workout history'),
                subtitle: const Text('All past sessions and their sets'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/workouts/history'),
              ),
              const SizedBox(height: 8),
              const _ReminderSection(),
              const SizedBox(height: 8),
              const _ThemeSection(),
              const SizedBox(height: 8),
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

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(settingsRepositoryProvider);
    final controller = TextEditingController(
        text: ref.read(userNameProvider).valueOrNull ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'e.g. Alex'),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      await repo.remove(SettingsRepository.userNameKey);
    } else {
      await repo.setString(SettingsRepository.userNameKey, trimmed);
    }
  }
}

/// Raw `user_name` setting as a simple stream (null when unset).
final userNameProvider = StreamProvider<String?>((ref) {
  return ref.watch(settingsRepositoryProvider).watchAll().map(
        (s) => s[SettingsRepository.userNameKey],
      );
});

/// Workout reminder preferences (PRD §36). The actual scheduling lives in
/// [reminderSyncProvider]; enabling here just requests permission and flips
/// the setting.
class _ReminderSection extends ConsumerWidget {
  const _ReminderSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(settingsRepositoryProvider);
    final config = ref.watch(reminderConfigProvider).valueOrNull ??
        ReminderConfig.defaults;
    final theme = Theme.of(context);

    String timeLabel(int minutes) =>
        '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader('Reminders'),
        SwitchListTile(
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text('Workout reminder'),
          subtitle: const Text('Remind me on scheduled workout days'),
          value: config.enabled,
          onChanged: (v) async {
            if (!v) {
              await repo.setBool(SettingsRepository.reminderEnabledKey, false);
              return;
            }
            // Lightweight onboarding (PRD §36): the OS permission dialog IS
            // the ask; nothing more intrusive is shown.
            final granted =
                await ref.read(notificationServiceProvider).ensurePermission();
            if (!granted) return;
            await repo.setBool(SettingsRepository.reminderEnabledKey, true);
          },
        ),
        if (config.enabled) ...[
          ListTile(
            leading: const SizedBox(width: 24),
            title: const Text('Workout time'),
            subtitle: Text('When you plan to start'),
            trailing: Text(
              timeLabel(config.workoutTimeMinutes),
              style: theme.textTheme.titleMedium,
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: config.workoutTimeMinutes ~/ 60,
                  minute: config.workoutTimeMinutes % 60,
                ),
              );
              if (picked != null) {
                await repo.setInt(SettingsRepository.workoutTimeMinKey,
                    picked.hour * 60 + picked.minute);
              }
            },
          ),
          ListTile(
            leading: const SizedBox(width: 24),
            title: const Text('Remind me'),
            trailing: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('On time')),
                ButtonSegment(value: 15, label: Text('15m')),
                ButtonSegment(value: 30, label: Text('30m')),
                ButtonSegment(value: 60, label: Text('1h')),
              ],
              selected: {config.offsetMinutes},
              onSelectionChanged: (selection) => repo.setInt(
                  SettingsRepository.reminderOffsetMinKey, selection.first),
            ),
          ),
        ],
      ],
    );
  }
}

/// Appearance selector (dark mode — PRD §48 nice-to-have).
class _ThemeSection extends ConsumerWidget {
  const _ThemeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(settingsRepositoryProvider);
    final current =
        ref.watch(themeModeProvider).valueOrNull ?? ThemeMode.system;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader('Appearance'),
        ListTile(
          leading: const Icon(Icons.brightness_6),
          title: const Text('Theme'),
          trailing: SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
              ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
            ],
            selected: {current},
            onSelectionChanged: (selection) => repo.setString(
                SettingsRepository.themeModeKey, selection.first.name),
          ),
        ),
      ],
    );
  }
}

/// One progress number (PRD §37): This Week / This Month / Total.
class _StatCard extends StatelessWidget {
  final String label;
  final int value;

  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text('$value',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              Text(label, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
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
