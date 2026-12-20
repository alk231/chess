class CommentaryEntry {
  const CommentaryEntry({
    required this.san,
    required this.label,
    required this.explanation,
    required this.ply,
    required this.moveNumber,
    required this.isBlackMove,
    this.status = 'ready',
    this.beforeFen,
    this.afterFen,
    this.bestMove,
  });

  final String san;
  final String label;
  final String explanation;
  final int ply;
  final int moveNumber;
  final bool isBlackMove;
  final String status;
  final String? beforeFen;
  final String? afterFen;
  final String? bestMove;

  String get moveLabel => isBlackMove ? '$moveNumber...' : '$moveNumber.';

  CommentaryEntry copyWith({
    String? san,
    String? label,
    String? explanation,
    int? ply,
    int? moveNumber,
    bool? isBlackMove,
    String? status,
    String? beforeFen,
    String? afterFen,
    String? bestMove,
  }) => CommentaryEntry(
    san: san ?? this.san,
    label: label ?? this.label,
    explanation: explanation ?? this.explanation,
    ply: ply ?? this.ply,
    moveNumber: moveNumber ?? this.moveNumber,
    isBlackMove: isBlackMove ?? this.isBlackMove,
    status: status ?? this.status,
    beforeFen: beforeFen ?? this.beforeFen,
    afterFen: afterFen ?? this.afterFen,
    bestMove: bestMove ?? this.bestMove,
  );
}
