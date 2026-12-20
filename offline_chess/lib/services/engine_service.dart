import 'dart:async';

import 'package:stockfish/stockfish.dart';

class EngineSearchResult {
  const EngineSearchResult({
    required this.bestMove,
    required this.scoreWhiteCentipawns,
    this.lines = const [],
  });

  final String? bestMove;
  final int? scoreWhiteCentipawns;
  final List<EngineLine> lines;
}

class EngineLine {
  const EngineLine({
    required this.move,
    required this.scoreWhiteCentipawns,
    required this.pv,
  });

  final String move;
  final int scoreWhiteCentipawns;
  final String pv;
}

class EngineService {
  Stockfish? _engine;
  StreamSubscription<String>? _outputSubscription;
  Completer<EngineSearchResult>? _activeSearch;
  int? _latestScore;
  final List<EngineLine> _latestLines = [];
  bool _activeFenTurnIsWhite = true;
  Future<void> _queue = Future<void>.value();

  Future<void> initialize() async {
    if (_engine != null) return;
    final engine = await stockfishAsync();
    _engine = engine;
    _outputSubscription = engine.stdout.listen(_handleOutput);
  }

  void setDifficulty(dynamic difficulty) {
    final engine = _engine;
    if (engine == null) return;
    // The enum exposes either Elo or Skill Level callers. Maximum strength
    // uses Stockfish's own default search without a limit.
    final name = difficulty.toString().split('.').last;
    if (name == 'maximum') {
      engine.stdin = 'setoption name UCI_LimitStrength value false';
    } else {
      engine.stdin = 'setoption name UCI_LimitStrength value true';
      final ratings = <String, int>{
        'beginner': 1320,
        'easy': 1500,
        'medium': 1800,
        'hard': 2200,
        'expert': 2600,
      };
      engine.stdin = 'setoption name UCI_Elo value ${ratings[name] ?? 1800}';
      engine.stdin = 'setoption name Hash value 32';
      engine.stdin = 'setoption name Threads value 1';
    }
  }

  Future<void> stop() async {
    _engine?.stdin = 'stop';
  }

  void _handleOutput(String line) {
    final pvMatch = RegExp(
      r'\bmultipv (\d+).*?\bdepth (\d+).*?\bscore (cp (-?\d+)|mate (-?\d+)).*?\bpv (.+)$',
    ).firstMatch(line);
    if (pvMatch != null) {
      final pv = pvMatch.group(6)?.trim();
      final cpText = pvMatch.group(4);
      final mateText = pvMatch.group(5);
      int score = 0;
      if (cpText != null) {
        score = int.tryParse(cpText) ?? 0;
      } else if (mateText != null) {
        final mate = int.tryParse(mateText) ?? 0;
        score = mate >= 0 ? 10000 - mate : -10000 - mate;
      }
      if (_activeFenTurnIsWhite == false) score = -score;
      if (pv != null) {
        final move = pv.split(RegExp(r'\s+')).first;
        final lineIndex = int.tryParse(pvMatch.group(1) ?? '1') ?? 1;
        final engineLine = EngineLine(
          move: move,
          scoreWhiteCentipawns: score,
          pv: pv,
        );
        while (_latestLines.length < lineIndex) {
          _latestLines.add(engineLine);
        }
        if (lineIndex > 0 && lineIndex <= _latestLines.length) {
          _latestLines[lineIndex - 1] = engineLine;
        }
      }
    }
    final scoreMatch = RegExp(r'\bscore cp (-?\d+)').firstMatch(line);
    if (scoreMatch != null) {
      _latestScore = int.tryParse(scoreMatch.group(1)!);
    }
    if (line.startsWith('bestmove ')) {
      final move = line.split(RegExp(r'\s+'))[1];
      final active = _activeSearch;
      if (active != null && !active.isCompleted) {
        active.complete(
          EngineSearchResult(
            bestMove: move == '(none)' || move == '0000' ? null : move,
            scoreWhiteCentipawns: _latestScore == null
                ? null
                : _activeFenTurnIsWhite
                ? _latestScore
                : -_latestScore!,
            lines: List<EngineLine>.unmodifiable(_latestLines),
          ),
        );
      }
    }
  }

  Future<EngineSearchResult> _search(
    String fen, {
    int? skillLevel,
    int? moveTimeMs,
    int? depth,
  }) {
    final result = Completer<EngineSearchResult>();
    _activeFenTurnIsWhite =
        fen.split(' ').length > 1 && fen.split(' ')[1] == 'w';
    _queue = _queue
        .then((_) async {
          await initialize();
          final engine = _engine!;
          engine.stdin = 'stop';
          engine.stdin = 'setoption name MultiPV value 3';
          _latestScore = null;
          _latestLines.clear();
          _activeSearch = result;
          if (skillLevel != null) {
            engine.stdin = 'setoption name Skill Level value $skillLevel';
          }
          engine.stdin = 'position fen $fen';
          engine.stdin = depth != null
              ? 'go depth $depth'
              : 'go movetime $moveTimeMs';
          try {
            await result.future.timeout(const Duration(seconds: 20));
          } on TimeoutException {
            _activeSearch = null;
            if (!result.isCompleted) {
              result.completeError(
                StateError('The chess engine did not finish its search.'),
              );
            }
            throw StateError('The chess engine did not finish its search.');
          } finally {
            if (identical(_activeSearch, result)) _activeSearch = null;
          }
        })
        .catchError((Object error) {
          if (!result.isCompleted) result.completeError(error);
        });
    return result.future;
  }

  Future<EngineSearchResult> findBestMove(
    String fen, {
    required int skillLevel,
    required int moveTimeMs,
  }) => _search(fen, skillLevel: skillLevel, moveTimeMs: moveTimeMs);

  Future<int?> evaluate(String fen) async =>
      (await _search(fen, depth: 10)).scoreWhiteCentipawns;

  Future<EngineSearchResult> searchAtDepth(String fen, {int depth = 14}) =>
      _search(fen, depth: depth);

  Future<void> dispose() async {
    await _outputSubscription?.cancel();
    _outputSubscription = null;
    final engine = _engine;
    _engine = null;
    engine?.dispose();
  }
}
