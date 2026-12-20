import 'package:chess/chess.dart' as chess;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_chess/providers/game_state_provider.dart';
import 'package:offline_chess/screens/game_screen.dart';

void main() {
  testWidgets(
    'phone layout shows the correct clocks when the player is black',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = GameStateProvider()
        ..playerColor = chess.Color.BLACK
        ..whiteTime = const Duration(minutes: 4)
        ..blackTime = const Duration(minutes: 2);
      state.clockState.value = const ClockState(
        white: Duration(minutes: 4),
        black: Duration(minutes: 2),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [gameProvider.overrideWith((ref) => state)],
          child: const MaterialApp(home: GameScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('04:00'), findsOneWidget);
      expect(find.text('02:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
