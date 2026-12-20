import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:offline_chess/features/puzzles/puzzle_screen.dart';
import 'package:offline_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home screen loads with offline play controls', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: OfflineChessApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Good move, Player'), findsOneWidget);
    expect(find.text('Play vs Computer'), findsOneWidget);
    expect(find.text('Puzzles'), findsWidgets);

    await tester.ensureVisible(find.text('Study a position'));
    await tester.tap(find.text('Study a position'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Paste PGN or FEN'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Tactical training'));
    await tester.tap(find.text('Tactical training'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(PuzzleScreen), findsOneWidget);
  });
}
