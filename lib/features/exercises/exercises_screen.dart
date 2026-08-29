import 'package:flutter/material.dart';

import '../../shared/widgets/coming_soon_stub.dart';

/// Placeholder — exercise library ships in Milestone 1 (PLAN §5 M1).
class ExercisesScreen extends StatelessWidget {
  const ExercisesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonStub(
      icon: Icons.fitness_center,
      title: 'Exercises',
      message: 'Exercise library, search, and detail pages arrive in M1.',
    );
  }
}
