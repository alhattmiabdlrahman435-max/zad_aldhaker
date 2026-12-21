import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent visual & reading preferences strictly for Section 3:
/// - `[3.1]` Page Clarity Boost (contrast + color vibrancy matrix)
/// - `[3.2]` Landscape Two-Pages mode
/// - `[3.3]` Keep Screen On (native Android `FLAG_KEEP_SCREEN_ON`)
class NahhasReaderPrefs extends ChangeNotifier {
  NahhasReaderPrefs._();
  static final NahhasReaderPrefs instance = NahhasReaderPrefs._();

  static const _systemChannel = MethodChannel('com.zadaldhaker.app/system');
  static const _kClarityKey = 'nahhas_pref_clarity_boost_v1';
  static const _kTwoPagesKey = 'nahhas_pref_landscape_two_pages_v1';
  static const _kKeepScreenKey = 'nahhas_pref_keep_screen_on_v1';

  bool _loaded = false;
  bool _clarityBoost = false;
  bool _landscapeTwoPages = true;
  bool _keepScreenOn = true;

  bool get clarityBoost => _clarityBoost;
  bool get landscapeTwoPages => _landscapeTwoPages;
  bool get keepScreenOn => _keepScreenOn;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      _clarityBoost = p.getBool(_kClarityKey) ?? false;
      _landscapeTwoPages = p.getBool(_kTwoPagesKey) ?? true;
      _keepScreenOn = p.getBool(_kKeepScreenKey) ?? true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setClarityBoost(bool v) async {
    if (_clarityBoost == v) return;
    _clarityBoost = v;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_kClarityKey, v);
    } catch (_) {}
  }

  Future<void> setLandscapeTwoPages(bool v) async {
    if (_landscapeTwoPages == v) return;
    _landscapeTwoPages = v;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_kTwoPagesKey, v);
    } catch (_) {}
  }

  Future<void> setKeepScreenOn(bool v) async {
    if (_keepScreenOn == v) return;
    _keepScreenOn = v;
    notifyListeners();
    unawaited(applyWakeLock(v));
    try {
      await (await SharedPreferences.getInstance()).setBool(_kKeepScreenKey, v);
    } catch (_) {}
  }

  Future<void> applyWakeLock(bool enable) async {
    try {
      await _systemChannel.invokeMethod<bool>('setKeepScreenOn', {
        'enable': enable,
      });
    } on MissingPluginException {
      // Safe no-op in unit tests.
    } catch (_) {}
  }

  /// Crisp contrast + saturation boost matrix for Qira'at color clarity (`[3.1]`).
  static ColorFilter clarityBoostFilter({required bool isDark}) {
    if (isDark) {
      return const ColorFilter.matrix(<double>[
        -1.08,
        0,
        0,
        0,
        260,
        0,
        -1.08,
        0,
        0,
        260,
        0,
        0,
        -1.08,
        0,
        260,
        0,
        0,
        0,
        1,
        0,
      ]);
    }
    // Subtle contrast (1.14) + saturation boost so red/green/blue rules pop crisply.
    return const ColorFilter.matrix(<double>[
      1.20,
      -0.04,
      -0.04,
      0,
      -16,
      -0.04,
      1.20,
      -0.04,
      0,
      -16,
      -0.04,
      -0.04,
      1.20,
      0,
      -16,
      0,
      0,
      0,
      1,
      0,
    ]);
  }
}
