// Run: dart run tools/build_puzzles.dart <lichess-puzzle-csv> <output.json.gz> [limit|all]

import 'dart:io';

import 'package:offline_chess/data/lichess_puzzle_importer.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.length < 2 || arguments.length > 3) {
    stderr.writeln(
      'Usage: dart run tools/build_puzzles.dart <input.csv> <output.json.gz> [limit|all]',
    );
    exitCode = 64;
    return;
  }

  final input = File(arguments[0]);
  final output = File(arguments[1]);
  final limit = arguments.length < 3 || arguments[2].toLowerCase() != 'all'
      ? (arguments.length < 3 ? 10000 : int.tryParse(arguments[2]))
      : null;
  if (arguments.length == 3 &&
      arguments[2].toLowerCase() != 'all' &&
      (limit == null || limit <= 0)) {
    stderr.writeln('The optional limit must be a positive integer or "all".');
    exitCode = 64;
    return;
  }

  try {
    final count = await const LichessPuzzleImporter().convert(
      input: input,
      output: output,
      limit: limit,
    );
    stdout.writeln('Imported $count puzzles to ${output.path}');
  } on FileSystemException catch (error) {
    stderr.writeln(error.message);
    exitCode = 66;
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 65;
  }
}
