import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/game_settings.dart';
import '../providers/game_state_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameProvider);
    final settings = state.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const ListTile(title: Text('Profile')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextFormField(
              initialValue: settings.playerName,
              decoration: const InputDecoration(
                labelText: 'Player name',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) =>
                  state.updateSettings(settings.copyWith(playerName: value)),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: List.generate(6, (index) {
                final selected = settings.avatar == index;
                return ChoiceChip(
                  label: CircleAvatar(
                    radius: 16,
                    child: Text(['A', 'B', 'C', 'D', 'E', 'F'][index]),
                  ),
                  selected: selected,
                  onSelected: (_) =>
                      state.updateSettings(settings.copyWith(avatar: index)),
                );
              }),
            ),
          ),
          const ListTile(title: Text('Appearance')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Light')),
                ButtonSegment(value: 1, label: Text('Dark')),
                ButtonSegment(value: 2, label: Text('System')),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) => state.updateSettings(
                settings.copyWith(themeMode: selection.first),
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Sound'),
            subtitle: const Text('Play sounds for game actions'),
            value: settings.soundOn,
            onChanged: (value) =>
                state.updateSettings(settings.copyWith(soundOn: value)),
          ),
          SwitchListTile(
            title: const Text('Show legal moves'),
            subtitle: const Text(
              'Highlight available squares after selecting a piece',
            ),
            value: settings.showLegalMoves,
            onChanged: (value) =>
                state.updateSettings(settings.copyWith(showLegalMoves: value)),
          ),
          const ListTile(title: Text('Board theme')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<BoardTheme>(
              segments: const [
                ButtonSegment(value: BoardTheme.forest, label: Text('Green')),
                ButtonSegment(value: BoardTheme.wood, label: Text('Wood')),
                ButtonSegment(value: BoardTheme.ocean, label: Text('Ocean')),
                ButtonSegment(value: BoardTheme.slate, label: Text('Slate')),
                ButtonSegment(value: BoardTheme.purple, label: Text('Purple')),
              ],
              selected: {settings.boardTheme},
              onSelectionChanged: (selection) => state.updateSettings(
                settings.copyWith(boardTheme: selection.first),
              ),
            ),
          ),
          const ListTile(title: Text('Piece set')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Classic', label: Text('Glyphs')),
                ButtonSegment(value: 'Cburnett', label: Text('Cburnett')),
                ButtonSegment(value: 'Merida', label: Text('Merida')),
              ],
              selected: {settings.pieceSet},
              onSelectionChanged: (selection) => state.updateSettings(
                settings.copyWith(pieceSet: selection.first),
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Haptic feedback'),
            value: settings.hapticsOn,
            onChanged: (value) =>
                state.updateSettings(settings.copyWith(hapticsOn: value)),
          ),
          SwitchListTile(
            title: const Text('Board coordinates'),
            value: settings.coordinatesOn,
            onChanged: (value) =>
                state.updateSettings(settings.copyWith(coordinatesOn: value)),
          ),
          SwitchListTile(
            title: const Text('Automatic queen promotion'),
            value: settings.autoQueen,
            onChanged: (value) =>
                state.updateSettings(settings.copyWith(autoQueen: value)),
          ),
          SwitchListTile(
            title: const Text('Evaluation bar'),
            value: settings.showEvaluationBar,
            onChanged: (value) => state.updateSettings(
              settings.copyWith(showEvaluationBar: value),
            ),
          ),
          const AboutListTile(
            applicationName: 'Offline Chess',
            applicationVersion: '1.0.0',
            applicationLegalese:
                'Offline Chess. Stockfish is open-source engine software.',
          ),
        ],
      ),
    );
  }
}
