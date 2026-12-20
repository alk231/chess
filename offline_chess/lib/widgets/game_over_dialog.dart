import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

class GameOverDialog extends StatefulWidget {
  const GameOverDialog({
    required this.result,
    required this.onRematch,
    required this.onHome,
    this.onAnalyze,
    this.onShare,
    this.win = false,
    super.key,
  });

  final String result;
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
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        AlertDialog(
          title: const Text('Game over'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.result),
              const SizedBox(height: 12),
              const Text('Accuracy and move counts are saved with this game.'),
            ],
          ),
          actions: [
            TextButton(onPressed: widget.onHome, child: const Text('Home')),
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
