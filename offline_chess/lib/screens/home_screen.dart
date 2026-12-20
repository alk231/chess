import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/game_settings.dart';
import '../providers/game_state_provider.dart';
import 'game_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Difficulty _difficulty = Difficulty.medium;
  PlayerColor _color = PlayerColor.white;

  Future<void> _startGame() async {
    final state = ref.read(gameProvider);
    await state.startNewGame(color: _color, selectedDifficulty: _difficulty);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
  }

  Future<void> _resumeGame() async {
    await ref.read(gameProvider).resumeSavedGame();
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Offline Chess',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.sports_esports_outlined,
                  size: 74,
                  color: Color(0xFF2E6B55),
                ),
                const SizedBox(height: 15),
                const Text(
                  'Your next move starts here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 34),
                DropdownButtonFormField<Difficulty>(
                  initialValue: _difficulty,
                  decoration: const InputDecoration(
                    labelText: 'Difficulty',
                    border: OutlineInputBorder(),
                  ),
                  items: Difficulty.values
                      .map(
                        (difficulty) => DropdownMenuItem(
                          value: difficulty,
                          child: Text(difficulty.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    if (value != null) _difficulty = value;
                  }),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<PlayerColor>(
                  initialValue: _color,
                  decoration: const InputDecoration(
                    labelText: 'Play as',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: PlayerColor.white,
                      child: Text('White'),
                    ),
                    DropdownMenuItem(
                      value: PlayerColor.black,
                      child: Text('Black'),
                    ),
                    DropdownMenuItem(
                      value: PlayerColor.random,
                      child: Text('Random'),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    if (value != null) _color = value;
                  }),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: state.isThinking ? null : _startGame,
                  icon: const Icon(Icons.play_arrow),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 13),
                    child: Text('Play', style: TextStyle(fontSize: 17)),
                  ),
                ),
                if (state.hasSavedGame) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _resumeGame,
                    icon: const Icon(Icons.replay),
                    label: const Text('Resume saved game'),
                  ),
                ],
                if (state.error != null) ...[
                  const SizedBox(height: 14),
                  Text(state.error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 18),
                const Text(
                  'Free to play. No account or internet required.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
