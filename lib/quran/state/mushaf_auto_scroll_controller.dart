import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import 'mushaf_reader_controller.dart';

/// Manages the periodic Auto-Scroll / Auto-Page-Turn timer for [MushafReaderScreen].
class MushafAutoScrollController {
  final MushafReaderController controller;
  final bool Function() isMounted;
  final VoidCallback onHapticLight;
  final VoidCallback onStateChanged;

  Timer? _timer;
  bool isActive = false;

  MushafAutoScrollController({
    required this.controller,
    required this.isMounted,
    required this.onHapticLight,
    required this.onStateChanged,
  });

  void toggle() {
    onHapticLight();
    if (isActive) {
      _timer?.cancel();
      isActive = false;
      onStateChanged();
      return;
    }
    isActive = true;
    onStateChanged();
    restartTimer();
  }

  void restartTimer() {
    _timer?.cancel();
    if (!isActive) return;
    final settings = controller.settings;
    final spd = settings.autoScrollSpeed;
    final pageSec = switch (spd) {
      1 => 75,
      3 => 35,
      _ => 52,
    };
    final interval = settings.readingMode == QuranReadingMode.mushafPage
        ? Duration(seconds: pageSec)
        : Duration(seconds: spd == 1 ? 8 : (spd == 3 ? 3 : 5));

    _timer = Timer.periodic(interval, (_) {
      if (!isMounted() || !isActive) return;
      final currentPage = controller.currentPage;
      if (controller.settings.readingMode == QuranReadingMode.mushafPage) {
        if (currentPage < totalPagesCount) {
          controller.jumpToLocation(page: currentPage + 1);
        } else {
          toggle();
        }
      } else if (controller.surahScrollController.isAttached) {
        final positions =
            controller.surahPositionsListener.itemPositions.value;
        final currentIdx = positions.isEmpty ? 0 : positions.first.index;
        final maxA = getVerseCount(controller.currentSurah);
        if (currentIdx < maxA) {
          controller.surahScrollController.scrollTo(
            index: (currentIdx + 1).clamp(0, maxA),
            duration: const Duration(milliseconds: 500),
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
    });
  }

  void cycleSpeed(Future<void> Function(QuranReaderSettings) onUpdateSettings) {
    onHapticLight();
    final next = (controller.settings.autoScrollSpeed % 3) + 1;
    unawaited(onUpdateSettings(controller.settings.copyWith(autoScrollSpeed: next)));
    restartTimer();
  }

  void dispose() {
    _timer?.cancel();
  }
}
