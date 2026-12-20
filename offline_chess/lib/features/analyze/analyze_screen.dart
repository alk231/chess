import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:file_picker/file_picker.dart';

import 'dart:io';

import 'package:chess/chess.dart' as chess;

import '../../core/pgn_positions.dart';
import '../../providers/game_state_provider.dart';

class AnalyzeScreen extends ConsumerStatefulWidget {
  const AnalyzeScreen({super.key});

  @override
  ConsumerState<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends ConsumerState<AnalyzeScreen> {
  final _text = TextEditingController();
  int _depth = 14;
  bool _running = false;
  String _summary = '';
  String _topLines = '';
  final List<FlSpot> _evaluationPoints = [];

  Future<void> _analyze() async {
    final input = _text.text.trim();
    if (input.isEmpty) {
      setState(() => _summary = 'Enter a PGN or FEN before analyzing.');
      return;
    }
    setState(() => _running = true);
    try {
      late final String fen;
      var positions = <String>[];
      if (input.contains('[') || RegExp(r'\b\d+\.(?:\.\.)?').hasMatch(input)) {
        final game = chess.Chess();
        if (!game.load_pgn(input)) {
          throw const FormatException('Invalid PGN.');
        }
        fen = game.fen;
        positions = pgnPositionFens(input);
      } else {
        final game = chess.Chess();
        if (!game.load(input)) {
          throw const FormatException('Input must be a valid PGN or FEN.');
        }
        fen = game.fen;
      }
      final gameState = ref.read(gameProvider);
      final result = await gameState.analyzeFen(fen, depth: _depth);
      final chartDepth = _depth.clamp(8, 10);
      final points = <FlSpot>[];
      if (positions.length > 1) {
        for (var index = 0; index < positions.length; index++) {
          final evaluation = await gameState.analyzeFen(
            positions[index],
            depth: chartDepth,
          );
          final score = evaluation.scoreWhiteCentipawns;
          if (score != null) {
            points.add(FlSpot(index.toDouble(), score / 100));
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _running = false;
        _summary =
            'Best move: ${result.bestMove ?? 'none'} · ${result.scoreWhiteCentipawns == null ? 'Evaluation unavailable' : '${result.scoreWhiteCentipawns!} cp from White'}';
        _topLines = result.lines
            .take(3)
            .toList()
            .asMap()
            .entries
            .map(
              (entry) =>
                  '${entry.key + 1}. ${entry.value.move}  ${entry.value.scoreWhiteCentipawns} cp',
            )
            .join('\n');
        _evaluationPoints
          ..clear()
          ..addAll(points);
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _summary = error.message;
      });
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _summary = 'Analysis failed: $error';
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _summary = 'Analysis failed: $error';
      });
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pgn', 'txt'],
    );
    final path = result?.files.single.path;
    if (path == null) return;
    final text = await File(path).readAsString();
    setState(() => _text.text = text);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analyze')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _text,
            maxLines: 5,
            onChanged: (_) => setState(() {
              _summary = '';
              _topLines = '';
              _evaluationPoints.clear();
            }),
            decoration: const InputDecoration(
              labelText: 'Paste PGN or FEN',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'PGNs are sampled across the game; a FEN analyzes one position.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickFile,
            icon: const Icon(Icons.upload_file),
            label: const Text('Pick PGN file'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Depth'),
              Expanded(
                child: Slider(
                  value: _depth.toDouble(),
                  min: 8,
                  max: 20,
                  divisions: 12,
                  label: '$_depth',
                  onChanged: (value) => setState(() => _depth = value.round()),
                ),
              ),
            ],
          ),
          FilledButton.icon(
            onPressed: _running ? null : _analyze,
            icon: _running
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: Text(_running ? 'Analyzing...' : 'Analyze'),
          ),
          const SizedBox(height: 16),
          if (!_running && _summary.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Position summary',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _summary.isEmpty
                          ? 'Stockfish analysis is ready.'
                          : _summary,
                    ),
                    if (_topLines.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Engine top 3',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(_topLines),
                    ],
                  ],
                ),
              ),
            ),
          if (_evaluationPoints.length > 1) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Evaluation across sampled PGN positions',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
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
                              spots: _evaluationPoints,
                              isCurved: true,
                              barWidth: 3,
                              color: Theme.of(context).colorScheme.primary,
                              dotData: const FlDotData(show: true),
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
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
