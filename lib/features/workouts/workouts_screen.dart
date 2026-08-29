import 'package:flutter/material.dart';

import '../../shared/widgets/coming_soon_stub.dart';

/// Placeholder — workout management ships in Milestone 2 (PLAN §5 M2).
class WorkoutsScreen extends StatelessWidget {
  const WorkoutsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonStub(
      icon: Icons.calendar_month,
      title: 'Workouts',
      message: 'Routines, weekly schedule, and workout editor arrive in M2.',
    );
  }
}
