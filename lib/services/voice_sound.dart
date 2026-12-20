// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for voice sound.

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

class VoiceSound {
  const VoiceSound._();

  static const _channel = MethodChannel('infinity/voice_sound');
  static const _start = 'assets/sounds/voice_start.wav';
  static const _done = 'assets/sounds/voice_done.wav';

  static const _chimeLength = Duration(milliseconds: 420);

  static const _stopBeepLength = Duration(milliseconds: 600);

  static bool _active = false;
  static bool _muted = false;

  static Future<void> begin() async {
    if (_active) return;
    _active = true;
    await _call('play', {'asset': _start});
    await Future<void>.delayed(_chimeLength);
    if (!_active) return;
    _muted = true;
    await _call('muteBeep');
  }

  static Future<void> end({bool success = false}) async {
    if (!_active) return;
    _active = false;
    if (_muted) {
      _muted = false;
      await Future<void>.delayed(_stopBeepLength);
      await _call('unmuteBeep');
    }
    if (success) await _call('play', {'asset': _done});
  }

  static Future<void> _call(String method, [Map<String, Object?>? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on PlatformException catch (error) {
      debugPrint('Voice sound $method failed: ${error.message}');
    } on MissingPluginException catch (error) {
      debugPrint('Voice sound $method is unavailable: $error');
    }
  }
}
