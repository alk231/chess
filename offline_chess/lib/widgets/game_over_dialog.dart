import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

class GameOverDialog extends StatefulWidget {
  const GameOverDialog({
    required this.result,
    required this.onRematch,
    required this.onHome,
    this.whiteAccuracy = 100,
    this.blackAccuracy = 100,
    this.whiteClassifications = const {},
    this.blackClassifications = const {},
    this.onAnalyze,
    this.onShare,
    this.win = false,
    super.key,
  });

  final String result;
  final double whiteAccuracy;
  final double blackAccuracy;
  final Map<String, int> whiteClassifications;
  final Map<String, int> blackClassifications;
  final VoidCallback onRematch;
  final VoidCallback onHome;
  final VoidCallback? onAnalyze;
  final VoidCallback? onShare;
  final bool win;

  @override
  State<GameOverDialog> createState() => _GameOverDialogState();
}

class _GameOverDialogState extends State<GameOverDialog> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    if (widget.win) _confetti.play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        SafeArea(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Game over',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(widget.result),
                const SizedBox(height: 12),
                Text(
                  'White accuracy ${widget.whiteAccuracy.toStringAsFixed(0)}% · '
                  'Black accuracy ${widget.blackAccuracy.toStringAsFixed(0)}%',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _ClassificationSummary(
                      side: 'White',
                      counts: widget.whiteClassifications,
                    ),
                    _ClassificationSummary(
                      side: 'Black',
                      counts: widget.blackClassifications,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: widget.onHome,
                      child: const Text('Home'),
                    ),
                    if (widget.onShare != null)
                      TextButton(
                        onPressed: widget.onShare,
                        child: const Text('Share PGN'),
                      ),
                    if (widget.onAnalyze != null)
                      TextButton(
                        onPressed: widget.onAnalyze,
                        child: const Text('Analyze'),
                      ),
                    FilledButton(
                      onPressed: widget.onRematch,
                      child: const Text('Rematch'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          colors: const [
            Color(0xFF1F7A5C),
            Color(0xFFE3B341),
            Colors.white,
            Colors.blue,
          ],
        ),
      ],
    );
  }
}

class _ClassificationSummary extends StatelessWidget {
  const _ClassificationSummary({required this.side, required this.counts});

  final String side;
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final summary = counts.entries
        .map((entry) => '${entry.key} ${entry.value}')
        .join(' · ');
    return Text(
      '$side: ${summary.isEmpty ? 'No classified moves yet' : summary}',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
