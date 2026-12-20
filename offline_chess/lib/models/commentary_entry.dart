class CommentaryEntry {
  const CommentaryEntry({
    required this.san,
    required this.label,
    required this.explanation,
    required this.ply,
    required this.moveNumber,
    required this.isBlackMove,
  });

  final String san;
  final String label;
  final String explanation;
  final int ply;
  final int moveNumber;
  final bool isBlackMove;

  String get moveLabel => isBlackMove ? '$moveNumber...' : '$moveNumber.';
}
