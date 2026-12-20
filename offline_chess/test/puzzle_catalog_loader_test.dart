import 'package:chess/chess.dart' as chess;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/data/puzzle_catalog.dart';
import 'package:offline_chess/data/puzzle_catalog_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the bundled compact Lichess puzzle pack', () async {
    final puzzles = await loadBundledPuzzleCatalog();

    expect(puzzles, hasLength(10000));
    expect(puzzles.every((puzzle) => puzzle.id.isNotEmpty), isTrue);
    expect(puzzles.every((puzzle) => puzzle.setupMove != null), isTrue);
    expect(puzzles.every((puzzle) => puzzle.solution.isNotEmpty), isTrue);
    expect(puzzles.every(_hasLegalPuzzleLine), isTrue);
  });
}

bool _hasLegalPuzzleLine(PuzzleData puzzle) {
  final game = chess.Chess();
  if (!game.load(puzzle.fen)) return false;
  final moves = <String>[];
  final setupMove = puzzle.setupMove;
  if (setupMove != null) moves.add(setupMove);
  moves.addAll(puzzle.solution);
  for (final uci in moves) {
    final move = <String, String>{
      'from': uci.substring(0, 2),
      'to': uci.substring(2, 4),
    };
    if (uci.length > 4) move['promotion'] = uci[4];
    if (game.move(move) == false) return false;
  }
  return true;
}
