import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../main.dart' show appHapticsNotifier;
import '../models/quran_models.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_hifz_analytics_store.dart';
import '../services/quran_review_controller.dart';
import '../services/quran_voice_recitation_service.dart';
import 'mushaf_reader_controller.dart';

/// Coordinates voice recitation recognition, test-before-audio replay,
/// auto-page-turning, and audio session highlighting for [MushafReaderScreen].
class MushafVoiceAudioCoordinator {
  final QuranAudioService audio;
  final QuranVoiceRecitationService voice;
  final QuranReviewController reviewController;
  final MushafReaderController controller;
  final bool Function() isMounted;
  final VoidCallback onHapticLight;
  final VoidCallback onHapticMedium;

  Timer? _voiceAutoTurnTimer;
  Timer? _testAyahAudioTriggerTimer;
  String? _lastAutoPlayedTestAyahKey;

  MushafVoiceAudioCoordinator({
    required this.audio,
    required this.voice,
    required this.reviewController,
    required this.controller,
    required this.isMounted,
    required this.onHapticLight,
    required this.onHapticMedium,
  });

  QuranReaderSettings get _settings => controller.settings;
  int get _currentPage => controller.currentPage;
  @visibleForTesting
  bool get hasPendingAutoTurnTimer => _voiceAutoTurnTimer?.isActive ?? false;

  void attach() {
    audio.addListener(onAudioSessionVisibilityChanged);
    audio.onActiveAyahChanged = handleActiveAudioAyahChanged;
    voice.onWordRecited = handleUserVoiceWordRecited;
    voice.onMistake = handleUserVoiceMistake;
    voice.onMistakeResolved = handleUserVoiceMistakeResolved;
    voice.onCursorMoved = handleUserVoiceCursorMoved;
    voice.onLocationChangedOutsidePage = handleUserVoiceLocationChangedOutsidePage;
    voice.trackingSnapshotNotifier.addListener(_onTrackingSnapshotChanged);
  }

  void _onTrackingSnapshotChanged() {
    if (!isMounted()) return;
    reviewController.syncFromTrackingSnapshot(
      voice.trackingSnapshotNotifier.value,
    );
  }

  void detachAndDispose() {
    _voiceAutoTurnTimer?.cancel();
    _testAyahAudioTriggerTimer?.cancel();
    audio.removeListener(onAudioSessionVisibilityChanged);
    if (audio.onActiveAyahChanged == handleActiveAudioAyahChanged) audio.onActiveAyahChanged = null;
    if (voice.onWordRecited == handleUserVoiceWordRecited) voice.onWordRecited = null;
    if (voice.onMistake == handleUserVoiceMistake) voice.onMistake = null;
    if (voice.onMistakeResolved == handleUserVoiceMistakeResolved) voice.onMistakeResolved = null;
    if (voice.onCursorMoved == handleUserVoiceCursorMoved) voice.onCursorMoved = null;
    if (voice.onLocationChangedOutsidePage == handleUserVoiceLocationChangedOutsidePage) {
      voice.onLocationChangedOutsidePage = null;
    }
    voice.trackingSnapshotNotifier.removeListener(_onTrackingSnapshotChanged);
    unawaited(voice.stopListening());
  }

  void cancelTestTimers() {
    _testAyahAudioTriggerTimer?.cancel();
    _lastAutoPlayedTestAyahKey = null;
  }

  Future<void> updateSettings(QuranReaderSettings next) {
    return controller.updateSettings(
      next,
      onCancelTestTimers: cancelTestTimers,
    );
  }

  void handleUserVoiceWordRecited(
    int surah,
    int ayah,
    int revealedWordsCount,
    int totalWordsInAyah,
    bool isLastOnPage,
  ) {
    if (!isMounted()) return;
    reviewController.revealWordsProgress(
      surah, ayah,
      revealedWordsCount: revealedWordsCount,
      totalWordsInAyah: totalWordsInAyah,
      alsoRevealPrecedingOnPage: false,
      bypassMistakeHold:
          !_settings.strictCorrectionHold ||
          _settings.reviewMode == QuranReviewMode.voiceFollowOnly,
    );

    if (_settings.reviewMode == QuranReviewMode.testBeforeAudio) {
      final ayahCompleted = revealedWordsCount >= totalWordsInAyah;
      if (!ayahCompleted) {
        _testAyahAudioTriggerTimer?.cancel();
        return;
      }
      if (_settings.strictCorrectionHold &&
          reviewController.currentMistake != null) {
        return;
      }
      final completedKey = '$surah:$ayah';
      if (_lastAutoPlayedTestAyahKey == completedKey) return;

      _testAyahAudioTriggerTimer?.cancel();
      _testAyahAudioTriggerTimer = Timer(
        const Duration(milliseconds: 550),
        () => unawaited(
          _playCompletedTestAyahAndPrepareNext(
            surah,
            ayah,
            totalWordsInAyah,
            isLastOnPage,
          ),
        ),
      );
      return;
    }

    if (isLastOnPage &&
        _settings.autoTurnPage &&
        _settings.readingMode == QuranReadingMode.mushafPage &&
        _currentPage < totalPagesCount) {
      final nextPage = _currentPage + 1;
      final expectedGen = voice.state.sessionGeneration;
      final expectedFromPage = _currentPage;
      _voiceAutoTurnTimer?.cancel();
      _voiceAutoTurnTimer = Timer(const Duration(milliseconds: 900), () {
        if (!isMounted() || !voice.isActive) return;
        if (voice.state.sessionGeneration != expectedGen) return;
        if (_currentPage != expectedFromPage ||
            voice.trackingSnapshotNotifier.value.currentPage != expectedFromPage) {
          return;
        }
        reviewController.resetPage(nextPage);
        controller.jumpToLocation(page: nextPage);
        voice.bindToPage(nextPage, startAyahIdx: 0, isTajweed: _settings.isTajweed);
      });
    }
  }

  Future<void> _playCompletedTestAyahAndPrepareNext(
    int surah,
    int ayah,
    int totalWordsInAyah,
    bool isLastOnPage,
  ) async {
    if (!isMounted() || _settings.reviewMode != QuranReviewMode.testBeforeAudio) {
      return;
    }
    if (_settings.strictCorrectionHold &&
        reviewController.currentMistake != null) {
      return;
    }
    final completedKey = '$surah:$ayah';
    if (_lastAutoPlayedTestAyahKey == completedKey) return;
    if (!reviewController.isAyahRevealed(surah, ayah) &&
        reviewController.revealedWordCount(surah, ayah) < totalWordsInAyah) {
      return;
    }

    _lastAutoPlayedTestAyahKey = completedKey;
    await voice.stopListening();
    if (!isMounted() || _settings.reviewMode != QuranReviewMode.testBeforeAudio) {
      return;
    }

    await audio.playSingleAyah(
      surah: surah,
      ayah: ayah,
      isTajweed: _settings.isTajweed,
      onCompleted: () => _onCompletedTestAyahAudio(surah, ayah, isLastOnPage),
    );
  }

  void _onCompletedTestAyahAudio(int surah, int ayah, bool isLastOnPage) {
    if (!isMounted() || _settings.reviewMode != QuranReviewMode.testBeforeAudio) {
      return;
    }
    if (isLastOnPage) {
      if (_settings.autoTurnPage &&
          _settings.readingMode == QuranReadingMode.mushafPage &&
          _currentPage < totalPagesCount) {
        final nextPage = _currentPage + 1;
        _lastAutoPlayedTestAyahKey = null;
        reviewController.resetPage(nextPage);
        controller.jumpToLocation(page: nextPage);
        unawaited(
          voice.startListening(
            pageNumber: nextPage,
            startAyahIdx: 0,
            isTajweed: _settings.isTajweed,
          ),
        );
      }
      return;
    }

    final pairs = <(int, int)>[];
    for (final range in getPageData(_currentPage)) {
      final s = (range['surah'] as num).toInt();
      final start = (range['start'] as num).toInt();
      final end = (range['end'] as num).toInt();
      for (int a = start; a <= end; a++) {
        pairs.add((s, a));
      }
    }
    final idx = pairs.indexWhere((e) => e.$1 == surah && e.$2 == ayah);
    if (idx < 0 || idx + 1 >= pairs.length) return;

    final nextIdx = idx + 1;
    final nextPair = pairs[nextIdx];
    reviewController.setCursor(nextPair.$1, nextPair.$2, 0);
    unawaited(
      voice.startListening(
        pageNumber: _currentPage,
        startAyahIdx: nextIdx,
        isTajweed: _settings.isTajweed,
      ),
    );
  }

  void handleUserVoiceMistake(QuranRecitationMistake mistake) {
    if (!isMounted()) return;
    if (_settings.reviewMode == QuranReviewMode.voiceFollowOnly) return;
    if (appHapticsNotifier.value) {
      unawaited(voice.triggerErrorVibration());
    }
    reviewController.reportMistake(
      mistake,
      rollBackProgress: _settings.strictCorrectionHold,
    );
    unawaited(
      QuranHifzAnalyticsStore.instance.recordMistake(
        mistake,
        confidence: mistake.confidence,
      ),
    );
  }

  void handleUserVoiceMistakeResolved(int surah, int ayah, int wordIndex) {
    if (!isMounted()) return;
    reviewController.clearMistakeAt(surah, ayah, wordIndex, notify: false);
  }

  void handleUserVoiceCursorMoved(int surah, int ayah, int wordIndex) {
    if (!isMounted()) return;
    reviewController.setCursor(surah, ayah, wordIndex);
  }

  void handleUserVoiceLocationChangedOutsidePage(int page, int surah, int ayah) {
    if (!isMounted()) return;
    _voiceAutoTurnTimer?.cancel();
    if (controller.currentPage != page) {
      controller.jumpToLocation(
        page: page, surah: surah, ayah: ayah,
        switchToMushafPage: _settings.readingMode == QuranReadingMode.mushafPage,
      );
    }
  }

  void onAudioSessionVisibilityChanged() {
    if (!isMounted()) return;
    if (audio.hasActiveSession &&
        !audio.isSingleAyahTestMode &&
        !controller.playerBarOpen) {
      controller.setPlayerBarOpen(true);
    }
  }

  void handleActiveAudioAyahChanged(int surah, int ayah) {
    if (!isMounted()) return;
    reviewController.revealAyah(surah, ayah);

    final targetPage = getPageNumber(surah, ayah).clamp(1, totalPagesCount);
    if (!_settings.autoTurnPage) return;

    if (_settings.readingMode == QuranReadingMode.mushafPage) {
      if (targetPage != _currentPage) {
        controller.setCurrentLocation(page: targetPage, surah: surah);
        final pc = controller.pageController;
        if (pc != null && pc.hasClients) {
          pc.animateToPage(
            targetPage - 1,
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeInOutCubic,
          );
        }
      }
    } else {
      if (surah != controller.currentSurah) {
        controller.setCurrentLocation(page: targetPage, surah: surah);
      }
      if (controller.surahScrollController.isAttached) {
        controller.surahScrollController.scrollTo(
          index: ayah,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: 0.18,
        );
      }
    }
  }

  Future<void> playFromAyah(
    int surah,
    int ayah, {
    QuranAyahRange? customRange,
  }) async {
    onHapticLight();
    controller.setPlayerBarOpen(true);
    await audio.playFromAyah(
      surah: surah,
      ayah: ayah,
      currentPage: _currentPage,
      isTajweed: _settings.isTajweed,
      customRange: customRange,
    );
  }

  Future<void> startPageReviewWithVoice([
    QuranReviewMode targetMode = QuranReviewMode.revealWithUserVoice,
  ]) async {
    onHapticMedium();
    cancelTestTimers();
    if (audio.hasActiveSession) await audio.stop();

    reviewController.resetPage(_currentPage);
    if (_settings.reviewMode != targetMode) {
      await updateSettings(_settings.copyWith(reviewMode: targetMode));
    }
    voice.setSingleAyahGate(targetMode == QuranReviewMode.testBeforeAudio);
    voice.setTrackingOnlyNoMistakes(
      targetMode == QuranReviewMode.voiceFollowOnly,
    );
    await voice.startListening(
      pageNumber: _currentPage,
      startAyahIdx: 0,
      isTajweed: _settings.isTajweed,
    );
  }

  Future<void> toggleVoiceRecitation() async {
    onHapticLight();
    _testAyahAudioTriggerTimer?.cancel();
    if (voice.isActive ||
        (_settings.reviewMode == QuranReviewMode.testBeforeAudio &&
            audio.hasActiveSession)) {
      await voice.stopListening();
      if (audio.hasActiveSession) await audio.stop();
      return;
    }
    if (audio.hasActiveSession) await audio.stop();

    voice.setSingleAyahGate(
      _settings.reviewMode == QuranReviewMode.testBeforeAudio,
    );
    voice.setTrackingOnlyNoMistakes(
      _settings.reviewMode == QuranReviewMode.voiceFollowOnly,
    );
    final prog = reviewController.pageProgress(_currentPage);
    await voice.startListening(
      pageNumber: _currentPage,
      startAyahIdx: prog.revealed,
      isTajweed: _settings.isTajweed,
    );
  }

  void startPageReviewWithAudio() {
    if (voice.isActive) unawaited(voice.stopListening());
    reviewController.resetPage(_currentPage);
    if (!_settings.reviewMode.isEnabled ||
        _settings.reviewMode == QuranReviewMode.tapToReveal ||
        _settings.reviewMode.usesVoiceMic) {
      updateSettings(
        _settings.copyWith(reviewMode: QuranReviewMode.revealWithAudio),
      );
    }
    unawaited(
      playFromAyah(
        controller.firstSurahOnPage(_currentPage),
        controller.firstAyahOnPage(_currentPage),
      ),
    );
  }

  void handleWordTap(
    int surah,
    int ayah,
    int wordIndex,
    String wordText, {
    required void Function(int surah, int ayah, int wordIndex, String wordText)
        onOpenWordTajweed,
  }) {
    if (_settings.reviewMode.isEnabled) {
      if (reviewController.getMistakeAt(surah, ayah, wordIndex) != null) {
        onHapticLight();
        unawaited(
          audio.playWord(
            surah: surah,
            ayah: ayah,
            wordIndex: wordIndex,
            isTajweed: _settings.isTajweed,
          ),
        );
        final totalWords = QuranWordTokenHelper.getRenderedWordChunks(
          surah,
          ayah,
          isTajweed: _settings.isTajweed,
        ).length;
        final isHolding = reviewController.currentMistake?.surah == surah &&
            reviewController.currentMistake?.ayah == ayah &&
            reviewController.currentMistake?.wordIndex == wordIndex;
        reviewController.clearMistakeAt(surah, ayah, wordIndex);
        if (isHolding ||
            !reviewController.isWordRevealed(surah, ayah, wordIndex)) {
          final nextRevealed = wordIndex + 1;
          reviewController.revealWordsProgress(
            surah,
            ayah,
            revealedWordsCount: nextRevealed,
            totalWordsInAyah: totalWords,
            bypassMistakeHold: true,
          );
          voice.syncCursorToAyah(
            surah,
            ayah,
            wordIdx: nextRevealed >= totalWords ? 0 : nextRevealed,
          );
        }
        return;
      }

      if (!reviewController.isWordRevealed(surah, ayah, wordIndex)) {
        onHapticMedium();
        final totalWords = QuranWordTokenHelper.getRenderedWordChunks(
          surah,
          ayah,
          isTajweed: _settings.isTajweed,
        ).length;
        if (_settings.reviewMode.usesVoiceMic) {
          reviewController.revealWordsProgress(
            surah,
            ayah,
            revealedWordsCount: wordIndex + 1,
            totalWordsInAyah: totalWords,
            bypassMistakeHold: true,
          );
          voice.syncCursorToAyah(
            surah,
            ayah,
            wordIdx: (wordIndex + 1 >= totalWords) ? 0 : wordIndex + 1,
          );
        } else {
          reviewController.revealAyah(surah, ayah);
        }
        return;
      }
    }

    onHapticLight();
    controller.selectAyah(surah, ayah, wordIndex: wordIndex);
    if (_settings.playWordOnTap) {
      unawaited(
        audio.playWord(
          surah: surah,
          ayah: ayah,
          wordIndex: wordIndex,
          isTajweed: _settings.isTajweed,
        ),
      );
    }
    if (_settings.isTajweed) {
      onOpenWordTajweed(surah, ayah, wordIndex, wordText);
    }
  }
}
