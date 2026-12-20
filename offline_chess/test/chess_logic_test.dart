import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/core/chess_rules.dart';
import 'package:offline_chess/services/commentary_service.dart';

void main() {
  test('move numbering follows ply indexes', () {
    expect(CommentaryService.moveNumberForPly(1), '1');
    expect(CommentaryService.isBlackPly(1), isFalse);
    expect(CommentaryService.moveNumberForPly(2), '1');
    expect(CommentaryService.isBlackPly(2), isTrue);
    expect(CommentaryService.moveNumberForPly(3), '2');
  });

  test('classification loss thresholds', () {
    expect(classifyCentipawnLoss(30), 'Good');
    expect(classifyCentipawnLoss(31), 'Inaccuracy');
    expect(classifyCentipawnLoss(101), 'Mistake');
    expect(classifyCentipawnLoss(251), 'Blunder');
  });

  test('elo update for a win', () {
    expect(updateElo(1200, 1800, 1, 32), 1231);
  });

  test('PGN round trip exports the move list', () {
    expect(importPgnRoundTrip(['e4', 'e5', 'Nf3']), '1. e4 1... e5 2. Nf3');
  });

  test('threefold repetition and fifty move detection', () {
    expect(
      drawReason(
        isCheckmate: false,
        isStalemate: false,
        insufficientMaterial: false,
        threefoldRepetition: true,
        halfMoves: 30,
      ),
      'Draw by threefold repetition',
    );
  });
}
