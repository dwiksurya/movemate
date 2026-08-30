import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Short sounds played at PRD §26 feedback points.
enum PlayerSound { tick, start, beep, restEnd, complete }

enum VibrationStrength { tick, medium, heavy }

/// Audio + haptic feedback for the workout player (PRD §26), gated by the
/// sound/vibration user settings. Feedback failures are swallowed — a missing
/// sound must never break a running workout.
class PlayerFeedback {
  final AudioPlayer _audio = AudioPlayer();
  bool soundEnabled;
  bool vibrationEnabled;

  PlayerFeedback({required this.soundEnabled, required this.vibrationEnabled}) {
    // Low-latency pool for sub-second sounds (beep 3-2-1 etc.).
    _audio.setPlayerMode(PlayerMode.lowLatency);
  }

  Future<void> play(PlayerSound sound) async {
    if (!soundEnabled) return;
    try {
      await _audio.stop();
      await _audio.play(AssetSource(_file(sound)));
    } catch (_) {
      // Local asset playback should not fail, but stay safe.
    }
  }

  void vibrate(VibrationStrength strength) {
    if (!vibrationEnabled) return;
    switch (strength) {
      case VibrationStrength.tick:
        HapticFeedback.selectionClick();
      case VibrationStrength.medium:
        HapticFeedback.mediumImpact();
      case VibrationStrength.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  void dispose() {
    _audio.dispose();
  }

  String _file(PlayerSound sound) => switch (sound) {
        PlayerSound.tick => 'sounds/tick.wav',
        PlayerSound.start => 'sounds/start.wav',
        PlayerSound.beep => 'sounds/beep.wav',
        PlayerSound.restEnd => 'sounds/rest_end.wav',
        PlayerSound.complete => 'sounds/complete.wav',
      };
}
