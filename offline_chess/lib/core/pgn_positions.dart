import 'package:chess/chess.dart' as chess;

List<String> pgnPositionFens(String pgn, {int maxPositions = 8}) {
  if (maxPositions < 2) {
    throw ArgumentError.value(
      maxPositions,
      'maxPositions',
      'Must be at least 2.',
    );
  }

  final game = chess.Chess();
  if (!game.load_pgn(pgn)) {
    throw const FormatException('Invalid PGN.');
  }
  final history = game.getHistory({'verbose': true});
  final sampledIndices = _sampleIndices(history.length + 1, maxPositions);
  for (var index = 0; index < history.length; index++) {
    game.undo();
  }

  final positions = <String>[];
  if (sampledIndices.contains(0)) positions.add(game.fen);
  for (var index = 0; index < history.length; index++) {
    final move = history[index];
    if (move is! Map || move['san'] is! String || !game.move(move['san'])) {
      throw const FormatException('PGN contains an invalid move sequence.');
    }
    if (sampledIndices.contains(index + 1)) positions.add(game.fen);
  }
  return positions;
}

List<int> _sampleIndices(int total, int maximum) {
  if (total <= maximum) return List<int>.generate(total, (index) => index);
  return List<int>.generate(
    maximum,
    (index) => (index * (total - 1) / (maximum - 1)).round(),
  );
}
