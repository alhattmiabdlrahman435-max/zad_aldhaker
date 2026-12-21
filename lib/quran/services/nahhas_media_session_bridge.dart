import 'dart:async';

import 'package:flutter/services.dart';

import '../models/quran_surah_metadata.dart';

/// Platform bridge to Android `NahhasMediaService` (MediaSession + Foreground
/// playback notification + Bluetooth/lock-screen controls) for Section 3 ONLY.
class NahhasMediaSessionBridge {
  NahhasMediaSessionBridge._();
  static final NahhasMediaSessionBridge instance = NahhasMediaSessionBridge._();

  static const MethodChannel _channel = MethodChannel(
    'com.zadaldhaker.app/nahhas_media',
  );

  bool _initialized = false;
  VoidCallback? onPlay;
  VoidCallback? onPause;
  VoidCallback? onNext;
  VoidCallback? onPrevious;
  VoidCallback? onStop;

  void attach({
    required VoidCallback onPlay,
    required VoidCallback onPause,
    required VoidCallback onNext,
    required VoidCallback onPrevious,
    required VoidCallback onStop,
  }) {
    this.onPlay = onPlay;
    this.onPause = onPause;
    this.onNext = onNext;
    this.onPrevious = onPrevious;
    this.onStop = onStop;
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onMediaCommand') return;
      final args = call.arguments;
      final cmd = args is Map ? args['command']?.toString() : null;
      switch (cmd) {
        case 'play':
          this.onPlay?.call();
          break;
        case 'pause':
          this.onPause?.call();
          break;
        case 'next':
          this.onNext?.call();
          break;
        case 'previous':
          this.onPrevious?.call();
          break;
        case 'stop':
          this.onStop?.call();
          break;
      }
    });
  }

  Future<void> update({
    required int? surah,
    required int? ayah,
    required String reciterName,
    required bool playing,
    required bool canSkip,
    String? extraBadge,
  }) async {
    final surahTitle = surah != null
        ? 'سورة ${QuranSurahMetadata.nameAr(surah)}'
        : 'مصاحف الشيخ علي النحاس';
    final ayahPart = ayah != null ? ' — آية $ayah' : '';
    final badgePart = (extraBadge != null && extraBadge.isNotEmpty)
        ? ' ($extraBadge)'
        : '';
    try {
      await _channel.invokeMethod<bool>('updateSession', {
        'title': '$surahTitle$ayahPart$badgePart',
        'subtitle': reciterName,
        'playing': playing,
        'canSkip': canSkip,
      });
    } on MissingPluginException {
      // Safe no-op in unit tests / non-Android platforms.
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _channel.invokeMethod<bool>('stopSession');
    } on MissingPluginException {
      // Safe no-op in unit tests / non-Android platforms.
    } catch (_) {}
  }
}
