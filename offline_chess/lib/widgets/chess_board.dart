import 'dart:async';
import 'dart:math' as math;

import 'package:chess/chess.dart' as chess;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/game_settings.dart';

class ChessBoard extends StatefulWidget {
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
    this.pieceSet = 'Cburnett',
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

  @override
  State<ChessBoard> createState() => _ChessBoardState();
}

class _ChessBoardState extends State<ChessBoard> {
  static final Set<String> _preloadedPieceSets = {};
  final Map<String, String> _idsBySquare = {};
  final Map<String, chess.Piece> _piecesById = {};
  final Map<String, _FadingPiece> _fadingPieces = {};
  int _nextPieceId = 0;
  int _lastPly = -1;
  String? _lastMoveKey;
  String? _dragFrom;
  Offset? _dragPosition;
  String? _hoverSquare;

  @override
  void initState() {
    super.initState();
    _resetPieceIds(widget.game);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(_precachePieces());
  }

  @override
  void didUpdateWidget(covariant ChessBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pieceSet != widget.pieceSet) {
      unawaited(_precachePieces());
    }
    final ply = widget.game.getHistory().length;
    final moveKey =
        '${widget.lastMove?['from']}:${widget.lastMove?['to']}:${widget.lastMove?['san']}';
    if (ply < _lastPly || (ply > _lastPly && moveKey != _lastMoveKey)) {
      if (ply == _lastPly + 1 && widget.lastMove != null) {
        _applyTrackedMove(widget.game, widget.lastMove!);
      } else {
        _resetPieceIds(widget.game);
      }
    }
    _lastPly = ply;
    _lastMoveKey = moveKey;
    if (oldWidget.game.fen != widget.game.fen) {
      _hoverSquare = null;
    }
  }

  Future<void> _precachePieces() async {
    if (widget.pieceSet == 'Classic' ||
        _preloadedPieceSets.contains(widget.pieceSet)) {
      return;
    }
    final folder = widget.pieceSet == 'Merida' ? 'merida' : 'cburnett';
    const pieces = ['K', 'Q', 'R', 'B', 'N', 'P'];
    try {
      await Future.wait([
        for (final side in ['w', 'b'])
          for (final piece in pieces)
            SvgAssetLoader('assets/pieces/$folder/$side$piece.svg')
                .loadBytes(context),
      ]);
      _preloadedPieceSets.add(widget.pieceSet);
    } catch (error, stack) {
      debugPrint('Could not precache SVG pieces: $error\n$stack');
    }
  }

  void _resetPieceIds(chess.Chess game) {
    _idsBySquare.clear();
    _piecesById.clear();
    _fadingPieces.clear();
    for (var rank = 1; rank <= 8; rank++) {
      for (var file = 0; file < 8; file++) {
        final square = '${String.fromCharCode(97 + file)}$rank';
        final piece = game.get(square);
        if (piece == null) continue;
        final id = 'piece-${_nextPieceId++}';
        _idsBySquare[square] = id;
        _piecesById[id] = piece;
      }
    }
    _lastPly = game.getHistory().length;
    _lastMoveKey =
        '${widget.lastMove?['from']}:${widget.lastMove?['to']}:${widget.lastMove?['san']}';
  }

  void _applyTrackedMove(chess.Chess game, Map<String, dynamic> move) {
    final from = move['from'] as String?;
    final to = move['to'] as String?;
    if (from == null || to == null) {
      _resetPieceIds(game);
      return;
    }
    final movingId = _idsBySquare.remove(from);
    final flags = move['flags'] as String? ?? '';
    final capturedSquare = flags.contains('e') ? '${to[0]}${from[1]}' : to;
    final capturedId = _idsBySquare.remove(capturedSquare);
    if (capturedId != null) {
      final capturedPiece = _piecesById[capturedId];
      if (capturedPiece != null) {
        _fadingPieces[capturedId] = _FadingPiece(
          id: capturedId,
          square: capturedSquare,
          piece: capturedPiece,
        );
        Timer(const Duration(milliseconds: 190), () {
          if (!mounted) return;
          setState(() {
            _fadingPieces.remove(capturedId);
            _piecesById.remove(capturedId);
          });
        });
      }
    }
    if (movingId != null) {
      _idsBySquare[to] = movingId;
      final updatedPiece = game.get(to);
      if (updatedPiece != null) _piecesById[movingId] = updatedPiece;
    }

    if (flags.contains('k') || flags.contains('q')) {
      final rank = from[1];
      final rookFrom = flags.contains('k') ? 'h$rank' : 'a$rank';
      final rookTo = flags.contains('k') ? 'f$rank' : 'd$rank';
      final rookId = _idsBySquare.remove(rookFrom);
      if (rookId != null) _idsBySquare[rookTo] = rookId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boardSize = math.min(
                constraints.maxWidth,
                constraints.maxHeight,
              );
              final cellSize = boardSize / 8;
              return SizedBox.square(
                dimension: boardSize,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: widget.enabled
                      ? (details) =>
                            _onTap(_squareAt(details.localPosition, cellSize))
                      : null,
                  onPanStart: widget.enabled
                      ? (details) =>
                            _onDragStart(details.localPosition, cellSize)
                      : null,
                  onPanUpdate: widget.enabled
                      ? (details) =>
                            _onDragUpdate(details.localPosition, cellSize)
                      : null,
                  onPanEnd: widget.enabled ? (_) => _onDragEnd(cellSize) : null,
                  onPanCancel: _clearDrag,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _BoardPainter(
                            colors: widget.theme.colors,
                            flipped: widget.flipped,
                            selectedSquare: widget.selectedSquare,
                            legalTargets: widget.showLegalMoves
                                ? widget.legalTargets
                                : const [],
                            lastMove: widget.lastMove,
                            kingInCheck: widget.game.in_check
                                ? chess.Chess.algebraic(
                                    widget.game.kings[widget.game.turn],
                                  )
                                : null,
                            hoveredSquare: _hoverSquare,
                            hintFrom: widget.hintFrom,
                            hintTo: widget.hintTo,
                            coordinatesOn: widget.coordinatesOn,
                            coordinateColor: scheme.onSurface,
                          ),
                        ),
                      ),
                      ..._idsBySquare.entries.map((entry) {
                        final piece = _piecesById[entry.value];
                        if (piece == null || entry.key == _dragFrom) {
                          return const SizedBox.shrink();
                        }
                        final position = _offsetFor(entry.key, boardSize / 8);
                        return AnimatedPositioned(
                          key: ValueKey(entry.value),
                          left: position.dx,
                          top: position.dy,
                          width: cellSize,
                          height: cellSize,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          child: IgnorePointer(
                            child: _pieceWidget(piece, cellSize),
                          ),
                        );
                      }),
                      ..._fadingPieces.values.map((fading) {
                        final position = _offsetFor(fading.square, cellSize);
                        return Positioned(
                          key: ValueKey('fading-${fading.id}'),
                          left: position.dx,
                          top: position.dy,
                          width: cellSize,
                          height: cellSize,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 1, end: 0),
                            duration: const Duration(milliseconds: 180),
                            builder: (context, opacity, child) =>
                                Opacity(opacity: opacity, child: child),
                            child: _pieceWidget(fading.piece, cellSize),
                          ),
                        );
                      }),
                      if (_dragFrom != null && _dragPosition != null)
                        Positioned(
                          left: _dragPosition!.dx - cellSize / 2,
                          top: _dragPosition!.dy - cellSize / 2,
                          width: cellSize,
                          height: cellSize,
                          child: IgnorePointer(
                            child: Transform.scale(
                              scale: 1.12,
                              child: _pieceWidget(
                                widget.game.get(_dragFrom!)!,
                                cellSize,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _onTap(String square) {
    final from = widget.selectedSquare;
    if (from != null && widget.legalTargets.contains(square)) {
      widget.onMove(from, square);
    } else {
      widget.onSquare(square);
    }
  }

  void _onDragStart(Offset position, double cellSize) {
    final square = _squareAt(position, cellSize);
    final piece = widget.game.get(square);
    if (piece == null || piece.color != widget.game.turn) return;
    setState(() {
      _dragFrom = square;
      _dragPosition = position;
      _hoverSquare = square;
    });
  }

  void _onDragUpdate(Offset position, double cellSize) {
    if (_dragFrom == null) return;
    final target = _squareAt(position, cellSize);
    setState(() {
      _dragPosition = position;
      _hoverSquare = target;
    });
  }

  void _onDragEnd(double cellSize) {
    final from = _dragFrom;
    final to = _hoverSquare;
    _clearDrag();
    if (from == null || to == null || from == to) return;
    if (widget.legalTargets.contains(to) ||
        widget.game.get(from) != null && widget.game.get(to) != null) {
      widget.onMove(from, to);
    } else {
      widget.onSquare(to);
    }
  }

  void _clearDrag() {
    if (!mounted) return;
    setState(() {
      _dragFrom = null;
      _dragPosition = null;
      _hoverSquare = null;
    });
  }

  String _squareAt(Offset position, double cellSize) {
    final file = (position.dx / cellSize).floor().clamp(0, 7);
    final row = (position.dy / cellSize).floor().clamp(0, 7);
    final algebraicFile = widget.flipped ? 7 - file : file;
    final rank = widget.flipped ? row + 1 : 8 - row;
    return '${String.fromCharCode(97 + algebraicFile)}$rank';
  }

  Offset _offsetFor(String square, double cellSize) {
    final file = square.codeUnitAt(0) - 97;
    final rank = int.parse(square[1]) - 1;
    final column = widget.flipped ? 7 - file : file;
    final row = widget.flipped ? rank : 7 - rank;
    return Offset(column * cellSize, row * cellSize);
  }

  Widget _pieceWidget(chess.Piece piece, double size) {
    final type = piece.type.name.toUpperCase();
    final color = piece.color == chess.Color.WHITE;
    if (widget.pieceSet != 'Classic') {
      final folder = widget.pieceSet == 'Merida' ? 'merida' : 'cburnett';
      return SvgPicture.asset(
        'assets/pieces/$folder/${color ? 'w' : 'b'}$type.svg',
        fit: BoxFit.contain,
        width: size,
        height: size,
      );
    }
    const symbols = <String, String>{
      'K': '\u2654',
      'Q': '\u2655',
      'R': '\u2656',
      'B': '\u2657',
      'N': '\u2658',
      'P': '\u2659',
    };
    final symbol = symbols[type]!;
    return FittedBox(
      fit: BoxFit.contain,
      child: Text(
        color ? symbol : String.fromCharCode(symbol.codeUnitAt(0) + 6),
        style: TextStyle(
          fontSize: size * 0.9,
          height: 1,
          color: color ? const Color(0xFFFAFAFA) : const Color(0xFF202020),
          shadows: color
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

class _FadingPiece {
  const _FadingPiece({
    required this.id,
    required this.square,
    required this.piece,
  });

  final String id;
  final String square;
  final chess.Piece piece;
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter({
    required this.colors,
    required this.flipped,
    required this.selectedSquare,
    required this.legalTargets,
    required this.lastMove,
    required this.kingInCheck,
    required this.hoveredSquare,
    required this.hintFrom,
    required this.hintTo,
    required this.coordinatesOn,
    required this.coordinateColor,
  });

  final ColorPair colors;
  final bool flipped;
  final String? selectedSquare;
  final List<String> legalTargets;
  final Map<String, dynamic>? lastMove;
  final String? kingInCheck;
  final String? hoveredSquare;
  final String? hintFrom;
  final String? hintTo;
  final bool coordinatesOn;
  final Color coordinateColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    final light = Color(colors.light);
    final dark = Color(colors.dark);
    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 8; column++) {
        final square = _squareAt(row, column);
        final rect = Rect.fromLTWH(column * cell, row * cell, cell, cell);
        final isLight = (row + column).isEven;
        final base = isLight ? light : dark;
        canvas.drawRect(rect, Paint()..color = base);

        if (lastMove?['from'] == square || lastMove?['to'] == square) {
          canvas.drawRect(rect, Paint()..color = const Color(0x667F8F35));
        }
        if (selectedSquare == square) {
          canvas.drawRect(rect, Paint()..color = const Color(0x77E3B341));
        }
        if (hoveredSquare == square) {
          canvas.drawRect(rect, Paint()..color = const Color(0x5581A7D8));
        }
        if (kingInCheck == square) {
          canvas.drawRect(
            rect,
            Paint()
              ..shader = const RadialGradient(
                colors: [Color(0x99E53935), Color(0x22E53935)],
              ).createShader(rect),
          );
        }
        if (legalTargets.contains(square)) {
          final paint = Paint()
            ..color = const Color(0x88777777)
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.075;
          if (lastMove?['to'] == square) {
            canvas.drawCircle(rect.center, cell * 0.39, paint);
          } else {
            canvas.drawCircle(
              rect.center,
              cell * 0.12,
              Paint()..color = const Color(0x66777777),
            );
          }
        }
        if (coordinatesOn && (column == 0 || row == 7)) {
          final label = column == 0 ? square[1] : square[0];
          final text = TextPainter(
            text: TextSpan(
              text: label,
              style: TextStyle(
                color: coordinateColor.withValues(alpha: 0.8),
                fontSize: math.max(8, cell * 0.13),
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final x = column == 0 ? 3.0 : rect.right - text.width - 3;
          final y = column == 0 ? 1.0 : rect.bottom - text.height - 1;
          text.paint(canvas, Offset(x, y));
        }
      }
    }
    if (hintFrom != null && hintTo != null) {
      _paintArrow(canvas, size, cell);
    }
  }

  String _squareAt(int row, int column) {
    final file = flipped ? 7 - column : column;
    final rank = flipped ? row + 1 : 8 - row;
    return '${String.fromCharCode(97 + file)}$rank';
  }

  void _paintArrow(Canvas canvas, Size size, double cell) {
    final start = _center(hintFrom!, size, cell);
    final end = _center(hintTo!, size, cell);
    final direction = end - start;
    if (direction.distance == 0) return;
    final unit = direction / direction.distance;
    final perpendicular = Offset(-unit.dy, unit.dx);
    final tip = end - unit * (cell * 0.25);
    final paint = Paint()
      ..color = const Color(0xCC3283D1)
      ..strokeWidth = cell * 0.09
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(start, tip, paint);
    final path = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(
        tip.dx + perpendicular.dx * cell * 0.18,
        tip.dy + perpendicular.dy * cell * 0.18,
      )
      ..lineTo(
        tip.dx - perpendicular.dx * cell * 0.18,
        tip.dy - perpendicular.dy * cell * 0.18,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = paint.color);
  }

  Offset _center(String square, Size size, double cell) {
    final file = square.codeUnitAt(0) - 97;
    final rank = int.parse(square[1]) - 1;
    final column = flipped ? 7 - file : file;
    final row = flipped ? rank : 7 - rank;
    return Offset((column + 0.5) * cell, (row + 0.5) * cell);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      colors != oldDelegate.colors ||
      flipped != oldDelegate.flipped ||
      selectedSquare != oldDelegate.selectedSquare ||
      !_listEquals(legalTargets, oldDelegate.legalTargets) ||
      lastMove?['from'] != oldDelegate.lastMove?['from'] ||
      lastMove?['to'] != oldDelegate.lastMove?['to'] ||
      kingInCheck != oldDelegate.kingInCheck ||
      hoveredSquare != oldDelegate.hoveredSquare ||
      hintFrom != oldDelegate.hintFrom ||
      hintTo != oldDelegate.hintTo ||
      coordinatesOn != oldDelegate.coordinatesOn ||
      coordinateColor != oldDelegate.coordinateColor;

  bool _listEquals(List<String> first, List<String> second) {
    if (identical(first, second)) return true;
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }
}
