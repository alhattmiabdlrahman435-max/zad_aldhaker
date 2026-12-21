import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import '../services/nahhas_reader_prefs.dart';
import 'mushaf_reader_controller.dart';

/// Manages the periodic Auto-Scroll / Auto-Page-Turn timer for [MushafReaderScreen]
/// with a 1-second live countdown and instant speed switching.
class MushafAutoScrollController {
  final MushafReaderController controller;
  final bool Function() isMounted;
  final VoidCallback onHapticLight;
  final VoidCallback onStateChanged;

  Timer? _timer;
  bool isActive = false;
  final ValueNotifier<int> remainingSeconds = ValueNotifier<int>(0);

  MushafAutoScrollController({
    required this.controller,
    required this.isMounted,
    required this.onHapticLight,
    required this.onStateChanged,
  });

  static int intervalSeconds({
    required QuranReadingMode mode,
    required int speedLevel,
  }) {
    if (mode == QuranReadingMode.mushafPage) {
      return switch (speedLevel) {
        1 => 45,
        3 => 12,
        _ => 25,
      };
    }
    return switch (speedLevel) {
      1 => 7,
      3 => 2,
      _ => 4,
    };
  }

  void toggle() {
    onHapticLight();
    if (isActive) {
      _timer?.cancel();
      isActive = false;
      remainingSeconds.value = 0;
      unawaited(NahhasReaderPrefs.instance.applyWakeLock(false));
      onStateChanged();
      return;
    }
    isActive = true;
    unawaited(NahhasReaderPrefs.instance.applyWakeLock(true));
    onStateChanged();
    restartTimer();
  }

  void restartTimer({int? speedOverride}) {
    _timer?.cancel();
    if (!isActive) return;
    final spd = speedOverride ?? controller.settings.autoScrollSpeed;
    final totalSec = intervalSeconds(
      mode: controller.settings.readingMode,
      speedLevel: spd,
    );
    remainingSeconds.value = totalSec;

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isMounted() || !isActive) {
        _timer?.cancel();
        return;
      }
      final nextRem = remainingSeconds.value - 1;
      if (nextRem > 0) {
        remainingSeconds.value = nextRem;
        return;
      }
      _performStep();
      if (isActive) {
        remainingSeconds.value = intervalSeconds(
          mode: controller.settings.readingMode,
          speedLevel: speedOverride ?? controller.settings.autoScrollSpeed,
        );
      }
    });
  }

  void _performStep() {
    final currentPage = controller.currentPage;
    if (controller.settings.readingMode == QuranReadingMode.mushafPage) {
      if (currentPage < totalPagesCount) {
        controller.jumpToLocation(page: currentPage + 1);
      } else {
        toggle();
      }
      return;
    }
    if (controller.surahScrollController.isAttached) {
      final positions = controller.surahPositionsListener.itemPositions.value;
      final currentIdx = positions.isEmpty ? 0 : positions.first.index;
      final maxA = getVerseCount(controller.currentSurah);
      if (currentIdx < maxA) {
        controller.surahScrollController.scrollTo(
          index: (currentIdx + 1).clamp(0, maxA),
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeOut,
        );
      } else if (controller.currentSurah < totalSurahCount) {
        controller.jumpToLocation(
          surah: controller.currentSurah + 1,
          ayah: 1,
        );
      } else {
        toggle();
      }
    }
  }

  void cycleSpeed(Future<void> Function(QuranReaderSettings) onUpdateSettings) {
    onHapticLight();
    final next = (controller.settings.autoScrollSpeed % 3) + 1;
    unawaited(onUpdateSettings(controller.settings.copyWith(autoScrollSpeed: next)));
    restartTimer(speedOverride: next);
  }

  void dispose() {
    _timer?.cancel();
    if (isActive) unawaited(NahhasReaderPrefs.instance.applyWakeLock(false));
    remainingSeconds.dispose();
  }
}
