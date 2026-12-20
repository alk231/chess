import 'package:chess/chess.dart';

import 'engine_service.dart';

class HintService {
  HintService(this._engine);

  final EngineService _engine;

  Future<({String from, String to, String sentence})?> hint(Chess game) async {
    final result = await _engine.findBestMove(
      game.fen,
      skillLevel: 20,
      moveTimeMs: 800,
    );
    final uci = result.bestMove;
    if (uci == null || uci.length < 4) return null;

    final from = uci.substring(0, 2);
    final to = uci.substring(2, 4);
    final candidates =
        (game.moves({'square': from, 'asObjects': true}) as List<Move>)
            .where(
              (candidate) =>
                  candidate.fromAlgebraic == from &&
                  candidate.toAlgebraic == to,
            )
            .toList();
    if (candidates.isEmpty) return null;
    final move = candidates.first;

    final probe = game.copy();
    probe.move(move);
    final previousPiece = game.get(from);
    final flags =
        game
            .moves({'verbose': true})
            .where(
              (candidate) => candidate['from'] == from && candidate['to'] == to,
            )
            .map((candidate) => candidate['flags'] as String)
            .firstOrNull ??
        '';
    final sentence = move.promotion != null
        ? 'Promotes the pawn.'
        : flags.contains('k') || flags.contains('q')
        ? 'Castling. King safe, rook active.'
        : move.captured != null || flags.contains('e')
        ? 'Wins material by capturing on $to.'
        : probe.in_check
        ? 'Puts the opponent\'s king in check.'
        : previousPiece != null &&
              (previousPiece.type == PieceType.KNIGHT ||
                  previousPiece.type == PieceType.BISHOP) &&
              ((previousPiece.color == Color.WHITE && from[1] == '1') ||
                  (previousPiece.color == Color.BLACK && from[1] == '8'))
        ? 'Develops a piece toward the center.'
        : 'A strong move that improves your position.';
    return (from: from, to: to, sentence: sentence);
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
