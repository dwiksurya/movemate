import 'package:flutter/material.dart';

import '../../shared/widgets/coming_soon_stub.dart';

/// Placeholder — profile, stats, and settings ship in Milestones 4–5.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonStub(
      icon: Icons.person,
      title: 'Profile',
      message: 'Profile, statistics, and timer settings arrive in M4–M5.',
    );
  }
}
