import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/game_state_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: OfflineChessApp()));
}

class OfflineChessApp extends ConsumerWidget {
  const OfflineChessApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(gameProvider).settings.themeMode;
    return MaterialApp(
      title: 'Offline Chess',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (themeMode) {
        0 => ThemeMode.light,
        1 => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      home: const _AppHome(),
    );
  }
}

class _AppHome extends ConsumerStatefulWidget {
  const _AppHome();

  @override
  ConsumerState<_AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends ConsumerState<_AppHome> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(gameProvider).loadPreferencesAndSavedGame(),
    );
  }

  @override
  Widget build(BuildContext context) => const AppShell();
}
