import 'dart:async';

import 'package:chess/chess.dart' as chess;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/models/commentary_entry.dart';
import 'package:offline_chess/models/game_settings.dart';
import 'package:offline_chess/services/commentary_service.dart';
import 'package:offline_chess/services/engine_service.dart';

void main() {
  group('commentary classification and move numbering', () {
    test('labels plies one through six with correct move numbers', () {
      expect(
        List<int>.generate(6, (index) {
          final ply = index + 1;
          return int.parse(CommentaryService.moveNumberForPly(ply));
        }),
        [1, 1, 2, 2, 3, 3],
      );
      expect(
        List<int>.generate(
          6,
          (index) => index + 1,
        ).map((ply) => CommentaryService.isBlackPly(ply)).toList(),
        [false, true, false, true, false, true],
      );
      final labels = List<int>.generate(6, (index) => index + 1)
          .map(
            (ply) => CommentaryEntry(
              san: 'e4',
              label: 'Best',
              explanation: '',
              ply: ply,
              moveNumber: int.parse(CommentaryService.moveNumberForPly(ply)),
              isBlackMove: CommentaryService.isBlackPly(ply),
            ).moveLabel,
          )
          .toList();
      expect(labels, ['1.', '1...', '2.', '2...', '3.', '3...']);
    });

    test('classification prioritizes book, brilliant, great, then best', () {
      String label({
        int loss = 0,
        bool best = false,
        bool book = false,
        bool brilliant = false,
        bool onlyMove = false,
      }) => CommentaryService.classifyLoss(
        lossCentipawns: loss,
        isTopMove: best,
        isBook: book,
        isBrilliant: brilliant,
        isOnlyMove: onlyMove,
      );

      expect(label(book: true, brilliant: true, best: true), 'Book');
      expect(label(brilliant: true, best: true), 'Brilliant');
      expect(label(best: true, onlyMove: true), 'Great');
      expect(label(best: true), 'Best');
      expect(label(loss: 30), 'Good');
      expect(label(loss: 31), 'Inaccuracy');
      expect(label(loss: 101), 'Mistake');
      expect(label(loss: 251), 'Blunder');
    });

    test('undo makes an earlier analysis job stale', () {
      final position = _replay(['e4']);
      final beforeFen = position.fen;
      position.move('e5');
      final afterFen = position.fen;

      expect(
        CommentaryService.isAnalysisCurrent(
          currentMoves: ['e4', 'e5'],
          ply: 2,
          san: 'e5',
          beforeFen: beforeFen,
          afterFen: afterFen,
        ),
        isTrue,
      );
      expect(
        CommentaryService.isAnalysisCurrent(
          currentMoves: ['e4'],
          ply: 2,
          san: 'e5',
          beforeFen: beforeFen,
          afterFen: afterFen,
        ),
        isFalse,
      );
    });
  });

  group('engine score handling', () {
    test('converts mate scores and returns white point of view', () {
      expect(EngineService.mateScore(2), 99800);
      expect(EngineService.mateScore(-3), -99700);
      expect(
        EngineService.scoreToWhiteCentipawns(
          whiteToMove: false,
          isMate: false,
          value: 42,
        ),
        -42,
      );
      expect(
        EngineService.scoreToWhiteCentipawns(
          whiteToMove: false,
          isMate: true,
          value: -2,
        ),
        99800,
      );
    });

    test(
      'drains a cancelled search and ignores the prior generation',
      () async {
        final transport = _FakeTransport();
        final engine = EngineService(engineFactory: () async => transport);
        addTearDown(engine.dispose);

        await engine.initialize();
        final lowSearch = engine.searchAtDepth(
          'startpos',
          depth: 5,
          multipv: 3,
        );
        await transport.waitFor('go depth 5');

        final highSearch = engine.findBestMove(
          'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1',
          difficulty: Difficulty.easy,
          moveTimeMs: 200,
        );
        final cancelled = await lowSearch;
        expect(cancelled.cancelled, isTrue);
        await transport.waitFor('go movetime 200');

        engine.handleOutputForTesting('bestmove a2a3', cancelled.generationId);
        transport.emit('info depth 5 multipv 2 score cp 90 pv d7d5');
        transport.emit('info depth 5 multipv 1 score cp 35 pv e7e5');
        transport.emit('bestmove e7e5');
        final result = await highSearch;

        expect(result.bestMove, 'e7e5');
        expect(result.scoreWhiteCentipawns, -35);
        expect(result.lines.map((line) => line.multipv), [1]);
        expect(
          transport.commands.indexOf('stop'),
          lessThan(
            transport.commands.indexOf(
              'position fen '
              'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1',
            ),
          ),
        );
      },
    );
  });
}

chess.Chess _replay(List<String> moves) {
  final game = chess.Chess();
  for (final move in moves) {
    game.move(move);
  }
  return game;
}

class _FakeTransport implements EngineTransport {
  final StreamController<String> _output = StreamController<String>.broadcast();
  final List<String> commands = [];
  final Map<String, Completer<void>> _waiters = {};

  @override
  Stream<String> get stdout => _output.stream;

  @override
  void send(String command) {
    commands.add(command);
    _waiters[command]?.complete();

    if (command == 'uci') {
      scheduleMicrotask(() => _output.add('uciok'));
    } else if (command == 'isready') {
      scheduleMicrotask(() => _output.add('readyok'));
    } else if (command == 'stop') {
      scheduleMicrotask(() => _output.add('bestmove a2a3'));
    }
  }

  Future<void> waitFor(String command) async {
    if (commands.contains(command)) return;
    final waiter = Completer<void>();
    _waiters[command] = waiter;
    await waiter.future.timeout(const Duration(seconds: 2));
  }

  void emit(String line) => _output.add(line);

  @override
  void dispose() {
    _output.close();
  }
}
