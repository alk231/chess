import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FeedbackService {
  FeedbackService._();

  static final instance = FeedbackService._();
  final Map<String, Future<AudioPool>> _pools = {};

  Future<void> move({
    bool capture = false,
    bool check = false,
    bool castling = false,
    bool promotion = false,
    bool haptics = true,
    bool sound = true,
  }) async {
    if (sound) {
      final soundName = castling
          ? 'castle'
          : promotion
          ? 'promote'
          : check
          ? 'check'
          : capture
          ? 'capture'
          : 'move';
      unawaited(_play(soundName));
    }
    if (haptics) {
      unawaited(
        _haptic(capture: capture, check: check).catchError(
          (Object error, StackTrace stack) => _reportError(error, stack),
        ),
      );
    }
  }

  Future<void> gameStart({bool sound = true}) async {
    if (sound) unawaited(_play('game-start'));
  }

  Future<void> initialize() async {
    try {
      await Future.wait(
        [
          'move',
          'capture',
          'check',
          'castle',
          'promote',
          'game-start',
          'game-end',
        ].map(_pool),
      );
    } catch (error, stack) {
      _reportError(error, stack);
    }
  }

  Future<void> gameEnd({bool sound = true, bool haptics = true}) async {
    if (sound) unawaited(_play('game-end'));
    if (haptics) {
      unawaited(
        HapticFeedback.heavyImpact().catchError(
          (Object error, StackTrace stack) => _reportError(error, stack),
        ),
      );
    }
  }

  Future<AudioPool> _pool(String soundName) => _pools.putIfAbsent(
    soundName,
    () => AudioPool.create(
      source: AssetSource('sounds/$soundName.wav'),
      minPlayers: 1,
      maxPlayers: 3,
      playerMode: PlayerMode.lowLatency,
    ),
  );

  Future<void> _play(String soundName) async {
    try {
      await (await _pool(soundName)).start();
    } catch (error, stack) {
      _reportError(error, stack, soundName);
    }
  }

  Future<void> _haptic({required bool capture, required bool check}) async {
    await HapticFeedback.selectionClick();
    if (capture) await HapticFeedback.mediumImpact();
    if (check) await HapticFeedback.heavyImpact();
  }

  void _reportError(Object error, [StackTrace? stack, String? soundName]) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack ?? StackTrace.current,
        library: 'feedback service',
        context: soundName == null
            ? ErrorDescription('while initializing move feedback')
            : ErrorDescription('while playing $soundName audio'),
      ),
    );
  }

  Future<void> dispose() async {
    final pools = await Future.wait(_pools.values);
    await Future.wait(pools.map((pool) => pool.dispose()));
    _pools.clear();
  }
}
