import 'package:chess/chess.dart' as chess;

import '../models/commentary_entry.dart';

class CommentaryService {
  static String moveNumberForPly(int ply) => ((ply + 1) ~/ 2).toString();

  static bool isBlackPly(int ply) => ply.isEven;

  static bool isAnalysisCurrent({
    required List<String> currentMoves,
    required int ply,
    required String san,
    required String beforeFen,
    required String afterFen,
  }) {
    if (ply < 1 || currentMoves.length < ply || currentMoves[ply - 1] != san) {
      return false;
    }
    final replay = chess.Chess();
    for (var index = 0; index < ply; index++) {
      final before = replay.fen;
      if (!replay.move(currentMoves[index])) return false;
      if (index == ply - 1) {
        return before == beforeFen && replay.fen == afterFen;
      }
    }
    return false;
  }

  static String classifyLoss({
    required int lossCentipawns,
    required bool isTopMove,
    bool isBook = false,
    bool isBrilliant = false,
    bool isOnlyMove = false,
  }) {
    if (isBook) return 'Book';
    if (isBrilliant && lossCentipawns <= 20) return 'Brilliant';
    if (isOnlyMove && isTopMove) return 'Great';
    if (isTopMove) return 'Best';
    if (lossCentipawns <= 30) return 'Good';
    if (lossCentipawns <= 100) return 'Inaccuracy';
    if (lossCentipawns <= 250) return 'Mistake';
    return 'Blunder';
  }

  CommentaryEntry analysing({
    required Map<String, dynamic> move,
    required int ply,
    required String beforeFen,
    required String afterFen,
  }) {
    final san = move['san'] as String? ?? '';
    return CommentaryEntry(
      san: san,
      label: 'Analysing',
      explanation: 'Checking this position…',
      ply: ply,
      moveNumber: int.parse(moveNumberForPly(ply)),
      isBlackMove: isBlackPly(ply),
      status: 'analysing',
      beforeFen: beforeFen,
      afterFen: afterFen,
    );
  }

  CommentaryEntry create({
    required Map<String, dynamic> move,
    required int? beforeWhiteCp,
    required int? afterWhiteCp,
    required bool moverIsWhite,
    required int ply,
    required int? bestMoveCp,
    String? bestMove,
    bool isTopMove = false,
    bool isBook = false,
    bool isBrilliant = false,
    bool isOnlyMove = false,
    String? beforeFen,
    String? afterFen,
  }) {
    final san = move['san'] as String? ?? '';
    final loss = centipawnLoss(
      beforeWhiteCp: beforeWhiteCp,
      afterWhiteCp: afterWhiteCp,
      moverIsWhite: moverIsWhite,
    );
    final label = classifyLoss(
      lossCentipawns: loss,
      isTopMove: isTopMove,
      isBook: isBook,
      isBrilliant: isBrilliant,
      isOnlyMove: isOnlyMove,
    );
    final explanation = _explanation(
      move: move,
      san: san,
      ply: ply,
      label: label,
      loss: loss,
      bestMove: bestMove,
    );

    return CommentaryEntry(
      san: san,
      label: label,
      explanation: explanation,
      ply: ply,
      moveNumber: int.parse(moveNumberForPly(ply)),
      isBlackMove: isBlackPly(ply),
      beforeFen: beforeFen,
      afterFen: afterFen,
      bestMove: bestMove,
    );
  }

  static int centipawnLoss({
    required int? beforeWhiteCp,
    required int? afterWhiteCp,
    required bool moverIsWhite,
  }) {
    if (beforeWhiteCp == null || afterWhiteCp == null) return 0;
    final loss = moverIsWhite
        ? beforeWhiteCp - afterWhiteCp
        : afterWhiteCp - beforeWhiteCp;
    return loss.clamp(0, 100000);
  }

  String _explanation({
    required Map<String, dynamic> move,
    required String san,
    required int ply,
    required String label,
    required int loss,
    required String? bestMove,
  }) {
    final flags = move['flags'] as String? ?? '';
    final captured = move['captured'] != null || flags.contains('e');
    final check = san.contains('+') || san.contains('#');
    final castle = flags.contains('k') || flags.contains('q');
    final special = <String>[
      if (castle) 'Castles to improve king safety.',
      if (captured) 'Captures on ${move['to'] ?? 'the target square'}.',
      if (check) 'Gives check.',
      if (san.contains('=')) 'Promotes the pawn.',
    ];
    final variants = switch (label) {
      'Book' => [
        'This follows a recognized opening line.',
        'A known book move; development remains on track.',
        'The position is still following established opening theory.',
        'A familiar continuation from the opening catalog.',
      ],
      'Brilliant' => [
        'A precise sacrifice keeps the initiative and improves your position.',
        'The material offer is justified by the active continuation.',
        'A bold piece investment works because the follow-up stays strong.',
        'This sacrifice is sound and creates lasting pressure.',
      ],
      'Great' => [
        'A difficult best move; the other continuations fall short.',
        'The only strong continuation, played accurately.',
        'A precise move that keeps the position under control.',
        'The standout move in this position.',
      ],
      'Best' => [
        'The engine’s top choice for this position.',
        'Accurate play; this is the strongest continuation.',
        'A best move that keeps the position balanced or better.',
        'The strongest move available here.',
      ],
      'Good' => [
        '$san keeps the position stable and your pieces active.',
        '$san develops with purpose and preserves the position.',
        'A sound continuation that avoids a significant drawback.',
        '$san is a practical move that keeps useful options open.',
      ],
      'Inaccuracy' => [
        'Better was ${bestMove ?? 'a more accurate move'}; this loses about ${_pawnPhrase(loss)}.',
        'A better continuation was ${bestMove ?? 'available'}; the move gives up about ${_pawnPhrase(loss)}.',
        'This leaves a better option in ${bestMove ?? 'the position'} and drops about ${_pawnPhrase(loss)}.',
        'The position would be stronger after ${bestMove ?? 'a more accurate move'}; about ${_pawnPhrase(loss)} are lost.',
      ],
      'Mistake' => [
        'Better was ${bestMove ?? 'a stronger continuation'}; this drops about ${_pawnPhrase(loss)}.',
        '${bestMove ?? 'A stronger move'} was better. This gives up about ${_pawnPhrase(loss)}.',
        'This misses ${bestMove ?? 'the best continuation'} and loses about ${_pawnPhrase(loss)}.',
        'A costly inaccuracy: about ${_pawnPhrase(loss)} are lost versus ${bestMove ?? 'the best move'}.',
      ],
      'Blunder' => [
        'Better was ${bestMove ?? 'a safer move'}; this drops about ${_pawnPhrase(loss)}.',
        'This misses ${bestMove ?? 'the best defense'} and loses about ${_pawnPhrase(loss)}.',
        'The position worsens sharply; ${bestMove ?? 'a stronger move'} was available.',
        'A serious error gives up about ${_pawnPhrase(loss)}.',
      ],
      _ => ['Analysis is not available for this move yet.'],
    };
    final variantIndex = (ply + san.hashCode).abs() % variants.length;
    return <String>[variants[variantIndex], ...special].join(' ');
  }

  String _pawnPhrase(int centipawns) {
    final pawns = centipawns / 100;
    final formatted = pawns == pawns.roundToDouble()
        ? pawns.toStringAsFixed(0)
        : pawns.toStringAsFixed(1);
    return '$formatted ${formatted == '1' ? 'pawn' : 'pawns'}';
  }
}
