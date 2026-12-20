import 'package:flutter/material.dart';

import '../../data/local_database.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  int _correct = 0;
  int _selected = -1;
  List<Map<String, Object?>> _spots = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final spots = await LocalDatabase.instance.weakSpots();
    if (!mounted) return;
    setState(() => _spots = spots);
  }

  void _choose(int index) {
    setState(() {
      _selected = index;
      if (index == 1) {
        _correct++;
        if (_spots.isNotEmpty) {
          final id = (_spots.first['id'] as num).toInt();
          final previous =
              (_spots.first['correct_streak'] as num?)?.toInt() ?? 0;
          LocalDatabase.instance.updateWeakSpotStreak(id, previous + 1);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final spot = _spots.isEmpty ? null : _spots.first;
    final bestMove = spot?['best_move'] as String? ?? 'Nxe5';
    final playedMove = spot?['played_move'] as String? ?? 'Nc3';
    final phase = spot?['phase'] as String? ?? 'middlegame';
    final tactic = spot?['tactic'] as String? ?? 'hanging piece';
    return Scaffold(
      appBar: AppBar(title: const Text('Weak spots')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_spots.length} weak positions queued',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Spaced-repetition progress',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: (_correct / 3).clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 8),
                  Text('$_correct of 3 correct answers'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weak-area summary',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  ...['Opening', 'Middlegame', 'Endgame'].map((phase) {
                    final count = _spots
                        .where(
                          (spot) =>
                              (spot['phase'] as String? ?? '').toLowerCase() ==
                              phase.toLowerCase(),
                        )
                        .length;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$phase · $count'),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: _spots.isEmpty
                                ? 0
                                : (count / _spots.length).clamp(0.0, 1.0),
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Next position',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Find the best move',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text('Position phase: $phase · Tactic: $tactic'),
                  const SizedBox(height: 16),
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => _choose(i),
                          child: Text([playedMove, 'Nf3', bestMove][i]),
                        ),
                      ),
                    ),
                  if (_selected >= 0)
                    Text(
                      _selected == 1
                          ? 'Correct. Nxe5 wins the hanging piece.'
                          : 'Not quite. Review the knight and king safety.',
                      style: TextStyle(
                        color: _selected == 1 ? Colors.green : Colors.orange,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
