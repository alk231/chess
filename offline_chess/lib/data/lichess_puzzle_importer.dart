import 'dart:convert';
import 'dart:io';

class LichessPuzzleImporter {
  const LichessPuzzleImporter();

  Future<int> convert({
    required File input,
    required File output,
    int? limit,
  }) async {
    if (!await input.exists()) {
      throw FileSystemException('Input CSV does not exist', input.path);
    }

    await output.parent.create(recursive: true);
    final temporaryJson = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'lichess-puzzles-${DateTime.now().microsecondsSinceEpoch}.json',
    );
    var count = 0;
    try {
      final sink = temporaryJson.openWrite();
      var first = true;
      List<String>? header;
      sink.write('[');

      await for (final row in parseCsv(
        input.openRead().transform(utf8.decoder),
      )) {
        if (row.isEmpty) continue;
        if (header == null) {
          header = row
              .map((field) => field.replaceFirst('\uFEFF', '').trim())
              .toList();
          _validateHeader(header);
          continue;
        }
        if (limit != null && count >= limit) break;
        final puzzle = _puzzleFromRow(header, row);
        if (puzzle == null) continue;
        if (!first) sink.write(',');
        sink.write(jsonEncode(puzzle));
        first = false;
        count++;
      }

      if (header == null) {
        await sink.close();
        throw const FormatException('CSV file is empty.');
      }
      sink.write(']');
      await sink.close();
      if (count == 0) {
        throw const FormatException('CSV contains no valid puzzle rows.');
      }
      await temporaryJson
          .openRead()
          .transform(gzip.encoder)
          .pipe(output.openWrite());
      return count;
    } finally {
      if (await temporaryJson.exists()) {
        await temporaryJson.delete();
      }
    }
  }

  void _validateHeader(List<String> header) {
    const required = ['PuzzleId', 'FEN', 'Moves', 'Rating', 'Themes'];
    final missing = required.where((name) => !header.contains(name));
    if (missing.isNotEmpty) {
      throw FormatException(
        'CSV is missing required columns: ${missing.join(', ')}',
      );
    }
  }

  Map<String, Object?>? _puzzleFromRow(List<String> header, List<String> row) {
    final values = <String, String>{};
    for (var index = 0; index < header.length; index++) {
      values[header[index]] = index < row.length ? row[index] : '';
    }
    final id = values['PuzzleId']!.trim();
    final fen = values['FEN']!.trim();
    final moves = values['Moves']!
        .trim()
        .split(RegExp(r'\s+'))
        .where((move) => move.isNotEmpty)
        .toList();
    final rating = int.tryParse(values['Rating']!.trim());
    if (id.isEmpty ||
        fen.isEmpty ||
        moves.length < 2 ||
        rating == null ||
        moves.any(
          (move) => !RegExp(r'^[a-h][1-8][a-h][1-8][qrbn]?$').hasMatch(move),
        )) {
      return null;
    }

    return {
      'id': id,
      'fen': fen,
      'setupMove': moves.first,
      'moves': moves.skip(1).toList(),
      'rating': rating,
      'themes': values['Themes']!
          .trim()
          .split(RegExp(r'\s+'))
          .where((theme) => theme.isNotEmpty)
          .toList(),
    };
  }
}

Stream<List<String>> parseCsv(Stream<String> chunks) async* {
  final row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var pendingQuote = false;
  var rowStarted = false;

  await for (final chunk in chunks) {
    for (final rune in chunk.runes) {
      final character = String.fromCharCode(rune);
      if (pendingQuote) {
        if (character == '"') {
          field.write('"');
          pendingQuote = false;
          rowStarted = true;
          continue;
        }
        inQuotes = false;
        pendingQuote = false;
      }

      if (inQuotes) {
        if (character == '"') {
          pendingQuote = true;
        } else {
          field.write(character);
        }
        rowStarted = true;
        continue;
      }

      if (character == '"' && field.isEmpty) {
        inQuotes = true;
        rowStarted = true;
      } else if (character == ',') {
        row.add(field.toString());
        field.clear();
        rowStarted = true;
      } else if (character == '\n') {
        row.add(field.toString().replaceFirst(RegExp(r'\r$'), ''));
        field.clear();
        yield List<String>.from(row);
        row.clear();
        rowStarted = false;
      } else if (character != '\r') {
        field.write(character);
        rowStarted = true;
      }
    }
  }

  if (pendingQuote) {
    inQuotes = false;
  }
  if (inQuotes) {
    throw const FormatException('CSV has an unclosed quoted field.');
  }
  if (rowStarted || row.isNotEmpty || field.isNotEmpty) {
    row.add(field.toString());
    yield row;
  }
}
