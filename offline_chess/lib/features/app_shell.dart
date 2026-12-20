import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'review/review_screen.dart';
import 'home/home_screen.dart';
import 'puzzles/puzzle_screen.dart';
import 'analyze/analyze_screen.dart';
import 'openings/openings_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 2;
  late final List<Widget?> _pages;

  @override
  void initState() {
    super.initState();
    _pages = List<Widget?>.filled(5, null);
    _pages[_index] = const HomeScreen();
  }

  Widget _pageFor(int index) {
    return switch (index) {
      0 => const ReviewScreen(),
      1 => const PuzzleScreen(),
      2 => const HomeScreen(),
      3 => const AnalyzeScreen(),
      4 => const OpeningsScreen(),
      _ => const SizedBox.shrink(),
    };
  }

  void _selectPage(int index) {
    setState(() {
      _pages[index] ??= _pageFor(index);
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var index = 0; index < _pages.length; index++)
            _pages[index] ?? const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final colors = Theme.of(context).colorScheme;
            return IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? colors.onPrimary
                  : colors.onSurfaceVariant,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final colors = Theme.of(context).colorScheme;
            return TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 10,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            );
          }),
        ),
        child: NavigationBar(
          height: 76,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          indicatorColor: Theme.of(context).colorScheme.primary,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _index,
          onDestinationSelected: _selectPage,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Review',
            ),
            NavigationDestination(
              icon: Icon(Icons.extension_outlined),
              selectedIcon: Icon(Icons.extension),
              label: 'Puzzles',
            ),
            NavigationDestination(
              icon: Icon(Icons.play_arrow_rounded),
              selectedIcon: Icon(Icons.play_arrow_rounded),
              label: 'Play',
            ),
            NavigationDestination(
              icon: Icon(Icons.query_stats_outlined),
              selectedIcon: Icon(Icons.query_stats),
              label: 'Analyze',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore),
              label: 'Openings',
            ),
          ],
        ),
      ),
    );
  }
}
