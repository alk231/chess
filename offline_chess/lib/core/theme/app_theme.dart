import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const emerald = Color(0xFF1F7A5C);
  static const gold = Color(0xFFE3B341);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0866AA),
      brightness: Brightness.light,
      secondary: gold,
      tertiary: const Color(0xFF5C9B78),
      surface: const Color(0xFFFAF9FD),
    ),
    scaffoldBackgroundColor: const Color(0xFFF8F7FC),
    cardTheme: const CardThemeData(
      color: Color(0xFFF4F3F8),
      elevation: 1,
      shadowColor: Color(0x160D1720),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Color(0xFFD8D9E1)),
        borderRadius: BorderRadius.all(Radius.circular(22)),
      ),
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    pageTransitionsTheme: _pageTransitions,
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: emerald,
      brightness: Brightness.dark,
      secondary: gold,
      surface: const Color(0xFF17201C),
    ),
    scaffoldBackgroundColor: const Color(0xFF101713),
    cardTheme: const CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Color(0xFF1A2620),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    pageTransitionsTheme: _pageTransitions,
  );

  static const _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _FadeSlideTransitionsBuilder(),
      TargetPlatform.iOS: _FadeSlideTransitionsBuilder(),
      TargetPlatform.macOS: _FadeSlideTransitionsBuilder(),
      TargetPlatform.windows: _FadeSlideTransitionsBuilder(),
      TargetPlatform.linux: _FadeSlideTransitionsBuilder(),
    },
  );
}

class _FadeSlideTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeSlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.035, 0.02),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
