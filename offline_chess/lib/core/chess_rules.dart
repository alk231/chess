import 'dart:math';

String classifyCentipawnLoss(int loss) {
  if (loss <= 30) return 'Good';
  if (loss <= 100) return 'Inaccuracy';
  if (loss <= 250) return 'Mistake';
  return 'Blunder';
}

int updateElo(int playerRating, int opponentRating, double score, int k) {
  final expected = 1 / (1 + pow(10, (opponentRating - playerRating) / 400));
  return (playerRating + k * (score - expected)).round();
}

String importPgnRoundTrip(List<String> sanMoves) {
  final text = StringBuffer();
  for (var index = 0; index < sanMoves.length; index++) {
    if (text.isNotEmpty) text.write(' ');
    if (index.isEven) {
      text.write('${index ~/ 2 + 1}. ');
    } else if (index == 1) {
      text.write('1... ');
    } else {
      text.write('${index ~/ 2 + 1}... ');
    }
    text.write(sanMoves[index]);
  }
  return text.toString();
}

String? drawReason({
  required bool isCheckmate,
  required bool isStalemate,
  required bool insufficientMaterial,
  required bool threefoldRepetition,
  required int halfMoves,
}) {
  if (isCheckmate) return 'Checkmate';
  if (isStalemate) return 'Draw by stalemate';
  if (insufficientMaterial) return 'Draw by insufficient material';
  if (threefoldRepetition) return 'Draw by threefold repetition';
  if (halfMoves >= 100) return 'Draw by the fifty-move rule';
  return null;
}
