import 'dart:math';

String classifyMove({required int lossCentipawns, required bool isTopMove}) {
  if (isTopMove) return 'Best';
  if (lossCentipawns <= 30) return 'Good';
  if (lossCentipawns <= 100) return 'Inaccuracy';
  if (lossCentipawns <= 250) return 'Mistake';
  return 'Blunder';
}

double accuracyFromCentipawnLoss(List<int> losses) {
  if (losses.isEmpty) return 100;
  final average =
      losses.fold<int>(0, (sum, loss) => sum + loss) / losses.length;
  return (100 * (1 / (1 + average / 100))).clamp(0, 100).toDouble();
}

double eloUpdate({
  required int rating,
  required int opponentRating,
  required double score,
  int k = 32,
}) {
  final expected = 1 / (1 + pow(10, (opponentRating - rating) / 400));
  return rating + k * (score - expected);
}
