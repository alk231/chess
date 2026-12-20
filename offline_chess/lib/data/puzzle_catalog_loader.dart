import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'puzzle_catalog.dart';

Future<List<PuzzleData>> loadBundledPuzzleCatalog() async {
  final bytes = await rootBundle.load('assets/data/puzzles.json.gz');
  final data = await compute(
    _decodePuzzleAsset,
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  return data
      .map((record) {
        final themes = (record['themes'] as List<Object?>? ?? const [])
            .whereType<String>()
            .toList();
        final moves = (record['moves'] as List<Object?>? ?? const [])
            .whereType<String>()
            .toList();
        return PuzzleData(
          id: record['id'] as String,
          fen: record['fen'] as String,
          setupMove: record['setupMove'] as String?,
          solution: moves,
          rating: (record['rating'] as num).toInt(),
          title: themes.isEmpty ? 'Puzzle ${record['id']}' : themes.join(' · '),
          theme: themes.isEmpty ? 'mixed' : themes.first,
        );
      })
      .toList(growable: false);
}

List<Map<String, Object?>> _decodePuzzleAsset(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(gzip.decode(bytes)));
  if (decoded is! List) {
    throw const FormatException('Puzzle asset must contain a JSON list.');
  }
  return decoded
      .map((row) {
        if (row is! Map) {
          throw const FormatException(
            'Puzzle asset contains a malformed record.',
          );
        }
        return row.map(
          (key, value) => MapEntry(key.toString(), value as Object?),
        );
      })
      .toList(growable: false);
}
