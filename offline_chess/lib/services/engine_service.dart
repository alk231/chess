import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:stockfish/stockfish.dart';

import '../models/game_settings.dart';

enum EnginePriority { high, low }

abstract interface class EngineTransport {
  Stream<String> get stdout;
  void send(String command);
  void dispose();
}

typedef EngineTransportFactory = Future<EngineTransport> Function();

class EngineSearchResult {
  const EngineSearchResult({
    required this.bestMove,
    required this.scoreWhiteCentipawns,
    this.lines = const [],
    this.generationId = 0,
    this.cancelled = false,
  });

  const EngineSearchResult.cancelled(int generationId)
    : this(
        bestMove: null,
        scoreWhiteCentipawns: null,
        generationId: generationId,
        cancelled: true,
      );

  final String? bestMove;
  final int? scoreWhiteCentipawns;
  final List<EngineLine> lines;
  final int generationId;
  final bool cancelled;
}

class EngineLine {
  const EngineLine({
    required this.multipv,
    required this.move,
    required this.scoreWhiteCentipawns,
    required this.pv,
  });

  final int multipv;
  final String move;
  final int scoreWhiteCentipawns;
  final String pv;
}

class EngineService {
  EngineService({EngineTransportFactory? engineFactory})
    : _engineFactory = engineFactory ?? _createStockfish;

  final EngineTransportFactory _engineFactory;
  final Queue<_SearchRequest> _highQueue = Queue<_SearchRequest>();
  final Queue<_SearchRequest> _lowQueue = Queue<_SearchRequest>();
  EngineTransport? _transport;
  StreamSubscription<String>? _outputSubscription;
  Future<void>? _initialization;
  Completer<void>? _readyWaiter;
  Completer<void>? _uciWaiter;
  _SearchRequest? _active;
  int _nextGenerationId = 0;
  int _activeOutputGenerationId = -1;
  int? _currentMultiPv;
  bool? _currentLimitStrength;
  int? _currentElo;
  Difficulty _opponentDifficulty = Difficulty.medium;
  bool _pumping = false;
  bool _exclusiveControl = false;
  bool _disposed = false;
  Object? _terminalError;

  static Future<EngineTransport> _createStockfish() async {
    final engine = await stockfishAsync();
    return _StockfishTransport(engine);
  }

  Future<void> initialize() async {
    if (_disposed) throw StateError('The chess engine has been disposed.');
    final existing = _initialization;
    if (existing != null) return existing;

    final initialization = _initializeOnce();
    _initialization = initialization;
    try {
      await initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initializeOnce() async {
    final transport = await _engineFactory();
    if (_disposed) {
      transport.dispose();
      throw StateError('The chess engine has been disposed.');
    }
    _transport = transport;
    _outputSubscription = transport.stdout.listen(
      (line) => _handleOutput(line, _activeOutputGenerationId),
      onError: (Object error, StackTrace stack) => _failEngine(error),
      onDone: () => _failEngine(StateError('The chess engine stopped.')),
    );
    final uciWaiter = Completer<void>();
    _uciWaiter = uciWaiter;
    _send('uci');
    try {
      await uciWaiter.future.timeout(const Duration(seconds: 10));
    } finally {
      if (identical(_uciWaiter, uciWaiter)) _uciWaiter = null;
    }
    _send('setoption name Hash value 32');
    _send('setoption name Threads value 2');
    await _waitUntilReady();
  }

  void setDifficulty(Difficulty difficulty) {
    _opponentDifficulty = difficulty;
  }

  Future<void> newGame() async {
    if (_disposed) throw StateError('The chess engine has been disposed.');
    _exclusiveControl = true;
    _cancelQueued(_highQueue);
    _cancelQueued(_lowQueue);

    final active = _active;
    if (active != null) {
      _cancelActive(active);
      if (active.started) {
        await active.drained.future.timeout(const Duration(seconds: 10));
      }
    }

    try {
      await initialize();
      _send('ucinewgame');
      await _waitUntilReady();
    } finally {
      _exclusiveControl = false;
      unawaited(_pump());
    }
  }

  Future<void> stop() async {
    final active = _active;
    if (active == null) return;
    _cancelActive(active);
    if (active.started) await active.drained.future;
  }

  Future<EngineSearchResult> findBestMove(
    String fen, {
    required Difficulty difficulty,
    required int moveTimeMs,
  }) {
    _opponentDifficulty = difficulty;
    return _enqueue(
      fen,
      priority: EnginePriority.high,
      multipv: 1,
      strength: _EngineStrength.forDifficulty(difficulty),
      moveTimeMs: moveTimeMs,
    );
  }

  Future<EngineSearchResult> searchHint(String fen, {int moveTimeMs = 800}) =>
      _enqueue(
        fen,
        priority: EnginePriority.high,
        multipv: 3,
        strength: const _EngineStrength.unlimited(),
        restoreStrength: _EngineStrength.forDifficulty(_opponentDifficulty),
        moveTimeMs: moveTimeMs,
      );

  Future<int?> evaluate(
    String fen, {
    EnginePriority priority = EnginePriority.low,
    int depth = 10,
  }) async {
    final result = await _enqueue(
      fen,
      priority: priority,
      multipv: 1,
      strength: _EngineStrength.forDifficulty(_opponentDifficulty),
      depth: depth,
    );
    return result.scoreWhiteCentipawns;
  }

  Future<EngineSearchResult> searchAtDepth(
    String fen, {
    int depth = 14,
    int multipv = 3,
    List<String>? searchMoves,
  }) => _enqueue(
    fen,
    priority: EnginePriority.low,
    multipv: multipv,
    strength: const _EngineStrength.unlimited(),
    restoreStrength: _EngineStrength.forDifficulty(_opponentDifficulty),
    depth: depth,
    searchMoves: searchMoves,
  );

  Future<EngineSearchResult> _enqueue(
    String fen, {
    required EnginePriority priority,
    required int multipv,
    required _EngineStrength strength,
    _EngineStrength? restoreStrength,
    int? depth,
    int? moveTimeMs,
    List<String>? searchMoves,
  }) {
    if (_disposed) {
      return Future.error(StateError('The chess engine has been disposed.'));
    }
    final terminalError = _terminalError;
    if (terminalError != null) return Future.error(terminalError);
    if (multipv < 1 || multipv > 3) {
      return Future.error(ArgumentError.value(multipv, 'multipv'));
    }
    if ((depth == null) == (moveTimeMs == null)) {
      return Future.error(
        ArgumentError('Specify exactly one of depth or moveTimeMs.'),
      );
    }

    final request = _SearchRequest(
      generationId: ++_nextGenerationId,
      fen: fen,
      priority: priority,
      multipv: multipv,
      strength: strength,
      restoreStrength: restoreStrength,
      depth: depth,
      moveTimeMs: moveTimeMs,
      searchMoves: searchMoves,
    );

    if (priority == EnginePriority.high) {
      _highQueue.addLast(request);
      final active = _active;
      if (active?.priority == EnginePriority.low) _cancelActive(active!);
    } else {
      _lowQueue.addLast(request);
    }
    unawaited(_pump());
    return request.completer.future;
  }

  Future<void> _pump() async {
    if (_pumping || _exclusiveControl || _active != null || _disposed) return;
    _pumping = true;
    try {
      while (!_exclusiveControl && _active == null && !_disposed) {
        final request = _takeNext();
        if (request == null) break;
        _active = request;
        _activeOutputGenerationId = request.generationId;
        try {
          await initialize();
        } catch (error) {
          _failRequest(request, error);
          continue;
        }
        if (!identical(_active, request) || request.cancelled) continue;

        try {
          _setMultiPv(request.multipv);
          _applyStrength(request.strength);
          request.started = true;
          _send('position fen ${request.fen}');
          final searchMoves = request.searchMoves;
          final goCommand = request.depth != null
              ? 'go ${searchMoves == null ? '' : 'searchmoves ${searchMoves.join(' ')} '}depth ${request.depth}'
              : 'go movetime ${request.moveTimeMs}';
          _send(goCommand);
          request.searchTimer = Timer(
            Duration(seconds: request.moveTimeMs == null ? 20 : 10),
            () => _onSearchTimeout(request),
          );
        } catch (error) {
          _failRequest(request, error);
        }
        break;
      }
    } finally {
      _pumping = false;
      if (!_exclusiveControl && _active == null && _hasQueuedRequests) {
        unawaited(_pump());
      }
    }
  }

  bool get _hasQueuedRequests => _highQueue.isNotEmpty || _lowQueue.isNotEmpty;

  _SearchRequest? _takeNext() {
    if (_highQueue.isNotEmpty) return _highQueue.removeFirst();
    if (_lowQueue.isNotEmpty) return _lowQueue.removeFirst();
    return null;
  }

  void _handleOutput(String line, int generationId) {
    final trimmed = line.trim();
    if (trimmed == 'readyok') {
      final waiter = _readyWaiter;
      if (waiter != null && !waiter.isCompleted) waiter.complete();
      return;
    }
    if (trimmed == 'uciok') {
      final waiter = _uciWaiter;
      if (waiter != null && !waiter.isCompleted) waiter.complete();
      return;
    }
    final request = _active;
    if (request == null ||
        generationId != request.generationId ||
        generationId != _activeOutputGenerationId) {
      return;
    }

    if (trimmed.startsWith('info ')) {
      _parseInfo(request, trimmed);
      return;
    }
    if (trimmed.startsWith('bestmove ')) {
      _finishSearch(request, trimmed);
    }
  }

  @visibleForTesting
  void handleOutputForTesting(String line, int generationId) =>
      _handleOutput(line, generationId);

  void _parseInfo(_SearchRequest request, String line) {
    final scoreMatch = RegExp(r'\bscore\s+(cp|mate)\s+(-?\d+)')
        .firstMatch(line);
    if (scoreMatch == null) return;

    final multipvMatch = RegExp(r'\bmultipv\s+(\d+)').firstMatch(line);
    final multipv = int.tryParse(multipvMatch?.group(1) ?? '1') ?? 1;
    if (multipv < 1 || multipv > request.multipv) return;

    final fenFields = request.fen.split(RegExp(r'\s+'));
    final whiteToMove = fenFields.length > 1 && fenFields[1] == 'w';
    final rawValue = int.tryParse(scoreMatch.group(2) ?? '');
    if (rawValue == null) return;
    final whiteScore = scoreToWhiteCentipawns(
      whiteToMove: whiteToMove,
      isMate: scoreMatch.group(1) == 'mate',
      value: rawValue,
    );

    if (multipv == 1) request.scoreWhiteCentipawns = whiteScore;

    final pvMatch = RegExp(r'\bpv\s+(.+)$').firstMatch(line);
    final pv = pvMatch?.group(1)?.trim() ?? '';
    request.lines[multipv] = EngineLine(
      multipv: multipv,
      move: pv.isEmpty ? '' : pv.split(RegExp(r'\s+')).first,
      scoreWhiteCentipawns: whiteScore,
      pv: pv,
    );
  }

  @visibleForTesting
  static int mateScore(int mate) {
    final magnitude = 100000 - mate.abs() * 100;
    return mate < 0 ? -magnitude : magnitude;
  }

  @visibleForTesting
  static int scoreToWhiteCentipawns({
    required bool whiteToMove,
    required bool isMate,
    required int value,
  }) {
    final sideToMoveScore = isMate ? mateScore(value) : value;
    return whiteToMove ? sideToMoveScore : -sideToMoveScore;
  }

  void _finishSearch(_SearchRequest request, String line) {
    if (!identical(_active, request)) return;
    request.searchTimer?.cancel();
    request.stopTimer?.cancel();
    request.drained.complete();

    if (!request.cancelled && !request.completer.isCompleted) {
      final bestMoveMatch = RegExp(r'^bestmove\s+(\S+)').firstMatch(line);
      final move = bestMoveMatch?.group(1);
      request.completer.complete(
        EngineSearchResult(
          bestMove: move == null || move == '(none)' || move == '0000'
              ? null
              : move,
          scoreWhiteCentipawns: request.scoreWhiteCentipawns,
          lines: request.lines.values.toList()
            ..sort((left, right) => left.multipv.compareTo(right.multipv)),
          generationId: request.generationId,
        ),
      );
    }

    if (request.restoreStrength != null) {
      _applyStrength(request.restoreStrength!);
    }
    _active = null;
    _activeOutputGenerationId = -1;
    if (!_exclusiveControl) unawaited(_pump());
  }

  void _onSearchTimeout(_SearchRequest request) {
    if (!identical(_active, request) || request.cancelled) return;
    request.cancelled = true;
    if (!request.completer.isCompleted) {
      request.completer.completeError(
        TimeoutException('The chess engine search timed out.'),
      );
    }
    _send('stop');
    _armStopTimeout(request);
  }

  void _cancelActive(_SearchRequest request) {
    if (!identical(_active, request) || request.cancelled) return;
    request.cancelled = true;
    request.searchTimer?.cancel();
    if (!request.completer.isCompleted) {
      request.completer.complete(
        EngineSearchResult.cancelled(request.generationId),
      );
    }
    if (request.started) {
      _send('stop');
      _armStopTimeout(request);
    } else {
      request.drained.complete();
      _active = null;
      _activeOutputGenerationId = -1;
    }
  }

  void _armStopTimeout(_SearchRequest request) {
    request.stopTimer?.cancel();
    request.stopTimer = Timer(const Duration(seconds: 5), () {
      if (!identical(_active, request)) return;
      _failEngine(StateError('The chess engine did not stop its search.'));
    });
  }

  void _cancelQueued(Queue<_SearchRequest> queue) {
    while (queue.isNotEmpty) {
      final request = queue.removeFirst();
      request.cancelled = true;
      request.drained.complete();
      if (!request.completer.isCompleted) {
        request.completer.complete(
          EngineSearchResult.cancelled(request.generationId),
        );
      }
    }
  }

  void _failRequest(_SearchRequest request, Object error) {
    if (identical(_active, request)) {
      request.searchTimer?.cancel();
      request.stopTimer?.cancel();
      _active = null;
      _activeOutputGenerationId = -1;
    }
    request.drained.complete();
    if (!request.completer.isCompleted) request.completer.completeError(error);
  }

  void _failEngine(Object error) {
    if (_terminalError != null || _disposed) return;
    _terminalError = error;
    final active = _active;
    if (active != null) _failRequest(active, error);
    _cancelQueued(_highQueue);
    _cancelQueued(_lowQueue);
  }

  void _setMultiPv(int value) {
    if (_currentMultiPv == value) return;
    _send('setoption name MultiPV value $value');
    _currentMultiPv = value;
  }

  void _applyStrength(_EngineStrength strength) {
    if (_currentLimitStrength != strength.limit) {
      _send('setoption name UCI_LimitStrength value ${strength.limit}');
      _currentLimitStrength = strength.limit;
      _currentElo = null;
    }
    final elo = strength.elo;
    if (strength.limit && elo != null && _currentElo != elo) {
      _send('setoption name UCI_Elo value $elo');
      _currentElo = elo;
    }
  }

  Future<void> _waitUntilReady() async {
    final waiter = Completer<void>();
    _readyWaiter = waiter;
    _send('isready');
    try {
      await waiter.future.timeout(const Duration(seconds: 10));
    } finally {
      if (identical(_readyWaiter, waiter)) _readyWaiter = null;
    }
  }

  void _send(String command) {
    final transport = _transport;
    if (transport == null) {
      throw StateError('The chess engine has not been initialized.');
    }
    transport.send(command);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _cancelQueued(_highQueue);
    _cancelQueued(_lowQueue);
    final active = _active;
    if (active != null) {
      _cancelActive(active);
      if (active.started) {
        await active.drained.future.timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
      }
    }
    await _outputSubscription?.cancel();
    _outputSubscription = null;
    _transport?.dispose();
    _transport = null;
  }
}

class _SearchRequest {
  _SearchRequest({
    required this.generationId,
    required this.fen,
    required this.priority,
    required this.multipv,
    required this.strength,
    required this.restoreStrength,
    required this.depth,
    required this.moveTimeMs,
    required this.searchMoves,
  });

  final int generationId;
  final String fen;
  final EnginePriority priority;
  final int multipv;
  final _EngineStrength strength;
  final _EngineStrength? restoreStrength;
  final int? depth;
  final int? moveTimeMs;
  final List<String>? searchMoves;
  final Completer<EngineSearchResult> completer =
      Completer<EngineSearchResult>();
  final Completer<void> drained = Completer<void>();
  final Map<int, EngineLine> lines = <int, EngineLine>{};
  Timer? searchTimer;
  Timer? stopTimer;
  int? scoreWhiteCentipawns;
  bool started = false;
  bool cancelled = false;
}

class _EngineStrength {
  const _EngineStrength({required this.limit, required this.elo});

  const _EngineStrength.unlimited() : limit = false, elo = null;

  factory _EngineStrength.forDifficulty(Difficulty difficulty) {
    if (difficulty == Difficulty.maximum) {
      return const _EngineStrength.unlimited();
    }
    return _EngineStrength(
      limit: true,
      elo: difficulty.rating.clamp(1320, 3190).toInt(),
    );
  }

  final bool limit;
  final int? elo;
}

class _StockfishTransport implements EngineTransport {
  _StockfishTransport(this._engine);

  final Stockfish _engine;

  @override
  Stream<String> get stdout => _engine.stdout;

  @override
  void send(String command) => _engine.stdin = command;

  @override
  void dispose() => _engine.dispose();
}
