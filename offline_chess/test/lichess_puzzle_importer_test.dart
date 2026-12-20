import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/data/lichess_puzzle_importer.dart';

void main() {
  test('CSV parser supports quoted delimiters and embedded newlines', () async {
    final rows = await parseCsv(
      Stream<String>.value('id,text\r\n1,"one, two\nthree"\r\n'),
    ).toList();

    expect(rows, [
      ['id', 'text'],
      ['1', 'one, two\nthree'],
    ]);
  });

  test(
    'imports Lichess rows as setup move and solution in compressed JSON',
    () async {
      final directory = await Directory.systemTemp.createTemp('puzzle-import-');
      addTearDown(() => directory.delete(recursive: true));
      final input = File('${directory.path}\\puzzles.csv');
      final output = File('${directory.path}\\puzzles.json.gz');
      await input.writeAsString(
        'PuzzleId,FEN,Moves,Rating,RatingDeviation,Popularity,NbPlays,Themes,GameUrl\n'
        'abc,"8/8/8/8/8/8/8/K6k w - - 0 1","h1h2 a1a2",1500,70,90,100,"mateIn1 checkingMove","https://example/a,b"\n'
        'bad,"fen","invalid",x,70,90,100,theme,url\n',
      );

      final count = await const LichessPuzzleImporter().convert(
        input: input,
        output: output,
      );
      final decoded = jsonDecode(
        utf8.decode(gzip.decode(await output.readAsBytes())),
      ) as List;

      expect(count, 1);
      expect(decoded.single['id'], 'abc');
      expect(decoded.single['setupMove'], 'h1h2');
      expect(decoded.single['moves'], ['a1a2']);
      expect(decoded.single['themes'], ['mateIn1', 'checkingMove']);
    },
  );
}
