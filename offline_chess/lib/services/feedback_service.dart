import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

class FeedbackService {
  FeedbackService._();

  static final instance = FeedbackService._();
  final AudioPlayer _player = AudioPlayer();

  Future<void> move({
    bool capture = false,
    bool check = false,
    bool haptics = true,
    bool sound = true,
  }) async {
    if (sound) {
      await _player.play(
        AssetSource(
          'sounds/${check
              ? 'check'
              : capture
              ? 'capture'
              : 'move'}.wav',
        ),
      );
    }
    if (!haptics) return;
    await HapticFeedback.selectionClick();
    if (capture) await HapticFeedback.mediumImpact();
    if (check) await HapticFeedback.heavyImpact();
  }

  Future<void> gameEnd() => HapticFeedback.heavyImpact();
}
