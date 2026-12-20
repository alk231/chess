import 'dart:math';

import 'package:chess/chess.dart' as chess;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/commentary_entry.dart';
import '../models/game_settings.dart';
import '../services/commentary_service.dart';
import '../services/engine_service.dart';
import '../services/hint_service.dart';
import '../services/storage_service.dart';
import '../data/local_database.dart';
import '../services/feedback_service.dart';
import '../core/analysis_logic.dart';

import 'dart:async';

final gameProvider = ChangeNotifierProvider<GameStateProvider>(
  (ref) => GameStateProvider(),
);

class GameStateProvider extends ChangeNotifier {
  final EngineService _engine = EngineService();
  final StorageService _storage = StorageService();
  final CommentaryService _commentaryService = CommentaryService();

  chess.Chess game = chess.Chess();
  GameSettings settings = const GameSettings();
  Difficulty difficulty = Difficulty.medium;
  chess.Color playerColor = chess.Color.WHITE;
  bool isThinking = false;
  bool gameOver = false;
  bool hasSavedGame = false;
  bool flipped = false;
  String? result;
  String? error;
  String? selectedSquare;
  String? hintFrom;
  String? hintTo;
  String? hintSentence;
  Map<String, dynamic>? lastMove;
  final List<CommentaryEntry> commentary = [];
  final List<int> _moveLosses = [];
  Timer? _clockTimer;
  Duration whiteTime = const Duration(minutes: 10);
  Duration blackTime = const Duration(minutes: 10);
  bool _clockPaused = false;

  bool get canUndo => !isThinking && !gameOver && game.getHistory().length >= 2;
  bool get isPlayersTurn => game.turn == playerColor;
  Duration get activeClock =>
      game.turn == chess.Color.WHITE ? whiteTime : blackTime;

  void startClocks(Duration duration) {
    whiteTime = duration;
    blackTime = duration;
    _clockPaused = false;
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_clockPaused || gameOver) return;
      if (game.turn == chess.Color.WHITE) {
        if (whiteTime.inSeconds <= 0) {
          gameOver = true;
          result = 'Black wins on time';
          _clockPaused = true;
          notifyListeners();
          return;
        }
        whiteTime -= const Duration(seconds: 1);
      } else {
        if (blackTime.inSeconds <= 0) {
          gameOver = true;
          result = 'White wins on time';
          _clockPaused = true;
          notifyListeners();
          return;
        }
        blackTime -= const Duration(seconds: 1);
      }
      notifyListeners();
    });
  }

  void pauseClocks() {
    _clockPaused = true;
  }

  void resumeClocks() {
    _clockPaused = false;
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _engine.dispose();
    super.dispose();
  }

  Future<void> loadPreferencesAndSavedGame() async {
    try {
      settings = await _storage.loadSettings();
      final saved = await _storage.loadGame();
      hasSavedGame = saved != null;
      notifyListeners();
    } catch (exception) {
      error = 'Could not load saved settings: $exception';
      notifyListeners();
    }
  }

  Future<void> startNewGame({
    required PlayerColor color,
    required Difficulty selectedDifficulty,
    Duration timePerSide = const Duration(minutes: 10),
  }) async {
    difficulty = selectedDifficulty;
    playerColor = switch (color) {
      PlayerColor.white => chess.Color.WHITE,
      PlayerColor.black => chess.Color.BLACK,
      PlayerColor.random =>
        Random().nextBool() ? chess.Color.WHITE : chess.Color.BLACK,
    };
    flipped = playerColor == chess.Color.BLACK;
    game = chess.Chess();
    commentary.clear();
    _moveLosses.clear();
    _moveLosses.clear();
    result = null;
    error = null;
    gameOver = false;
    lastMove = null;
    _clearHint();
    hasSavedGame = true;
    notifyListeners();
    startClocks(timePerSide);

    try {
      await _engine.initialize();
      await _persist();
      if (playerColor == chess.Color.BLACK) {
        await _playEngineMove();
      }
    } catch (exception) {
      _reportError(exception);
    }
  }

  Future<void> resumeSavedGame() async {
    final saved = await _storage.loadGame();
    if (saved == null) return;
    try {
      game = chess.Chess();
      commentary.clear();
      result = null;
      gameOver = false;
      error = null;
      playerColor = saved['playerColor'] == 'BLACK'
          ? chess.Color.BLACK
          : chess.Color.WHITE;
      flipped = playerColor == chess.Color.BLACK;
      difficulty = Difficulty.values.firstWhere(
        (value) => value.name == saved['difficulty'],
        orElse: () => Difficulty.medium,
      );
      final moves = (saved['moves'] as List).cast<String>();
      for (final san in moves) {
        if (!game.move(san)) {
          throw FormatException('Could not restore saved move "$san".');
        }
      }
      final history = game.getHistory({'verbose': true});
      if (history.isNotEmpty) {
        lastMove = Map<String, dynamic>.from(history.last as Map);
      }
      hasSavedGame = true;
      await _engine.initialize();
      startClocks(const Duration(minutes: 10));
      notifyListeners();
      if (!game.game_over && !isPlayersTurn) await _playEngineMove();
    } catch (exception) {
      _reportError(exception);
    }
  }

  Future<void> makePlayerMove(
    String from,
    String to, {
    String? promotion,
  }) async {
    if (isThinking || gameOver || !isPlayersTurn) return;
    error = null;
    _clearHint();
    final beforeFen = game.fen;
    final moveMap = <String, dynamic>{'from': from, 'to': to};
    if (promotion != null) {
      moveMap['promotion'] = promotion;
    }
    final moved = game.move(moveMap);
    if (!moved) return;

    final played = _latestHistoryMove();
    lastMove = played;
    await FeedbackService.instance.move(
      capture: played['captured'] != null,
      check: game.in_check,
      haptics: settings.hapticsOn,
      sound: settings.soundOn,
    );
    _addCommentary(
      played,
      null,
      null,
      moverIsWhite: playerColor == chess.Color.WHITE,
    );
    final movedPly = game.getHistory().length;
    unawaited(_analyzeMove(played, beforeFen, movedPly));
    selectedSquare = null;
    notifyListeners();
    await _persist();

    if (game.game_over) {
      await _finishGame();
      notifyListeners();
      return;
    }

    isThinking = true;
    notifyListeners();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 420));
      await _engine.initialize();
      await _engine.stop();
      _engine.setDifficulty(difficulty);
      final engineResult = await _engine.findBestMove(
        game.fen,
        skillLevel: difficulty.skillLevel,
        moveTimeMs: difficulty.moveTimeMs,
      );
      final uci = engineResult.bestMove;
      if (uci == null) {
        await _finishGame();
      } else {
        final beforeEngineFen = game.fen;
        await _applyEngineUci(uci);
        unawaited(
          _analyzeMove(
            _latestHistoryMove(),
            beforeEngineFen,
            game.getHistory().length,
          ),
        );
        await FeedbackService.instance.move(
          check: game.in_check,
          haptics: settings.hapticsOn,
          sound: settings.soundOn,
        );
        _addCommentary(
          _latestHistoryMove(),
          null,
          null,
          moverIsWhite: playerColor != chess.Color.WHITE,
        );
        if (game.game_over) {
          await _finishGame();
        } else {
          await _persist();
        }
      }
    } catch (exception) {
      _reportError(exception);
    } finally {
      isThinking = false;
      notifyListeners();
    }
  }

  void selectSquare(String square) {
    if (isThinking || gameOver || !isPlayersTurn) return;
    final piece = game.get(square);
    selectedSquare = piece != null && piece.color == playerColor
        ? square
        : null;
    notifyListeners();
  }

  List<String> legalTargets(String square) {
    return game
        .moves({'square': square, 'asObjects': true})
        .cast<chess.Move>()
        .map((move) => move.toAlgebraic)
        .toSet()
        .toList();
  }

  Future<void> moveTo(
    String square, {
    Future<String?> Function()? choosePromotion,
  }) async {
    final from = selectedSquare;
    if (from == null) {
      selectSquare(square);
      return;
    }
    if (!legalTargets(from).contains(square)) {
      selectSquare(square);
      return;
    }
    final candidates = game
        .moves({'square': from, 'asObjects': true})
        .where(
          (move) => move.fromAlgebraic == from && move.toAlgebraic == square,
        )
        .toList();
    final needsPromotion = candidates.any((move) => move.promotion != null);
    final promotion = needsPromotion && choosePromotion != null
        ? await choosePromotion()
        : null;
    if (needsPromotion && promotion == null) {
      return;
    }
    await makePlayerMove(from, square, promotion: promotion);
  }

  Future<void> undo() async {
    if (!canUndo) return;
    game.undo();
    game.undo();
    final history = game.getHistory({'verbose': true});
    lastMove = history.isEmpty
        ? null
        : Map<String, dynamic>.from(history.last as Map);
    if (commentary.length >= 2) {
      commentary.removeRange(commentary.length - 2, commentary.length);
    }
    selectedSquare = null;
    _clearHint();
    await _persist();
    notifyListeners();
  }

  Future<void> requestHint() async {
    if (isThinking || gameOver || !isPlayersTurn) return;
    isThinking = true;
    error = null;
    _clearHint();
    notifyListeners();
    try {
      await _engine.initialize();
      final hint = await HintService(_engine).hint(game);
      if (hint != null) {
        hintFrom = hint.from;
        hintTo = hint.to;
        hintSentence = hint.sentence;
      }
    } catch (exception) {
      _reportError(exception);
    } finally {
      isThinking = false;
      notifyListeners();
    }
  }

  Future<void> resign() async {
    if (gameOver || isThinking) return;
    result = playerColor == chess.Color.WHITE
        ? 'Black wins by resignation'
        : 'White wins by resignation';
    gameOver = true;
    _clockPaused = true;
    await _storage.clearGame();
    hasSavedGame = false;
    await LocalDatabase.instance.saveGame(
      result: result!,
      difficulty: difficulty.label,
      playerColor: playerColor.name,
      sanMoves: game.getHistory().cast<String>(),
      accuracy: accuracyFromCentipawnLoss(_moveLosses),
    );
    notifyListeners();
  }

  Future<bool> offerDraw() async {
    if (gameOver || game.getHistory().length < 60) return false;
    await _engine.initialize();
    await _engine.stop();
    final evaluation = await _engine
        .evaluate(game.fen)
        .timeout(const Duration(seconds: 5));
    if (evaluation != null && evaluation.abs() <= 50) {
      gameOver = true;
      result = 'Draw by agreement';
      _clockPaused = true;
      await _storage.clearGame();
      hasSavedGame = false;
      await LocalDatabase.instance.saveGame(
        result: result!,
        difficulty: difficulty.label,
        playerColor: playerColor.name,
        sanMoves: game.getHistory().cast<String>(),
        accuracy: accuracyFromCentipawnLoss(_moveLosses),
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<EngineSearchResult> analyzeFen(String fen, {int depth = 14}) async {
    await _engine.initialize();
    await _engine.stop();
    return _engine.searchAtDepth(fen, depth: depth);
  }

  Future<void> updateSettings(GameSettings updated) async {
    settings = updated;
    notifyListeners();
    await _storage.saveSettings(updated);
  }

  void toggleBoard() {
    flipped = !flipped;
    notifyListeners();
  }

  Future<void> _playEngineMove() async {
    if (gameOver || game.game_over) return;
    isThinking = true;
    notifyListeners();
    try {
      await _engine.initialize();
      await _engine.stop();
      _engine.setDifficulty(difficulty);
      final response = await _engine.findBestMove(
        game.fen,
        skillLevel: difficulty.skillLevel,
        moveTimeMs: difficulty.moveTimeMs,
      );
      final uci = response.bestMove;
      if (uci == null) {
        await _finishGame();
        return;
      }
      final before = response.scoreWhiteCentipawns;
      await _applyEngineUci(uci);
      final after = await _engine.evaluate(game.fen);
      _addCommentary(
        _latestHistoryMove(),
        before,
        after,
        moverIsWhite: playerColor != chess.Color.WHITE,
      );
      if (game.game_over) {
        await _finishGame();
      } else {
        await _persist();
      }
    } finally {
      isThinking = false;
      notifyListeners();
    }
  }

  Future<void> _applyEngineUci(String uci) async {
    final from = uci.substring(0, 2);
    final to = uci.substring(2, 4);
    final promotion = uci.length > 4 ? uci[4] : null;
    final moveMap = <String, dynamic>{'from': from, 'to': to};
    if (promotion != null) {
      moveMap['promotion'] = promotion;
    }
    if (!game.move(moveMap)) {
      throw StateError('The engine suggested an illegal move ($uci).');
    }
    lastMove = _latestHistoryMove();
  }

  Map<String, dynamic> _latestHistoryMove() {
    final history = game.getHistory({'verbose': true});
    if (history.isEmpty) {
      throw StateError('Move history is unexpectedly empty.');
    }
    return Map<String, dynamic>.from(history.last as Map);
  }

  Future<void> _analyzeMove(
    Map<String, dynamic> move,
    String beforeFen,
    int ply,
  ) async {
    try {
      await _engine.initialize();
      await _engine.stop();
      final before = await _engine.evaluate(beforeFen);
      final after = await _engine.evaluate(game.fen);
      final moverIsWhite = ply.isOdd;
      final loss = before == null || after == null
          ? 0
          : moverIsWhite
          ? (before - after).clamp(0, 9999).toInt()
          : (after - before).clamp(0, 9999).toInt();
      _moveLosses.add(loss);
      final entry = _commentaryService.create(
        move: move,
        beforeWhiteCp: before,
        afterWhiteCp: after,
        moverIsWhite: moverIsWhite,
        ply: ply,
        bestMoveCp: null,
      );
      final index = commentary.indexWhere((item) => item.ply == ply);
      if (index >= 0) {
        commentary[index] = entry;
        notifyListeners();
      }
      if (entry.label == 'Mistake' || entry.label == 'Blunder') {
        await LocalDatabase.instance.saveWeakSpot(
          fen: beforeFen,
          playedMove: move['san'] as String? ?? '',
          bestMove: move['from'] != null && move['to'] != null
              ? '${move['from']}${move['to']}'
              : '',
          phase: ply < 20
              ? 'opening'
              : ply < 50
              ? 'middlegame'
              : 'endgame',
          tactic: entry.label == 'Blunder'
              ? 'missed material'
              : 'positional error',
          classification: entry.label,
        );
      }
    } catch (_) {
      // Low-priority commentary must never interrupt play or surface an error.
    }
  }

  void _addCommentary(
    Map<String, dynamic> move,
    int? before,
    int? after, {
    required bool moverIsWhite,
  }) {
    final history = game.getHistory();
    final ply = history.length;
    commentary.add(
      _commentaryService.create(
        move: move,
        beforeWhiteCp: before,
        afterWhiteCp: after,
        moverIsWhite: moverIsWhite,
        ply: ply,
        bestMoveCp: null,
      ),
    );
    notifyListeners();
  }

  Future<void> _finishGame() async {
    gameOver = true;
    if (game.in_checkmate) {
      final winner = game.turn == chess.Color.WHITE ? 'Black' : 'White';
      result = '$winner wins by checkmate';
    } else if (game.in_stalemate) {
      result = 'Draw by stalemate';
    } else if (game.insufficient_material) {
      result = 'Draw by insufficient material';
    } else if (game.in_threefold_repetition) {
      result = 'Draw by threefold repetition';
    } else if (game.half_moves >= 100) {
      result = 'Draw by the fifty-move rule';
    } else {
      result = 'Draw';
    }
    await _storage.clearGame();
    hasSavedGame = false;
    _clockPaused = true;
    await LocalDatabase.instance.saveGame(
      result: result ?? 'Draw',
      difficulty: difficulty.label,
      playerColor: playerColor.name,
      sanMoves: game.getHistory().cast<String>(),
      accuracy: accuracyFromCentipawnLoss(_moveLosses),
    );
  }

  Future<void> _persist() async {
    final moves = game.getHistory().cast<String>();
    await _storage.saveGame(
      sanMoves: moves,
      playerColor: playerColor.name.toUpperCase(),
      difficulty: difficulty.name,
    );
    hasSavedGame = true;
  }

  void _clearHint() {
    hintFrom = null;
    hintTo = null;
    hintSentence = null;
  }

  void _reportError(Object exception) {
    error = exception.toString();
    notifyListeners();
  }
}
