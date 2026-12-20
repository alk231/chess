import 'package:chess/chess.dart' as chess;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/game_settings.dart';

class ChessBoard extends StatelessWidget {
  const ChessBoard({
    required this.game,
    required this.flipped,
    required this.enabled,
    required this.selectedSquare,
    required this.legalTargets,
    required this.lastMove,
    required this.hintFrom,
    required this.hintTo,
    required this.showLegalMoves,
    required this.theme,
    required this.onSquare,
    required this.onMove,
    this.pieceSet = 'Classic',
    this.coordinatesOn = true,
    super.key,
  });

  final chess.Chess game;
  final bool flipped;
  final bool enabled;
  final String? selectedSquare;
  final List<String> legalTargets;
  final Map<String, dynamic>? lastMove;
  final String? hintFrom;
  final String? hintTo;
  final bool showLegalMoves;
  final BoardTheme theme;
  final ValueChanged<String> onSquare;
  final void Function(String from, String to) onMove;
  final String pieceSet;
  final bool coordinatesOn;

  static const _pieceSymbols = <String, String>{
    'K': '\u2654',
    'Q': '\u2655',
    'R': '\u2656',
    'B': '\u2657',
    'N': '\u2658',
    'P': '\u2659',
    'k': '\u265A',
    'q': '\u265B',
    'r': '\u265C',
    'b': '\u265D',
    'n': '\u265E',
    'p': '\u265F',
  };

  @override
  Widget build(BuildContext context) {
    final kingSquare = game.in_check
        ? chess.Chess.algebraic(game.kings[game.turn])
        : null;
    return RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildGrid(context, kingSquare),
              if (hintFrom != null && hintTo != null)
                IgnorePointer(
                  child: CustomPaint(
                    painter: _MoveArrowPainter(
                      from: hintFrom!,
                      to: hintTo!,
                      flipped: flipped,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid(BuildContext context, String? kingSquare) {
    final rows = <Widget>[];
    for (var row = 0; row < 8; row++) {
      final rank = flipped ? row + 1 : 8 - row;
      final squares = <Widget>[];
      for (var column = 0; column < 8; column++) {
        final fileCode = flipped ? 104 - column : 97 + column;
        final square = '${String.fromCharCode(fileCode)}$rank';
        squares.add(
          Expanded(
            child: _buildSquare(context, square, row, column, kingSquare),
          ),
        );
      }
      rows.add(Expanded(child: Row(children: squares)));
    }
    return Column(children: rows);
  }

  Widget _buildSquare(
    BuildContext context,
    String square,
    int row,
    int column,
    String? kingSquare,
  ) {
    final isLight = (row + column).isEven;
    final baseColor = Color(isLight ? theme.colors.light : theme.colors.dark);
    final piece = game.get(square);
    final symbol = piece == null
        ? null
        : _pieceSymbols[piece.color == chess.Color.WHITE
              ? piece.type.name.toUpperCase()
              : piece.type.name];
    final isSelected = selectedSquare == square;
    final isLastMove = lastMove?['from'] == square || lastMove?['to'] == square;
    final isKingInCheck = kingSquare == square;
    final isTarget = showLegalMoves && legalTargets.contains(square);
    final labelColor = isLight
        ? Color(theme.colors.dark)
        : Color(theme.colors.light);

    return DragTarget<String>(
      onAcceptWithDetails: enabled
          ? (details) => onMove(details.data, square)
          : null,
      builder: (context, candidates, rejected) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onSquare(square) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            color: isKingInCheck
                ? const Color(0xFFDA5959)
                : isSelected
                ? const Color(0xFFBACA44)
                : isLastMove
                ? Color.alphaBlend(const Color(0x667F8F35), baseColor)
                : candidates.isNotEmpty
                ? Color.alphaBlend(const Color(0x6681A7D8), baseColor)
                : baseColor,
            child: Stack(
              children: [
                if (coordinatesOn && column == 0)
                  Positioned(
                    left: 3,
                    top: 1,
                    child: Text(
                      square[1],
                      style: TextStyle(
                        color: labelColor.withValues(alpha: 0.8),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (coordinatesOn && row == 7)
                  Positioned(
                    right: 3,
                    bottom: 1,
                    child: Text(
                      square[0],
                      style: TextStyle(
                        color: labelColor.withValues(alpha: 0.8),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (isTarget && piece == null)
                  Center(
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: const BoxDecoration(
                        color: Color(0x66777777),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                if (isTarget && piece != null)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: const Color(0xAA333333),
                          width: 4,
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                if (symbol != null && piece != null)
                  Center(
                    child: AnimatedScale(
                      scale: isLastMove ? 1.04 : 1,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOutCubic,
                        child: enabled && piece.color == game.turn
                            ? Draggable<String>(
                                key: ValueKey('$square-${symbol.hashCode}'),
                                data: square,
                                feedback: Transform.scale(
                                  scale: 1.08,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: SizedBox(
                                      width: 50,
                                      height: 50,
                                      child: _piece(symbol, piece.color),
                                    ),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.25,
                                  child: _piece(symbol, piece.color),
                                ),
                                child: _piece(symbol, piece.color),
                              )
                            : _piece(
                                symbol,
                                piece.color,
                                key: ValueKey('$square-${symbol.hashCode}'),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _piece(String symbol, chess.Color color, {Key? key}) {
    if (pieceSet != 'Classic') {
      const names = <String, String>{
        '\u2654': 'K',
        '\u2655': 'Q',
        '\u2656': 'R',
        '\u2657': 'B',
        '\u2658': 'N',
        '\u2659': 'P',
        '\u265A': 'K',
        '\u265B': 'Q',
        '\u265C': 'R',
        '\u265D': 'B',
        '\u265E': 'N',
        '\u265F': 'P',
      };
      final side = color == chess.Color.WHITE ? 'w' : 'b';
      final folder = pieceSet == 'Merida' ? 'merida' : 'cburnett';
      final name = names[symbol]!;
      return SvgPicture.asset(
        key: key,
        'assets/pieces/$folder/$side$name.svg',
        fit: BoxFit.contain,
      );
    }
    return FittedBox(
      key: key,
      fit: BoxFit.contain,
      child: Text(
        symbol,
        style: TextStyle(
          fontSize: 54,
          height: 1,
          color: color == chess.Color.WHITE
              ? const Color(0xFFFAFAFA)
              : const Color(0xFF202020),
          shadows: color == chess.Color.WHITE
              ? const [
                  Shadow(
                    color: Color(0xFF252525),
                    offset: Offset(0.7, 1),
                    blurRadius: 1.5,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}

class _MoveArrowPainter extends CustomPainter {
  const _MoveArrowPainter({
    required this.from,
    required this.to,
    required this.flipped,
  });

  final String from;
  final String to;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    final start = _center(from, size);
    final end = _center(to, size);
    final paint = Paint()
      ..color = const Color(0xCC3283D1)
      ..strokeWidth = size.width / 34
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(start, end, paint);

    final direction = (end - start);
    final unit = direction / direction.distance;
    final perpendicular = Offset(-unit.dy, unit.dx);
    final tip = end - unit * (size.width / 16);
    final arrowPaint = Paint()
      ..color = paint.color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(
        tip.dx + perpendicular.dx * size.width / 30,
        tip.dy + perpendicular.dy * size.width / 30,
      )
      ..lineTo(
        tip.dx - perpendicular.dx * size.width / 30,
        tip.dy - perpendicular.dy * size.width / 30,
      )
      ..close();
    canvas.drawPath(path, arrowPaint);
  }

  Offset _center(String square, Size size) {
    final file = square.codeUnitAt(0) - 97;
    final rank = int.parse(square[1]) - 1;
    final x = flipped ? 7 - file : file;
    final y = flipped ? rank : 7 - rank;
    final cell = size.width / 8;
    return Offset((x + 0.5) * cell, (y + 0.5) * cell);
  }

  @override
  bool shouldRepaint(covariant _MoveArrowPainter oldDelegate) =>
      from != oldDelegate.from ||
      to != oldDelegate.to ||
      flipped != oldDelegate.flipped;
}
