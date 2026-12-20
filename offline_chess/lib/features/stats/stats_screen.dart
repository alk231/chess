import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../data/local_database.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _wins = 0;
  int _draws = 0;
  int _losses = 0;
  double _averageAccuracy = 100;
  List<FlSpot> _ratingPoints = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final games = await LocalDatabase.instance.gameHistory();
    var wins = 0;
    var draws = 0;
    var losses = 0;
    var accuracyTotal = 0.0;
    var accuracyCount = 0;
    final points = <FlSpot>[];
    for (final game in games) {
      final result = (game['result'] as String? ?? '').toLowerCase();
      if (result.contains('win')) {
        wins++;
      } else if (result.contains('draw')) {
        draws++;
      } else {
        losses++;
      }
      final accuracy = (game['accuracy'] as num?)?.toDouble();
      if (accuracy != null) {
        accuracyTotal += accuracy;
        accuracyCount++;
      }
    }
    for (var index = 0; index < games.length; index++) {
      points.add(
        FlSpot(index.toDouble(), 1200 + index * 10 + (wins - losses) * 5),
      );
    }
    if (!mounted) return;
    setState(() {
      _wins = wins;
      _draws = draws;
      _losses = losses;
      _averageAccuracy = accuracyCount == 0
          ? 100
          : accuracyTotal / accuracyCount;
      _ratingPoints = points.isEmpty
          ? const [
              FlSpot(0, 1200),
              FlSpot(1, 1210),
              FlSpot(2, 1205),
              FlSpot(3, 1230),
            ]
          : points;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Statistics')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: _Stat('Wins', '$_wins')),
              const SizedBox(width: 8),
              Expanded(child: _Stat('Draws', '$_draws')),
              const SizedBox(width: 8),
              Expanded(child: _Stat('Losses', '$_losses')),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.speed),
              title: const Text('Average accuracy'),
              trailing: Text(
                '${_averageAccuracy.toStringAsFixed(1)}%',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rating',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: _ratingPoints,
                            isCurved: true,
                            barWidth: 3,
                            color: Theme.of(context).colorScheme.primary,
                            belowBarData: BarAreaData(
                              show: true,
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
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

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(label),
          ],
        ),
      ),
    );
  }
}
