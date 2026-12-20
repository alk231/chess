import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/game_settings.dart';
import '../../providers/game_state_provider.dart';
import '../../screens/game_screen.dart';
import '../../core/theme/app_page_route.dart';

class PlaySetupScreen extends ConsumerStatefulWidget {
  const PlaySetupScreen({super.key});

  @override
  ConsumerState<PlaySetupScreen> createState() => _PlaySetupScreenState();
}

class _PlaySetupScreenState extends ConsumerState<PlaySetupScreen> {
  Difficulty _difficulty = Difficulty.medium;
  PlayerColor _color = PlayerColor.white;
  String _time = 'Unlimited';

  Future<void> _start() async {
    await ref
        .read(gameProvider)
        .startNewGame(
          color: _color,
          selectedDifficulty: _difficulty,
          timePerSide: switch (_time) {
            '3+0' => const Duration(minutes: 3),
            '5+0' => const Duration(minutes: 5),
            '10+0' => const Duration(minutes: 10),
            '15+10' => const Duration(minutes: 15),
            '30+0' => const Duration(minutes: 30),
            _ => const Duration(hours: 24),
          },
          increment: _time == '15+10'
              ? const Duration(seconds: 10)
              : Duration.zero,
        );
    if (!mounted) return;
    await Navigator.of(context)
        .push(AppPageRoute<void>(builder: (_) => const GameScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Play vs Computer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'Difficulty',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: Difficulty.values.map((difficulty) {
              final selected = _difficulty == difficulty;
              return ChoiceChip(
                label: Text(
                  '${difficulty.label}\n~${difficulty.rating}',
                  textAlign: TextAlign.center,
                ),
                selected: selected,
                onSelected: (_) => setState(() => _difficulty = difficulty),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Text(
            'Play as',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SegmentedButton<PlayerColor>(
            segments: const [
              ButtonSegment(value: PlayerColor.white, label: Text('White')),
              ButtonSegment(value: PlayerColor.black, label: Text('Black')),
              ButtonSegment(value: PlayerColor.random, label: Text('Random')),
            ],
            selected: {_color},
            onSelectionChanged: (value) => setState(() => _color = value.first),
          ),
          const SizedBox(height: 20),
          Text(
            'Time control',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _time,
            items: const ['Unlimited', '3+0', '5+0', '10+0', '15+10', '30+0']
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) => setState(() => _time = value ?? 'Unlimited'),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.play_arrow),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text('Start game'),
            ),
          ),
        ],
      ),
    );
  }
}
