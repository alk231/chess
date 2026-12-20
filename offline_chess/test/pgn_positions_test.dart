import 'package:chess/chess.dart' as chess;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/core/pgn_positions.dart';

void main() {
  test('returns the starting and final positions for a PGN', () {
    const pgn = '1. e4 e5 2. Nf3 Nc6';
    final positions = pgnPositionFens(pgn);
    final finalPosition = chess.Chess()..load_pgn(pgn);

    expect(positions, hasLength(5));
    expect(positions.first, chess.Chess().fen);
    expect(positions.last, finalPosition.fen);
  });

  test('samples long PGNs and rejects invalid PGN', () {
    const pgn =
        '1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 '
        '6. Re1 b5 7. Bb3 d6 8. c3 O-O 9. h3';

    expect(pgnPositionFens(pgn), hasLength(8));
    expect(() => pgnPositionFens('not a PGN'), throwsFormatException);
  });
}
