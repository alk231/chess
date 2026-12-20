import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess/chess.dart' as chess;

import 'dart:async';

import '../../data/puzzle_catalog.dart';
import '../../data/puzzle_catalog_loader.dart';
import '../../models/game_settings.dart';
import '../../widgets/chess_board.dart';

class PuzzleScreen extends ConsumerStatefulWidget {
  const PuzzleScreen({super.key});

  @override
  ConsumerState<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends ConsumerState<PuzzleScreen> {
  int _rating = 1200;
  int _streak = 0;
  int _index = 0;
  int _solutionIndex = 0;
  List<PuzzleData> _puzzles = puzzleCatalog;
  String? _catalogMessage;
  String _mode = 'Rated';
  int _stormSeconds = 180;
  int _stormBest = 0;
  int _stormSolved = 0;
  Timer? _stormTimer;
  chess.Chess _game = chess.Chess();
  String? _selectedSquare;
  String? _message;
  bool _shake = false;
  String? _hintSquare;
  String? _hintTarget;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    try {
      final loaded = await loadBundledPuzzleCatalog();
      if (loaded.isNotEmpty) {
        _puzzles = loaded;
      } else {
        _catalogMessage = 'Puzzle asset is empty; using the starter set.';
      }
    } on FlutterError {
      _catalogMessage = 'Using the built-in starter set. Import a Lichess puzzle CSV to bundle more puzzles.';
    }
    if (!mounted) return;
    setState(() {
      _rating = preferences.getInt('puzzle_rating') ?? 1200;
      _streak = preferences.getInt('puzzle_streak') ?? 0;
      _stormBest = preferences.getInt('storm_best') ?? 0;
    });
    _loadPuzzle();
  }

  void _loadPuzzle() {
    _game = chess.Chess();
    _message = null;
    _selectedSquare = null;
    _hintSquare = null;
    _hintTarget = null;
    final puzzle = _puzzles[_index % _puzzles.length];
    if (!_game.load(puzzle.fen)) {
      _game = chess.Chess();
      _message = 'This puzzle position could not be loaded.';
      return;
    }
    _solutionIndex = 0;
    final setupMove = puzzle.setupMove;
    if (setupMove != null && !_playUci(setupMove)) {
      _message = 'This puzzle setup move could not be loaded.';
    }
  }

  bool _playUci(String uci) {
    if (uci.length < 4) return false;
    final move = <String, String>{
      'from': uci.substring(0, 2),
      'to': uci.substring(2, 4),
    };
    if (uci.length > 4) move['promotion'] = uci[4];
    return _game.move(move) != false;
  }

  void _startStorm() {
    _stormTimer?.cancel();
    setState(() {
      _mode = 'Storm';
      _stormSeconds = 180;
      _stormSolved = 0;
    });
    _stormTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _stormSeconds--;
      });
      if (_stormSeconds <= 0) unawaited(_finishStorm());
    });
  }

  Future<void> _finishStorm() async {
    if (_mode != 'Storm' || _stormTimer == null) return;
    _stormTimer?.cancel();
    _stormTimer = null;
    if (_stormSolved > _stormBest) {
      _stormBest = _stormSolved;
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt('storm_best', _stormBest);
    }
    if (mounted) {
      setState(() => _message = 'Storm complete · $_stormSolved solved');
    }
  }

  @override
  void dispose() {
    _stormTimer?.cancel();
    super.dispose();
  }

  Future<void> _square(String square) async {
    if (_mode == 'Storm' && _stormTimer == null) return;
    final puzzle = _puzzles[_index % _puzzles.length];
    if (_selectedSquare == null) {
      final piece = _game.get(square);
      if (piece != null && piece.color == _game.turn) {
        setState(() => _selectedSquare = square);
      }
      return;
    }
    final from = _selectedSquare!;
    final expectedMove = _solutionIndex < puzzle.solution.length
        ? puzzle.solution[_solutionIndex]
        : '';
    final promotion = expectedMove.length > 4 ? expectedMove[4] : null;
    final uci = '$from$square${promotion ?? ''}';
    final success =
        _solutionIndex < puzzle.solution.length && expectedMove == uci;
    if (!success) {
      setState(() {
        _shake = true;
        _message = 'Not quite. Retry or show the solution.';
        _selectedSquare = null;
        _streak = 0;
      });
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted) setState(() => _shake = false);
      final preferences = await SharedPreferences.getInstance();
      setState(() => _rating = (_rating - 12).clamp(100, 3000));
      await preferences.setInt('puzzle_rating', _rating);
      await preferences.setInt('puzzle_streak', 0);
      if (_mode == 'Storm') await _finishStorm();
      return;
    }
    final move = <String, String>{'from': from, 'to': square};
    if (promotion != null) move['promotion'] = promotion;
    if (_game.move(move) == false) return;
    _solutionIndex++;
    if (_solutionIndex < puzzle.solution.length) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      final reply = puzzle.solution[_solutionIndex];
      if (!_playUci(reply)) {
        setState(
          () => _message = 'Puzzle line is invalid. Try another puzzle.',
        );
        return;
      }
      _solutionIndex++;
      if (_solutionIndex < puzzle.solution.length) {
        setState(() => _message = 'Correct. Find the next move.');
        return;
      }
    }
    setState(() {
      _message = 'Correct';
      _selectedSquare = null;
    });
    await _answer(true);
  }

  void _showHint() {
    final puzzle = _puzzles[_index % _puzzles.length];
    if (_solutionIndex >= puzzle.solution.length) return;
    final solution = puzzle.solution[_solutionIndex];
    setState(() {
      if (_hintSquare == null) {
        _hintSquare = solution.substring(0, 2);
        _message = 'Move the highlighted piece';
      } else {
        _hintTarget = solution.substring(2, 4);
        _message = 'Move to the highlighted square';
      }
    });
  }

  Future<void> _answer(bool correct) async {
    final preferences = await SharedPreferences.getInstance();
    setState(() {
      _rating += correct ? 8 : -12;
      _streak = correct ? _streak + 1 : 0;
      if (correct) _stormSolved++;
      if (_mode == 'Storm' && correct) _stormSeconds += 2;
      _index = (_index + 1) % _puzzles.length;
      _loadPuzzle();
    });
    await preferences.setInt('puzzle_rating', _rating);
    await preferences.setInt('puzzle_streak', _streak);
  }

  @override
  Widget build(BuildContext context) {
    final puzzle = _puzzles[_index % _puzzles.length];
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Puzzles')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_catalogMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _catalogMessage!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Rated', label: Text('Rated')),
              ButtonSegment(value: 'Themes', label: Text('Themes')),
              ButtonSegment(value: 'Streak', label: Text('Streak')),
              ButtonSegment(value: 'Storm', label: Text('Storm')),
            ],
            selected: {_mode},
            onSelectionChanged: (selection) {
              final mode = selection.first;
              if (mode == 'Storm') {
                _startStorm();
              } else {
                setState(() {
                  _stormTimer?.cancel();
                  _mode = mode;
                });
              }
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _Metric('Rating', '$_rating', Icons.extension)),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(
                  _mode == 'Storm' ? 'Time' : 'Streak',
                  _mode == 'Storm' ? '$_stormSeconds s' : '$_streak',
                  _mode == 'Storm' ? Icons.timer : Icons.local_fire_department,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_mode == 'Storm')
            Text(
              'Best: $_stormBest  ·  Solved: $_stormSolved',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge,
            ),
          if (_mode == 'Storm') const SizedBox(height: 8),
          AnimatedScale(
            scale: _shake ? 0.96 : 1,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: RepaintBoundary(
              child: ChessBoard(
                game: _game,
                flipped: _game.turn == chess.Color.BLACK,
                enabled: true,
                selectedSquare: _selectedSquare,
                legalTargets: _selectedSquare == null
                    ? const []
                    : _game
                          .moves({'square': _selectedSquare, 'asObjects': true})
                          .cast<chess.Move>()
                          .map((move) => move.toAlgebraic)
                          .toList(),
                lastMove: null,
                hintFrom: _hintSquare,
                hintTo: _hintTarget,
                showLegalMoves: true,
                theme: BoardTheme.forest,
                pieceSet: 'Cburnett',
                onSquare: _square,
                onMove: (from, to) async {
                  setState(() => _selectedSquare = from);
                  await _square(to);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(puzzle.theme, style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Text(
                    puzzle.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(_message ?? 'Find the best move'),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showHint,
                          icon: const Icon(Icons.lightbulb_outline),
                          label: const Text('Hint'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            final solution = puzzle.solution.first;
                            setState(() {
                              _hintSquare = solution.substring(0, 2);
                              _hintTarget = solution.substring(2, 4);
                              _message =
                                  'Solution: ${solution.substring(0, 2)}-${solution.substring(2, 4)}';
                            });
                          },
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Solution'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.icon);

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
