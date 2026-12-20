import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/data/opening_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses Lichess TSV entries', () {
    final openings = parseOpeningCatalogTsv(
      'eco\tname\tpgn\r\n'
      'B20\tSicilian Defense\t1. e4 c5\r\n'
      'C60\tRuy Lopez\t1. e4 e5 2. Nf3 Nc6 3. Bb5\r\n',
    );

    expect(openings, hasLength(2));
    expect(openings.first.eco, 'B20');
    expect(openings.first.name, 'Sicilian Defense');
    expect(openings.first.moves, '1. e4 c5');
  });

  test('rejects invalid TSV headers and rows', () {
    expect(
      () => parseOpeningCatalogTsv('code\tname\tmoves\n'),
      throwsFormatException,
    );
    expect(
      () => parseOpeningCatalogTsv('eco\tname\tpgn\nA00\tMissing moves\n'),
      throwsFormatException,
    );
  });

  test('loads the complete bundled ECO catalog', () async {
    final openings = await loadOpeningCatalog();

    expect(openings, hasLength(greaterThan(3500)));
    expect(openings.any((opening) => opening.eco == 'E97'), isTrue);
  });
}
