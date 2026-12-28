import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Short kalimba sounds and haptics for taps, tabs, coins, success and errors.
///
/// Played by the platform's UI-sound API (see AppDelegate / MainActivity), not by the story player: they obey the
/// silent switch and never pause a story or another app's music.
class AppFx {
  AppFx._();

  static const _key = 'szs_ui_sounds';
  static const _channel = MethodChannel('szs/sfx');

  static final ValueNotifier<bool> soundsOn = ValueNotifier(true);

  /// Set by main(): true while a story is playing, when only haptics are used.
  static bool Function() isListening = () => false;

  static Future<void> init() async {
    try {
      soundsOn.value = (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    } catch (_) {}
  }

  static Future<void> setSounds(bool on) async {
    soundsOn.value = on;
    if (on) select();
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, on);
    } catch (_) {}
  }

  static void tap() => _fire('tap', HapticFeedback.lightImpact);
  static void select() => _fire('select', HapticFeedback.selectionClick);
  static void success() => _fire('success', HapticFeedback.mediumImpact);
  static void coin() => _fire('coin', HapticFeedback.mediumImpact);
  static void error() => _fire('error', HapticFeedback.heavyImpact);
  static void welcome() => _fire('welcome', null);

  static void _fire(String name, Future<void> Function()? haptic) {
    if (haptic != null) unawaited(haptic());
    if (kIsWeb || !soundsOn.value || isListening()) return;
    unawaited(_channel
        .invokeMethod<void>('play', 'assets/audios/$name.wav')
        .catchError((Object _) {}));
  }
}
