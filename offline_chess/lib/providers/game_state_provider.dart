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
import '../data/opening_catalog.dart';

import 'dart:async';

final gameProvider = ChangeNotifierProvider<GameStateProvider>(
  (ref) => GameStateProvider(),
);

@immutable
class ClockState {
  const ClockState({required this.white, required this.black});

  final Duration white;
  final Duration black;
}

class GameStateProvider extends ChangeNotifier {
  final EngineService _engine = EngineService();
  final StorageService _storage = StorageService();
  final CommentaryService _commentaryService = CommentaryService();
  Future<List<OpeningData>>? _openingCatalogFuture;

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
  int? evaluationWhiteCentipawns;
  int positionVersion = 0;
  int commentaryVersion = 0;
  int? reviewPly;
  Map<String, dynamic>? lastMove;
  final List<CommentaryEntry> commentary = [];
  final List<int> _moveLosses = [];
  Timer? _clockTimer;
  Duration whiteTime = const Duration(minutes: 10);
  Duration blackTime = const Duration(minutes: 10);
  Duration _clockIncrement = Duration.zero;
  final ValueNotifier<ClockState> clockState = ValueNotifier<ClockState>(
    const ClockState(
      white: Duration(minutes: 10),
      black: Duration(minutes: 10),
    ),
  );
  bool _clockPaused = false;

  bool get canUndo => !isThinking && !gameOver && game.getHistory().length >= 2;
  bool get isPlayersTurn => game.turn == playerColor;
  Duration get activeClock =>
      game.turn == chess.Color.WHITE ? whiteTime : blackTime;

  double accuracyForColor(chess.Color color) {
    final isWhite = color == chess.Color.WHITE;
    final losses = commentary
        .where(
          (entry) => entry.status == 'ready' && entry.isBlackMove != isWhite,
        )
        .map(
          (entry) =>
              _moveLosses.length >= entry.ply ? _moveLosses[entry.ply - 1] : 0,
        )
        .toList();
    return accuracyFromCentipawnLoss(losses);
  }

  Map<String, int> classificationCountsForColor(chess.Color color) {
    final isWhite = color == chess.Color.WHITE;
    final counts = <String, int>{};
    for (final entry in commentary) {
      if (entry.status != 'ready' || entry.isBlackMove == isWhite) continue;
      counts.update(entry.label, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  void startClocks(Duration duration, {Duration increment = Duration.zero}) {
    whiteTime = duration;
    blackTime = duration;
    _clockIncrement = increment;
    _publishClocks();
    _clockPaused = false;
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_clockPaused || gameOver) return;
      if (game.turn == chess.Color.WHITE) {
        whiteTime -= const Duration(seconds: 1);
        if (whiteTime.inSeconds <= 0) {
          whiteTime = Duration.zero;
          gameOver = true;
          result = 'Black wins on time';
          _clockPaused = true;
          _publishClocks();
          notifyListeners();
          unawaited(_finishTimedGame());
          return;
        }
      } else {
        blackTime -= const Duration(seconds: 1);
        if (blackTime.inSeconds <= 0) {
          blackTime = Duration.zero;
          gameOver = true;
          result = 'White wins on time';
          _clockPaused = true;
          _publishClocks();
          notifyListeners();
          unawaited(_finishTimedGame());
          return;
        }
      }
      _publishClocks();
    });
  }

  Future<void> _finishTimedGame() async {
    unawaited(
      FeedbackService.instance.gameEnd(
        sound: settings.soundOn,
        haptics: settings.hapticsOn,
      ),
    );
    try {
      await _storage.clearGame();
      hasSavedGame = false;
      await LocalDatabase.instance.saveGame(
        result: result ?? 'Win on time',
        difficulty: difficulty.label,
        playerColor: playerColor.name,
        sanMoves: game.getHistory().cast<String>(),
        accuracy: accuracyFromCentipawnLoss(_moveLosses),
      );
    } catch (exception) {
      _reportError('Could not save the game result: $exception');
    }
  }

  void _publishClocks() {
    clockState.value = ClockState(white: whiteTime, black: blackTime);
  }

  void _addIncrement(bool whiteMoved) {
    if (whiteMoved) {
      whiteTime += _clockIncrement;
    } else {
      blackTime += _clockIncrement;
    }
    _publishClocks();
  }

  void pauseClocks() {
    _clockPaused = true;
    if (!gameOver) unawaited(_persist());
  }

  void resumeClocks() {
    _clockPaused = false;
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    clockState.dispose();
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
    Duration increment = Duration.zero,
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
    positionVersion++;
    commentary.clear();
    commentaryVersion++;
    _moveLosses.clear();
    result = null;
    error = null;
    gameOver = false;
    lastMove = null;
    _clearHint();
    hasSavedGame = true;
    notifyListeners();
    startClocks(timePerSide, increment: increment);

    try {
      await _engine.initialize();
      await _engine.newGame();
      _engine.setDifficulty(difficulty);
      unawaited(FeedbackService.instance.initialize());
      unawaited(FeedbackService.instance.gameStart(sound: settings.soundOn));
      unawaited(_persist());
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
      _moveLosses.clear();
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
      final replay = chess.Chess();
      for (var index = 0; index < moves.length; index++) {
        final san = moves[index];
        final beforeFen = replay.fen;
        if (!replay.move(san)) {
          throw FormatException('Could not restore saved move "$san".');
        }
        final afterFen = replay.fen;
        final history = replay.getHistory({'verbose': true});
        final move = Map<String, dynamic>.from(history.last as Map);
        final ply = index + 1;
        commentary.add(
          _commentaryService.analysing(
            move: move,
            ply: ply,
            beforeFen: beforeFen,
            afterFen: afterFen,
          ),
        );
        unawaited(
          _analyzeMove(
            move,
            beforeFen,
            ply,
            afterFen: afterFen,
            moverIsWhite: ply.isOdd,
          ),
        );
      }
      game = replay;
      positionVersion++;
      commentaryVersion++;
      final history = game.getHistory({'verbose': true});
      if (history.isNotEmpty) {
        lastMove = Map<String, dynamic>.from(history.last as Map);
      }
      hasSavedGame = true;
      await _engine.initialize();
      startClocks(
        Duration(
          seconds:
              (saved['whiteTimeSeconds'] as num?)?.toInt() ??
              const Duration(minutes: 10).inSeconds,
        ),
        increment: Duration(
          seconds: (saved['incrementSeconds'] as num?)?.toInt() ?? 0,
        ),
      );
      blackTime = Duration(
        seconds:
            (saved['blackTimeSeconds'] as num?)?.toInt() ??
            const Duration(minutes: 10).inSeconds,
      );
      _publishClocks();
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
    final moverIsWhite = game.turn == chess.Color.WHITE;
    final moveMap = <String, dynamic>{'from': from, 'to': to};
    if (promotion != null) {
      moveMap['promotion'] = promotion;
    }
    final moved = game.move(moveMap);
    if (!moved) return;
    positionVersion++;

    final played = _latestHistoryMove();
    lastMove = played;
    _addIncrement(moverIsWhite);
    final afterFen = game.fen;
    final movedPly = game.getHistory().length;
    _queueCommentary(
      played,
      beforeFen,
      afterFen,
      movedPly,
      moverIsWhite: moverIsWhite,
    );
    unawaited(
      FeedbackService.instance.move(
        capture: played['captured'] != null,
        check: game.in_check,
        castling:
            (played['flags'] as String? ?? '').contains('k') ||
            (played['flags'] as String? ?? '').contains('q'),
        promotion: played['promotion'] != null,
        haptics: settings.hapticsOn,
        sound: settings.soundOn,
      ),
    );
    unawaited(
      _analyzeMove(
        played,
        beforeFen,
        movedPly,
        afterFen: afterFen,
        moverIsWhite: moverIsWhite,
      ),
    );
    selectedSquare = null;
    notifyListeners();
    unawaited(_persist());

    if (game.game_over) {
      await _finishGame();
      notifyListeners();
      return;
    }

    isThinking = true;
    notifyListeners();
    try {
      await _engine.initialize();
      _engine.setDifficulty(difficulty);
      final engineTimer = Stopwatch()..start();
      final engineResult = await _engine.findBestMove(
        game.fen,
        difficulty: difficulty,
        moveTimeMs: difficulty.moveTimeMs,
      );
      evaluationWhiteCentipawns = engineResult.scoreWhiteCentipawns;
      engineTimer.stop();
      final remainingDelay = 450 - engineTimer.elapsedMilliseconds;
      if (remainingDelay > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainingDelay));
      }
      final uci = engineResult.bestMove;
      if (uci == null) {
        await _finishGame();
      } else {
        final beforeEngineFen = game.fen;
        await _applyEngineUci(uci);
        final afterEngineFen = game.fen;
        final engineMove = _latestHistoryMove();
        final enginePly = game.getHistory().length;
        _queueCommentary(
          engineMove,
          beforeEngineFen,
          afterEngineFen,
          enginePly,
          moverIsWhite: !moverIsWhite,
        );
        unawaited(
          _analyzeMove(
            engineMove,
            beforeEngineFen,
            enginePly,
            afterFen: afterEngineFen,
            moverIsWhite: !moverIsWhite,
          ),
        );
        unawaited(
          FeedbackService.instance.move(
            check: game.in_check,
            capture: engineMove['captured'] != null,
            castling:
                (engineMove['flags'] as String? ?? '').contains('k') ||
                (engineMove['flags'] as String? ?? '').contains('q'),
            promotion: engineMove['promotion'] != null,
            haptics: settings.hapticsOn,
            sound: settings.soundOn,
          ),
        );
        if (game.game_over) {
          await _finishGame();
        } else {
          unawaited(_persist());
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
        : needsPromotion && settings.autoQueen
        ? 'q'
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
    positionVersion++;
    final history = game.getHistory({'verbose': true});
    lastMove = history.isEmpty
        ? null
        : Map<String, dynamic>.from(history.last as Map);
    if (commentary.length >= 2) {
      commentary.removeRange(commentary.length - 2, commentary.length);
      commentaryVersion++;
    }
    _moveLosses.removeRange(
      _moveLosses.length > game.getHistory().length
          ? game.getHistory().length
          : _moveLosses.length,
      _moveLosses.length,
    );
    selectedSquare = null;
    _clearHint();
    unawaited(_persist());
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
    unawaited(
      FeedbackService.instance.gameEnd(
        sound: settings.soundOn,
        haptics: settings.hapticsOn,
      ),
    );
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
    final evaluation = await _engine
        .evaluate(game.fen)
        .timeout(const Duration(seconds: 5));
    if (evaluation != null && evaluation.abs() <= 50) {
      gameOver = true;
      result = 'Draw by agreement';
      _clockPaused = true;
      unawaited(
        FeedbackService.instance.gameEnd(
          sound: settings.soundOn,
          haptics: settings.hapticsOn,
        ),
      );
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

  void reviewAtPly(int? ply) {
    reviewPly = ply;
    notifyListeners();
  }

  Future<void> _playEngineMove() async {
    if (gameOver || game.game_over) return;
    isThinking = true;
    notifyListeners();
    try {
      await _engine.initialize();
      _engine.setDifficulty(difficulty);
      final response = await _engine.findBestMove(
        game.fen,
        difficulty: difficulty,
        moveTimeMs: difficulty.moveTimeMs,
      );
      evaluationWhiteCentipawns = response.scoreWhiteCentipawns;
      final uci = response.bestMove;
      if (uci == null) {
        await _finishGame();
        return;
      }
      final before = game.fen;
      final moverIsWhite = game.turn == chess.Color.WHITE;
      await _applyEngineUci(uci);
      final after = game.fen;
      final move = _latestHistoryMove();
      final ply = game.getHistory().length;
      _queueCommentary(move, before, after, ply, moverIsWhite: moverIsWhite);
      unawaited(
        _analyzeMove(
          move,
          before,
          ply,
          afterFen: after,
          moverIsWhite: moverIsWhite,
        ),
      );
      unawaited(
        FeedbackService.instance.move(
          capture: move['captured'] != null,
          check: game.in_check,
          castling:
              (move['flags'] as String? ?? '').contains('k') ||
              (move['flags'] as String? ?? '').contains('q'),
          promotion: move['promotion'] != null,
          haptics: settings.hapticsOn,
          sound: settings.soundOn,
        ),
      );
      if (game.game_over) {
        await _finishGame();
      } else {
        unawaited(_persist());
      }
    } finally {
      isThinking = false;
      notifyListeners();
    }
  }

  Future<void> _applyEngineUci(String uci) async {
    final moverIsWhite = game.turn == chess.Color.WHITE;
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
    _addIncrement(moverIsWhite);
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
    int ply, {
    required String afterFen,
    required bool moverIsWhite,
  }) async {
    try {
      await _engine.initialize();
      if (!_isPositionStillValid(ply, move, beforeFen, afterFen)) return;
      var search = await _engine.searchAtDepth(
        beforeFen,
        depth: 12,
        multipv: 1,
      );
      if (search.cancelled &&
          _isPositionStillValid(ply, move, beforeFen, afterFen)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        search = await _engine.searchAtDepth(beforeFen, depth: 12, multipv: 1);
      }
      if (search.cancelled ||
          !_isPositionStillValid(ply, move, beforeFen, afterFen)) {
        return;
      }
      final before = search.scoreWhiteCentipawns;
      var after = await _engine.evaluate(afterFen);
      if (after == null &&
          _isPositionStillValid(ply, move, beforeFen, afterFen)) {
        after = await _engine.evaluate(afterFen);
      }
      if (!_isPositionStillValid(ply, move, beforeFen, afterFen)) return;
      final bestUci = search.bestMove;
      final bestSan = bestUci == null ? null : _sanForUci(beforeFen, bestUci);
      final playedUci =
          '${move['from'] ?? ''}${move['to'] ?? ''}${move['promotion'] ?? ''}';
      final isTopMove = bestUci == playedUci;
      var isOnlyMove = false;
      if (isTopMove && bestUci != null && before != null) {
        final alternatives = _legalUciMoves(ply)
            .where((candidate) => candidate != bestUci)
            .toList();
        if (alternatives.isNotEmpty) {
          var secondLine = await _engine.searchAtDepth(
            beforeFen,
            depth: 12,
            multipv: 1,
            searchMoves: alternatives,
          );
          if (secondLine.cancelled &&
              _isPositionStillValid(ply, move, beforeFen, afterFen)) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            secondLine = await _engine.searchAtDepth(
              beforeFen,
              depth: 12,
              multipv: 1,
              searchMoves: alternatives,
            );
          }
          final secondScore = secondLine.scoreWhiteCentipawns;
          isOnlyMove =
              !secondLine.cancelled &&
              secondScore != null &&
              (before - secondScore).abs() >= 150;
        }
      }
      if (!_isPositionStillValid(ply, move, beforeFen, afterFen)) return;
      final loss = CommentaryService.centipawnLoss(
        beforeWhiteCp: before,
        afterWhiteCp: after,
        moverIsWhite: moverIsWhite,
      );
      final book = await _isBookLine(ply);
      if (!_isPositionStillValid(ply, move, beforeFen, afterFen)) return;
      final moverAdvantage = after == null
          ? -100000
          : moverIsWhite
          ? after
          : -after;
      final isBrilliant =
          loss <= 20 && moverAdvantage >= -50 && _isPieceSacrifice(move, ply);
      final entry = _commentaryService.create(
        move: move,
        beforeWhiteCp: before,
        afterWhiteCp: after,
        moverIsWhite: moverIsWhite,
        ply: ply,
        bestMoveCp: before,
        bestMove: bestSan,
        isTopMove: isTopMove,
        isBook: book,
        isBrilliant: isBrilliant,
        isOnlyMove: isOnlyMove,
        beforeFen: beforeFen,
        afterFen: afterFen,
      );
      final index = commentary.indexWhere((item) => item.ply == ply);
      if (index >= 0) {
        commentary[index] = entry;
        commentaryVersion++;
        if (_moveLosses.length < ply) {
          _moveLosses.addAll(List<int>.filled(ply - _moveLosses.length, 0));
        }
        _moveLosses[ply - 1] = loss;
        notifyListeners();
      }
      if (entry.label == 'Mistake' || entry.label == 'Blunder') {
        final fenPlacement = afterFen.split(' ').first.replaceAll('/', '');
        final remainingPieces = RegExp(r'[pnbrqPNBRQ]')
            .allMatches(fenPlacement)
            .length;
        await LocalDatabase.instance.saveWeakSpot(
          fen: beforeFen,
          playedMove: move['san'] as String? ?? '',
          bestMove: bestUci ?? '',
          phase: remainingPieces <= 6
              ? 'endgame'
              : ply < 20
              ? 'opening'
              : 'middlegame',
          tactic: _tacticTag(move, bestUci, beforeFen, afterFen, before),
          classification: entry.label,
        );
      }
    } catch (exception, stack) {
      debugPrint('Move analysis failed for ply $ply: $exception\n$stack');
    }
  }

  void _queueCommentary(
    Map<String, dynamic> move,
    String beforeFen,
    String afterFen,
    int ply, {
    required bool moverIsWhite,
  }) {
    final entry = _commentaryService.analysing(
      move: move,
      ply: ply,
      beforeFen: beforeFen,
      afterFen: afterFen,
    );
    final index = commentary.indexWhere((item) => item.ply == ply);
    if (index == -1) {
      commentary.add(entry);
      commentary.sort((left, right) => left.ply.compareTo(right.ply));
    } else {
      commentary[index] = entry;
    }
    commentaryVersion++;
    notifyListeners();
  }

  bool _isPositionStillValid(
    int ply,
    Map<String, dynamic> move,
    String beforeFen,
    String afterFen,
  ) {
    return CommentaryService.isAnalysisCurrent(
      currentMoves: game.getHistory().cast<String>(),
      ply: ply,
      san: move['san'] as String? ?? '',
      beforeFen: beforeFen,
      afterFen: afterFen,
    );
  }

  String? _sanForUci(String fen, String uci) {
    final position = chess.Chess();
    for (final san in game.getHistory().cast<String>()) {
      if (position.fen == fen) break;
      if (!position.move(san)) return null;
    }
    final move = <String, dynamic>{
      'from': uci.substring(0, 2),
      'to': uci.substring(2, 4),
      if (uci.length > 4) 'promotion': uci[4],
    };
    if (!position.move(move)) return null;
    final history = position.getHistory({'verbose': true});
    return (history.last as Map)['san'] as String?;
  }

  Future<bool> _isBookLine(int ply) async {
    if (ply > 12) return false;
    final history = game.getHistory().cast<String>().take(ply).toList();
    final catalog = await (_openingCatalogFuture ??= loadOpeningCatalog());
    return catalog.any((opening) {
      final moves = opening.moves
          .replaceAll(RegExp(r'\d+\.(?:\.\.)?'), ' ')
          .split(RegExp(r'\s+'))
          .where((move) => move.isNotEmpty)
          .toList();
      if (moves.length < ply) return false;
      for (var index = 0; index < ply; index++) {
        if (moves[index] != history[index]) return false;
      }
      return true;
    });
  }

  bool _isPieceSacrifice(Map<String, dynamic> move, int ply) {
    final before = chess.Chess();
    final moves = game.getHistory().cast<String>();
    for (var index = 0; index < ply - 1; index++) {
      if (!before.move(moves[index])) return false;
    }
    final from = move['from'] as String?;
    final to = move['to'] as String?;
    if (from == null || to == null) return false;
    final piece = before.get(from);
    if (piece == null ||
        piece.type == chess.PieceType.PAWN ||
        piece.type == chess.PieceType.KING) {
      return false;
    }
    final after = chess.Chess();
    for (var index = 0; index < ply; index++) {
      if (!after.move(moves[index])) return false;
    }
    final replies = after.moves({'verbose': true});
    return replies.any(
      (reply) => reply['to'] == to && reply['captured'] != null,
    );
  }

  List<String> _legalUciMoves(int ply) {
    final position = chess.Chess();
    final history = game.getHistory().cast<String>().take(ply - 1);
    for (final san in history) {
      if (!position.move(san)) return const [];
    }
    return position.moves({'verbose': true}).map((move) {
      final data = move as Map;
      return '${data['from']}${data['to']}${data['promotion'] ?? ''}';
    }).toList();
  }

  String _tacticTag(
    Map<String, dynamic> move,
    String? bestUci,
    String beforeFen,
    String afterFen,
    int? beforeScore,
  ) {
    if (beforeScore != null && beforeScore.abs() >= 99000) return 'missed mate';
    final bestSan = bestUci == null ? null : _sanForUci(beforeFen, bestUci);
    if (bestSan != null && bestSan.contains('#')) return 'missed mate';
    if (bestSan != null &&
        (bestSan.contains('+') || bestSan.contains('++')) &&
        !(move['san'] as String? ?? '').contains('+')) {
      return 'missed check';
    }
    if (bestSan != null &&
        RegExp(r'x').hasMatch(bestSan) &&
        !RegExp(r'x').hasMatch(move['san'] as String? ?? '')) {
      return 'missed capture';
    }
    final afterPosition = chess.Chess();
    for (final san in game.getHistory().cast<String>().take(
      game.getHistory().length,
    )) {
      if (!afterPosition.move(san)) break;
      if (afterPosition.fen == afterFen) break;
    }
    if (afterPosition.in_check) return 'king safety';
    return 'hanging piece';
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
    unawaited(
      FeedbackService.instance.gameEnd(
        sound: settings.soundOn,
        haptics: settings.hapticsOn,
      ),
    );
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
    try {
      await _storage.saveGame(
        sanMoves: moves,
        playerColor: playerColor.name.toUpperCase(),
        difficulty: difficulty.name,
        whiteTime: whiteTime,
        blackTime: blackTime,
        increment: _clockIncrement,
      );
      hasSavedGame = true;
    } catch (exception) {
      _reportError('Could not save the game: $exception');
    }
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
