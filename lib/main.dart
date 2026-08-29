import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';

void main() {
  runApp(const ProviderScope(child: MoveMateApp()));
}

class MoveMateApp extends ConsumerWidget {
  const MoveMateApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'MoveMate',
      theme: MoveMateTheme.light,
      darkTheme: MoveMateTheme.dark,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
