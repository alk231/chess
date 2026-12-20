import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_page_route.dart';
import '../../providers/game_state_provider.dart';
import '../../screens/settings_screen.dart';
import '../../screens/game_screen.dart';
import '../analyze/analyze_screen.dart';
import '../openings/openings_screen.dart';
import '../play/play_setup_screen.dart';
import '../puzzles/puzzle_screen.dart';
import '../review/review_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(AppPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasSavedGame = ref.watch(
      gameProvider.select((game) => game.hasSavedGame),
    );
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      _BuyButton(
                        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Premium purchases are unavailable offline.',
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      _HeaderIcon(
                        icon: Icons.lock_outline,
                        tooltip: 'Review weak spots',
                        onTap: () => _open(context, const ReviewScreen()),
                      ),
                      _HeaderIcon(
                        icon: Icons.timer_outlined,
                        tooltip: 'Puzzles',
                        onTap: () => _open(context, const PuzzleScreen()),
                      ),
                      _HeaderIcon(
                        icon: Icons.settings_outlined,
                        tooltip: 'Settings',
                        onTap: () => _open(context, const SettingsScreen()),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => ScaffoldMessenger.of(context)
                          .showSnackBar(
                            const SnackBar(
                              content: Text('Thanks for helping us improve.'),
                            ),
                          ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        foregroundColor: colors.onSurfaceVariant,
                      ),
                      child: const Text(
                        'Tell us what you think  ›',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _AnalysisBanner(
                    onTap: () => _open(context, const AnalyzeScreen()),
                  ),
                  const SizedBox(height: 18),
                  const _TipCard(),
                  const SizedBox(height: 14),
                  _WeakSpotsCard(
                    onTap: () => _open(context, const ReviewScreen()),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStat(
                          icon: Icons.extension_outlined,
                          iconColor: colors.primary,
                          title: 'Puzzle',
                          value: '1200',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          icon: Icons.local_fire_department_outlined,
                          iconColor: colors.secondary,
                          title: 'Streak',
                          value: '—',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          icon: Icons.bolt_outlined,
                          iconColor: colors.tertiary,
                          title: 'Storm',
                          value: '—',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 194,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      children: [
                        _FeatureCard(
                          title: 'RoyalChess',
                          subtitle: hasSavedGame
                              ? 'Resume your game'
                              : 'Play vs Computer',
                          icon: Icons.emoji_events_outlined,
                          artworkColor: const Color(0xFF203746),
                          badge: 'PREMIUM',
                          onTap: () => _open(
                            context,
                            hasSavedGame
                                ? const GameScreen()
                                : const PlaySetupScreen(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _FeatureCard(
                          title: 'Puzzles',
                          subtitle: 'Tactical training',
                          icon: Icons.extension,
                          artworkColor: colors.surfaceContainerHighest,
                          onTap: () => _open(context, const PuzzleScreen()),
                        ),
                        const SizedBox(width: 12),
                        _FeatureCard(
                          title: 'Analyze',
                          subtitle: 'Study a position',
                          icon: Icons.query_stats,
                          artworkColor: colors.surfaceContainerHighest,
                          onTap: () => _open(context, const AnalyzeScreen()),
                        ),
                        const SizedBox(width: 12),
                        _FeatureCard(
                          title: 'Openings',
                          subtitle: 'Explore the library',
                          icon: Icons.menu_book_outlined,
                          artworkColor: colors.surfaceContainerHighest,
                          onTap: () => _open(context, const OpeningsScreen()),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BuyButton extends StatelessWidget {
  const _BuyButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.workspace_premium_outlined,
                size: 18,
                color: colors.onErrorContainer,
              ),
              const SizedBox(width: 6),
              Text(
                'Buy',
                style: TextStyle(
                  color: colors.onErrorContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    icon: Icon(icon),
    color: Theme.of(context).colorScheme.onSurface,
    constraints: const BoxConstraints.tightFor(width: 44, height: 48),
  );
}

class _AnalysisBanner extends StatelessWidget {
  const _AnalysisBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: colors.surface.withValues(alpha: 0.8),
                child: Icon(Icons.auto_awesome, color: colors.onErrorContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI analyses used up',
                      style: TextStyle(
                        color: colors.onErrorContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Unlock unlimited analyses',
                      style: TextStyle(
                        color: colors.onErrorContainer,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'See Plans',
                style: TextStyle(
                  color: colors.onErrorContainer,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: colors.onErrorContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TipCard extends StatefulWidget {
  const _TipCard();

  @override
  State<_TipCard> createState() => _TipCardState();
}

class _TipCardState extends State<_TipCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Icon(
                  Icons.lightbulb_outline,
                  color: colors.primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TIP OF THE DAY',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.8,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '“A passed pawn should be pushed.”',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 180),
                      crossFadeState: _expanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox(
                        width: double.infinity,
                        height: 0,
                      ),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Passed pawns become more dangerous as they advance. '
                          'Support yours and make your opponent spend time stopping it.',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                _expanded ? Icons.expand_less : Icons.chevron_right,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeakSpotsCard extends StatelessWidget {
  const _WeakSpotsCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: colors.tertiaryContainer,
                child: Icon(
                  Icons.face_3,
                  color: colors.onTertiaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Weak spots',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Review positions from your games',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: const LinearProgressIndicator(
                        minHeight: 6,
                        value: 0.08,
                        backgroundColor: Color(0xFFE6E8EC),
                        color: Color(0xFF68A68A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.artworkColor,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color artworkColor;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final royalChess = title == 'RoyalChess';
    return SizedBox(
      width: 158,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: royalChess
                              ? const [Color(0xFF314C5B), Color(0xFF162B39)]
                              : [
                                  artworkColor,
                                  artworkColor.withValues(alpha: 0.65),
                                ],
                        ),
                      ),
                      child: Center(
                        child: royalChess
                            ? Text(
                                '♔♕♘',
                                style: TextStyle(
                                  fontSize: 31,
                                  color: const Color(0xFFE5BF61),
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.22,
                                      ),
                                      blurRadius: 4,
                                      offset: const Offset(1, 2),
                                    ),
                                  ],
                                ),
                              )
                            : Icon(
                                icon,
                                size: 54,
                                color: title == 'Puzzles'
                                    ? const Color(0xFF1879A9)
                                    : colors.primary,
                              ),
                      ),
                    ),
                    if (badge != null)
                      Positioned(
                        top: 14,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6BD58),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Column(
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
