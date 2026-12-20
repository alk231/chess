import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:offline_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home screen fits the 360px reference layout', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: OfflineChessApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Buy'), findsOneWidget);
    expect(find.text('AI analyses used up'), findsOneWidget);
    expect(find.text('TIP OF THE DAY'), findsOneWidget);
    expect(find.text('Weak spots'), findsOneWidget);
    expect(find.text('Play vs Computer'), findsOneWidget);
    expect(find.text('Puzzles'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(find.text('Study a position'), findsOneWidget);
    expect(find.text('Tactical training'), findsOneWidget);
    await tester.tap(find.text('Study a position'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Paste PGN or FEN'), findsOneWidget);
  });
}
