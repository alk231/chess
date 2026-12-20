import '../models/commentary_entry.dart';

class CommentaryService {
  static String moveNumberForPly(int ply) => ((ply + 1) ~/ 2).toString();

  static bool isBlackPly(int ply) => ply.isEven;

  CommentaryEntry create({
    required Map<String, dynamic> move,
    required int? beforeWhiteCp,
    required int? afterWhiteCp,
    required bool moverIsWhite,
    required int ply,
    required int? bestMoveCp,
  }) {
    final san = move['san'] as String? ?? '';
    final flags = move['flags'] as String? ?? '';
    final captured = move['captured'] != null || flags.contains('e');
    final promotion = san.contains('=');
    final check = san.contains('+') || san.contains('#');

    String label;
    String explanation;
    final loss = beforeWhiteCp == null || afterWhiteCp == null
        ? 0
        : moverIsWhite
        ? (beforeWhiteCp - afterWhiteCp).clamp(-9999, 9999)
        : (afterWhiteCp - beforeWhiteCp).clamp(-9999, 9999);

    if (flags.contains('k') || flags.contains('q')) {
      label = 'Best';
      explanation = 'Castling. King safe, rook active.';
    } else if (promotion) {
      label = 'Great';
      explanation = 'Promotion. A pawn becomes a powerful $san.';
    } else if (captured) {
      label = loss > 250 ? 'Mistake' : 'Good';
      explanation =
          'Captures material on ${move['to'] ?? 'the target square'}.';
    } else if (check) {
      label = loss > 250 ? 'Inaccuracy' : 'Great';
      explanation = 'Gives check and forces the king to respond.';
    } else {
      if (loss <= 30) {
        label = 'Good';
        final variants = [
          'The $san move keeps development and the pawn structure in balance.',
          '$san develops with purpose and avoids an immediate material loss.',
          '$san is practical, preserving a stable position for the next phase.',
        ];
        explanation = variants[ply % variants.length];
      } else if (loss <= 100) {
        label = 'Inaccuracy';
        explanation =
            '$san costs about $loss cp. A quieter, more exact continuation was available.';
      } else if (loss <= 250) {
        label = 'Mistake';
        explanation =
            '$san gives away about $loss cp and leaves a useful weak square or piece.';
      } else {
        label = 'Blunder';
        explanation =
            'The $san move drops $loss cp and sharply worsens the position.';
      }
    }

    return CommentaryEntry(
      san: san,
      label: label,
      explanation: explanation,
      ply: ply,
      moveNumber: int.parse(moveNumberForPly(ply)),
      isBlackMove: isBlackPly(ply),
    );
  }
}
