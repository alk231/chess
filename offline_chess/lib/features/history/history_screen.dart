import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:offline_chess/features/analyze/analyze_screen.dart';

import '../../data/local_database.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  List<Map<String, Object?>> _games = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final games = await LocalDatabase.instance.gameHistory();
    if (!mounted) return;
    setState(() {
      _games = games;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Game history')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _games.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.history, size: 64),
                    SizedBox(height: 12),
                    Text('No saved games yet'),
                    SizedBox(height: 6),
                    Text(
                      'Finished games will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _games.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final game = _games[index];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(game['result'] as String? ?? 'Game'),
                    subtitle: Text(
                      '${game['difficulty']} · ${(game['san_moves'] as String? ?? '').split(' ').length} moves',
                    ),
                    trailing: const Icon(Icons.analytics_outlined),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AnalyzeScreen(),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
