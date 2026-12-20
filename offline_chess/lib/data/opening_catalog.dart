import 'dart:convert';

import 'package:flutter/services.dart';

class OpeningData {
  const OpeningData({
    required this.eco,
    required this.name,
    required this.moves,
  });

  final String eco;
  final String name;
  final String moves;
}

List<OpeningData> parseOpeningCatalogTsv(String contents) {
  final lines = const LineSplitter().convert(contents);
  if (lines.isEmpty || lines.first != 'eco\tname\tpgn') {
    throw const FormatException('Invalid Lichess openings TSV header.');
  }

  return lines
      .skip(1)
      .where((line) => line.isNotEmpty)
      .map((line) {
        final columns = line.split('\t');
        if (columns.length != 3 ||
            columns.any((column) => column.trim().isEmpty)) {
          throw FormatException('Invalid Lichess openings TSV row: $line');
        }
        return OpeningData(
          eco: columns[0],
          name: columns[1],
          moves: columns[2],
        );
      })
      .toList(growable: false);
}

Future<List<OpeningData>> loadOpeningCatalog() async {
  const files = ['a.tsv', 'b.tsv', 'c.tsv', 'd.tsv', 'e.tsv'];
  final catalogs = await Future.wait(
    files.map((file) => rootBundle.loadString('assets/openings/$file')),
  );
  return catalogs.expand(parseOpeningCatalogTsv).toList(growable: false);
}

const openingCatalog = <OpeningData>[
  OpeningData(eco: 'A04', name: 'Réti Opening', moves: '1. Nf3 d5'),
  OpeningData(eco: 'A10', name: 'English Opening', moves: '1. c4'),
  OpeningData(eco: 'A40', name: 'Queen\'s Pawn Game', moves: '1. d4'),
  OpeningData(eco: 'A45', name: 'Trompowsky Attack', moves: '1. d4 Nf6 2. Bg5'),
  OpeningData(eco: 'A52', name: 'Budapest Gambit', moves: '1. d4 Nf6 2. c4 e5'),
  OpeningData(eco: 'B06', name: 'Modern Defense', moves: '1. e4 g6'),
  OpeningData(eco: 'B20', name: 'Sicilian Defense', moves: '1. e4 c5'),
  OpeningData(
    eco: 'B21',
    name: 'Smith-Morra Gambit',
    moves: '1. e4 c5 2. d4 cxd4 3. c3',
  ),
  OpeningData(
    eco: 'B30',
    name: 'Sicilian: Rossolimo',
    moves: '1. e4 c5 2. Nf3 Nc6 3. Bb5',
  ),
  OpeningData(
    eco: 'B90',
    name: 'Sicilian Najdorf',
    moves: '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6 5. Nc3 a6',
  ),
  OpeningData(eco: 'C20', name: 'King\'s Pawn Game', moves: '1. e4 e5'),
  OpeningData(eco: 'C23', name: 'Bishop\'s Opening', moves: '1. e4 e5 2. Bc4'),
  OpeningData(
    eco: 'C44',
    name: 'Scotch Game',
    moves: '1. e4 e5 2. Nf3 Nc6 3. d4',
  ),
  OpeningData(
    eco: 'C50',
    name: 'Italian Game: Giuoco Piano',
    moves: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5',
  ),
  OpeningData(
    eco: 'C60',
    name: 'Ruy Lopez',
    moves: '1. e4 e5 2. Nf3 Nc6 3. Bb5',
  ),
  OpeningData(
    eco: 'C65',
    name: 'Ruy Lopez: Berlin',
    moves: '1. e4 e5 2. Nf3 Nc6 3. Bb5 Nf6',
  ),
  OpeningData(eco: 'D06', name: 'Queen\'s Gambit', moves: '1. d4 d5 2. c4'),
  OpeningData(
    eco: 'D20',
    name: 'Queen\'s Gambit Accepted',
    moves: '1. d4 d5 2. c4 dxc4',
  ),
  OpeningData(
    eco: 'D30',
    name: 'Queen\'s Gambit Declined',
    moves: '1. d4 d5 2. c4 e6',
  ),
  OpeningData(
    eco: 'D35',
    name: 'QGD: Exchange',
    moves: '1. d4 d5 2. c4 e6 3. Nc3 Nf6 4. cxd5',
  ),
  OpeningData(
    eco: 'E20',
    name: 'Nimzo-Indian Defense',
    moves: '1. d4 Nf6 2. c4 e6 3. Nc3 Bb4',
  ),
  OpeningData(
    eco: 'E60',
    name: 'King\'s Indian Defense',
    moves: '1. d4 Nf6 2. c4 g6',
  ),
  OpeningData(
    eco: 'E97',
    name: 'King\'s Indian: Classical',
    moves: '1. d4 Nf6 2. c4 g6 3. Nc3 Bg7 4. e4 d6 5. Nf3 O-O',
  ),
  OpeningData(eco: 'A00', name: 'Saragossa Opening', moves: '1. c3'),
  OpeningData(eco: 'A06', name: 'Zukertort Opening', moves: '1. Nf3 d5 2. g3'),
  OpeningData(eco: 'A15', name: 'Anglo-Grünfeld', moves: '1. c4 Nf6'),
  OpeningData(eco: 'A80', name: 'Dutch Defense', moves: '1. d4 f5'),
  OpeningData(eco: 'B12', name: 'Caro-Kann Defense', moves: '1. e4 c6'),
  OpeningData(
    eco: 'B18',
    name: 'Caro-Kann: Classical',
    moves: '1. e4 c6 2. d4 d5 3. Nc3 dxe4 4. Nxe4',
  ),
  OpeningData(
    eco: 'B50',
    name: 'Sicilian Defense',
    moves: '1. e4 c5 2. Nf3 d6',
  ),
  OpeningData(
    eco: 'C11',
    name: 'French Defense',
    moves: '1. e4 e6 2. d4 d5 3. Nc3 Nf6',
  ),
  OpeningData(
    eco: 'C41',
    name: 'Philidor Defense',
    moves: '1. e4 e5 2. Nf3 d6',
  ),
  OpeningData(
    eco: 'C47',
    name: 'Four Knights',
    moves: '1. e4 e5 2. Nf3 Nc6 3. Nc3 Nf6',
  ),
  OpeningData(
    eco: 'C54',
    name: 'Giuoco Piano',
    moves: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3',
  ),
  OpeningData(
    eco: 'C88',
    name: 'Closed Ruy Lopez',
    moves: '1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7',
  ),
  OpeningData(eco: 'D10', name: 'Slav Defense', moves: '1. d4 d5 2. c4 c6'),
  OpeningData(
    eco: 'D43',
    name: 'Semi-Slav',
    moves: '1. d4 d5 2. c4 c6 3. Nf3 Nf6 4. Nc3 e6',
  ),
  OpeningData(
    eco: 'D85',
    name: 'Grünfeld Defense',
    moves: '1. d4 Nf6 2. c4 g6 3. Nc3 d5',
  ),
  OpeningData(
    eco: 'E12',
    name: 'Queen\'s Indian',
    moves: '1. d4 Nf6 2. c4 e6 3. Nf3 b6',
  ),
  OpeningData(
    eco: 'E32',
    name: 'Nimzo-Indian: Classical',
    moves: '1. d4 Nf6 2. c4 e6 3. Nc3 Bb4 4. Qc2',
  ),
];
