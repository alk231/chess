import 'package:flutter/material.dart';
import 'package:chess/chess.dart' as chess;

import '../../data/opening_catalog.dart';
import '../../models/game_settings.dart';
import '../../core/theme/app_page_route.dart';
import '../../widgets/chess_board.dart';

class OpeningsScreen extends StatefulWidget {
  const OpeningsScreen({super.key});

  @override
  State<OpeningsScreen> createState() => _OpeningsScreenState();
}

class _OpeningsScreenState extends State<OpeningsScreen> {
  final _query = TextEditingController();
  late final Future<List<OpeningData>> _catalog = loadOpeningCatalog();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Openings')),
      body: FutureBuilder<List<OpeningData>>(
        future: _catalog,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load opening catalog: ${snapshot.error}',
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final query = _query.text.toLowerCase();
          final filtered = snapshot.data!
              .where(
                (opening) =>
                    opening.eco.toLowerCase().contains(query) ||
                    opening.name.toLowerCase().contains(query),
              )
              .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Search ECO or opening',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final opening = filtered[index];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        title: Text(
                          opening.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text('${opening.eco}  ·  ${opening.moves}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          showDragHandle: true,
                          builder: (_) => Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opening.name,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 12),
                                Text(opening.moves),
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    Navigator.of(context).push(
                                      AppPageRoute<void>(
                                        builder: (_) => OpeningPracticeScreen(
                                          opening: opening,
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text('Practice this opening'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class OpeningPracticeScreen extends StatefulWidget {
  const OpeningPracticeScreen({required this.opening, super.key});

  final OpeningData opening;

  @override
  State<OpeningPracticeScreen> createState() => _OpeningPracticeScreenState();
}

class _OpeningPracticeScreenState extends State<OpeningPracticeScreen> {
  final chess.Chess _game = chess.Chess();
  late final List<String> _line;
  int _lineIndex = 0;
  String? _selected;
  String _message = 'Play the opening line';
  bool _shake = false;

  @override
  void initState() {
    super.initState();
    _line = _parseLine(widget.opening.moves);
  }

  List<String> _parseLine(String text) {
    return text
        .replaceAll(RegExp(r'\d+\.(\.\.)?'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .split(' ')
        .where((move) => move.isNotEmpty)
        .toList();
  }

  Future<void> _square(String square) async {
    if (_selected == null) {
      final piece = _game.get(square);
      if (piece != null) setState(() => _selected = square);
      return;
    }
    final from = _selected!;
    setState(() => _selected = null);
    if (_lineIndex >= _line.length) return;
    final candidates = _game
        .moves({'square': from, 'asObjects': true})
        .cast<chess.Move>()
        .where((move) => move.toAlgebraic == square)
        .toList();
    if (candidates.isEmpty) return;
    final expectedSan = _line[_lineIndex];
    final matching = candidates.where((move) {
      final probe = _game.copy();
      return probe.move(move) &&
          probe.getHistory().isNotEmpty &&
          (probe.getHistory().last as String) == expectedSan;
    }).toList();
    if (matching.isEmpty) {
      setState(() {
        _shake = true;
        _message = 'Deviation. The line continues with $expectedSan.';
      });
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted) setState(() => _shake = false);
      return;
    }
    _game.move(expectedSan);
    setState(() {
      _lineIndex++;
      _message = _lineIndex >= _line.length ? 'Opening complete' : 'Good move';
    });
    if (_lineIndex < _line.length) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      _game.move(_line[_lineIndex]);
      if (!mounted) return;
      setState(() {
        _lineIndex++;
        _message = _lineIndex >= _line.length
            ? 'Opening complete'
            : 'Your turn';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.opening.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AnimatedScale(
            scale: _shake ? 0.96 : 1,
            duration: const Duration(milliseconds: 220),
            child: ChessBoard(
              game: _game,
              flipped: false,
              enabled: true,
              selectedSquare: _selected,
              legalTargets: _selected == null
                  ? const []
                  : _game
                        .moves({'square': _selected, 'asObjects': true})
                        .cast<chess.Move>()
                        .map((move) => move.toAlgebraic)
                        .toList(),
              lastMove: null,
              hintFrom: null,
              hintTo: null,
              showLegalMoves: true,
              theme: BoardTheme.forest,
              pieceSet: 'Cburnett',
              onSquare: _square,
              onMove: (from, to) async {
                setState(() => _selected = from);
                await _square(to);
              },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Line',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(widget.opening.moves),
                  const SizedBox(height: 12),
                  Text(_message),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
