import 'dart:async';
import 'package:flutter/material.dart';
import '../models/quran_models.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_review_controller.dart';
import '../services/quran_riwayah_audio_service.dart';
import '../services/quran_riwayah_mushaf_store.dart';
import '../services/quran_riwayah_tasmee_controller.dart';
import '../services/quran_voice_recitation_service.dart';
import '../state/mushaf_auto_scroll_controller.dart';
import '../state/mushaf_reader_controller.dart';
import '../state/mushaf_voice_audio_coordinator.dart';
import '../widgets/navigation/mushaf_review_dock.dart';
import '../widgets/quran_audio_player_bar.dart';
import '../widgets/sanaa_mushaf_chrome.dart';
import '../widgets/sheets/mushaf_mastery_and_results_sheet.dart';
import '../widgets/sheets/mushaf_mistake_history_sheet.dart';
import '../widgets/sheets/mushaf_quick_jump_sheet.dart';
import '../widgets/sheets/mushaf_riwayah_picker_sheet.dart';
import '../widgets/sheets/mushaf_settings_sheet.dart';
import '../widgets/sheets/mushaf_smart_quiz_sheet.dart';
import '../widgets/sheets/mushaf_utility_sheets.dart';

/// Launches modal sheets for [MushafReaderScreen] without bloating the screen file.
class MushafSheetLaunchers {
  final BuildContext Function() context;
  final MushafReaderController controller;
  final MushafVoiceAudioCoordinator coordinator;
  final MushafAutoScrollController autoScroll;
  final QuranAudioService audio;
  final QuranVoiceRecitationService voice;
  final VoidCallback onHapticLight;
  final VoidCallback onHapticMedium;
  final Future<void> Function([int? page]) onSyncActiveKhatma;

  const MushafSheetLaunchers({
    required this.context,
    required this.controller,
    required this.coordinator,
    required this.autoScroll,
    required this.audio,
    required this.voice,
    required this.onHapticLight,
    required this.onHapticMedium,
    required this.onSyncActiveKhatma,
  });

  QuranReaderSettings get _settings => controller.settings;
  int get _currentPage => controller.currentPage;

  void openAudioSettings() {
    final startSurah = audio.activeSurah ??
        controller.selectedSurah ??
        controller.firstSurahOnPage(_currentPage);
    final startAyah = audio.activeAyah ??
        controller.selectedAyah ??
        controller.firstAyahOnPage(_currentPage);
    showQuranAudioSettingsSheet(
      context: context(),
      settings: _settings,
      currentSurah: startSurah,
      currentPage: _currentPage,
      currentAyah: startAyah,
      onUpdateSettings: coordinator.updateSettings,
      onStartPlayback: (customRange) {
        final s = customRange?.startSurah ?? startSurah;
        final a = customRange?.startAyah ?? startAyah;
        unawaited(coordinator.playFromAyah(s, a, customRange: customRange));
      },
    );
  }

  void stopHafsVoiceIfActive() {
    if (voice.isActive || voice.isListening) {
      unawaited(voice.stopListening());
    }
    if (audio.hasActiveSession) {
      unawaited(audio.stop());
    }
    if (_settings.reviewMode != QuranReviewMode.off) {
      unawaited(
        coordinator.updateSettings(
          _settings.copyWith(reviewMode: QuranReviewMode.off),
        ),
      );
    }
  }

  void showHafsOnlyMessage(String message) {
    ScaffoldMessenger.of(context()).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void openRiwayahPicker() {
    unawaited(
      showMushafRiwayahPickerSheet(
        context(),
        onBeforeActivateNonHafs: stopHafsVoiceIfActive,
      ),
    );
  }

  void openReviewModeGuarded() {
    final rStore = QuranRiwayahMushafStore.instance;
    if (rStore.isRiwayahActive && rStore.activeMeta != null) {
      final meta = rStore.activeMeta!;
      final tasmee = QuranRiwayahTasmeeController.instance;
      showQuranReviewModeSheet(
        context: context(),
        settings: _settings.copyWith(reviewMode: tasmee.reviewMode),
        onSelectMode: (mode) {
          unawaited(QuranRiwayahAudioService.instance.stop());
          if (mode == QuranReviewMode.off) {
            unawaited(tasmee.finishAndSaveSession());
            return;
          }
          unawaited(tasmee.stopListening());
          final hide = mode != QuranReviewMode.voiceFollowOnly;
          tasmee.bindPage(meta, _currentPage, hideAyahs: hide, mode: mode);
          if (mode.usesVoiceMic) {
            unawaited(tasmee.startListening());
          } else if (mode == QuranReviewMode.revealWithAudio) {
            startAudioReviewGuarded();
          }
        },
        onSelectHighAccuracyModel: (_) {},
        onSelectStrictHold: (_) {},
        onResetAndStartVoice: () {
          tasmee.bindPage(
            meta,
            _currentPage,
            hideAyahs: true,
            mode: QuranReviewMode.revealWithUserVoice,
          );
          unawaited(tasmee.startListening());
        },
        onResetAndStartAudio: startAudioReviewGuarded,
      );
      return;
    }
    openReviewMode();
  }

  void startAudioReviewGuarded() {
    final rStore = QuranRiwayahMushafStore.instance;
    if (rStore.isRiwayahActive && rStore.activeMeta != null) {
      final meta = rStore.activeMeta!;
      final tasmee = QuranRiwayahTasmeeController.instance;
      final rAudio = QuranRiwayahAudioService.instance;
      if (rAudio.isPlaying) {
        unawaited(rAudio.stop());
        return;
      }
      tasmee.bindPage(
        meta,
        _currentPage,
        hideAyahs: true,
        mode: QuranReviewMode.revealWithAudio,
      );
      final pageAyahs = rStore.getPageAyahs(_currentPage);
      if (pageAyahs.isNotEmpty) {
        tasmee.revealSpecificAyah(
          pageAyahs.first.surah,
          pageAyahs.first.number,
          moveCursor: true,
        );
        unawaited(rAudio.playAyah(meta, pageAyahs.first));
      }
      return;
    }
    coordinator.startPageReviewWithAudio();
  }

  Future<void> exitRiwayahReviewMode() async {
    unawaited(QuranRiwayahAudioService.instance.stop());
    final meta = QuranRiwayahMushafStore.instance.activeMeta;
    final mastery = await QuranRiwayahTasmeeController.instance.finishAndSaveSession();
    final ctx = context();
    if (!ctx.mounted || mastery == null || meta == null) return;
    showHafsOnlyMessage(
      'تم حفظ جلسة ${meta.rawiNameAr} — الإتقان ${mastery.lastAccuracyPct}%',
    );
  }

  void returnToHafs() {
    final returnPage = _currentPage;
    unawaited(QuranRiwayahAudioService.instance.stop());
    if (QuranRiwayahTasmeeController.instance.isActive) {
      unawaited(QuranRiwayahTasmeeController.instance.finishAndSaveSession());
    }
    unawaited(
      QuranRiwayahMushafStore.instance.activateRiwayah(null).then((_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context().mounted) {
            controller.jumpToLocation(page: returnPage);
          }
        });
      }),
    );
  }

  void toggleVoiceRecitationGuarded() {
    if (QuranRiwayahMushafStore.instance.isRiwayahActive) {
      showHafsOnlyMessage(
        'التتبع الصوتي مصمم لرواية حفص فقط — عُد إلى حفص لتشغيل التتبع.',
      );
      return;
    }
    unawaited(coordinator.toggleVoiceRecitation());
  }

  void openReviewMode() {
    showQuranReviewModeSheet(
      context: context(),
      settings: _settings,
      onSelectMode: (mode) {
        coordinator.updateSettings(_settings.copyWith(reviewMode: mode));
        if (mode.usesVoiceMic) {
          unawaited(coordinator.startPageReviewWithVoice(mode));
        }
      },
      onSelectHighAccuracyModel: (useFull) {
        coordinator.updateSettings(
          _settings.copyWith(useHighAccuracyVoiceModel: useFull),
        );
        unawaited(voice.setHighAccuracyModel(useFull));
      },
      onSelectStrictHold: (strict) {
        coordinator.updateSettings(
          _settings.copyWith(strictCorrectionHold: strict),
        );
        voice.setStrictHoldOnMistake(strict);
      },
      onResetAndStartVoice: () => unawaited(
        coordinator.startPageReviewWithVoice(
          _settings.reviewMode.usesVoiceMic
              ? _settings.reviewMode
              : QuranReviewMode.revealWithUserVoice,
        ),
      ),
      onResetAndStartAudio: coordinator.startPageReviewWithAudio,
    );
  }

  void openAyahDetails(int surah, int ayah, {int initialTab = 0}) {
    onHapticMedium();
    controller.selectAyah(surah, ayah);
    final isBookmarked =
        controller.bookmarks.any((b) => b.key == '$surah:$ayah');

    showAyahDetailsSheet(
      context: context(),
      surahNumber: surah,
      ayahNumber: ayah,
      isBookmarked: isBookmarked,
      initialShowTranslation: _settings.showTranslationInSheet,
      initialTab: initialTab,
      onShowTranslationChanged: (show) {
        coordinator.updateSettings(
          _settings.copyWith(showTranslationInSheet: show),
        );
      },
      onToggleBookmark: (bm) async {
        onHapticLight();
        await controller.toggleBookmark(bm);
      },
      onSyncKhatma: controller.activeKhatma != null ? onSyncActiveKhatma : null,
      onPlayAyah: () => coordinator.playFromAyah(surah, ayah),
      onJumpToAyah: (page, s, a) =>
          controller.jumpToLocation(page: page, surah: s, ayah: a),
    );
  }

  void openQuickJump([int initialTab = 0]) {
    showMushafQuickJumpDialog(
      context: context(),
      currentSurah: controller.currentSurah,
      currentPage: _currentPage,
      currentAyah:
          controller.selectedAyah ?? controller.firstAyahOnPage(_currentPage),
      initialTab: initialTab,
      onSelectLocation: ({int? page, int? surah, int? ayah}) {
        controller.jumpToLocation(page: page, surah: surah, ayah: ayah);
      },
    );
  }

  void openSearch() {
    showMushafSearchSheet(
      context: context(),
      onSelectAyah: (surah, ayah) {
        controller.jumpToLocation(
          surah: surah,
          ayah: ayah,
          switchToMushafPage:
              _settings.readingMode == QuranReadingMode.mushafPage,
        );
      },
    );
  }

  void openBookmarks() {
    showMushafBookmarksSheet(
      context: context(),
      bookmarks: controller.bookmarks,
      onSelectBookmark: ({int? page, int? surah, int? ayah}) {
        controller.jumpToLocation(page: page, surah: surah, ayah: ayah);
      },
      onBookmarksUpdated: controller.setBookmarks,
    );
  }

  void openSettings() {
    showMushafSettingsBottomSheet(
      context: context(),
      initialSettings: _settings,
      currentPage: _currentPage,
      activeKhatma: controller.activeKhatma,
      onSettingsChanged: coordinator.updateSettings,
      onSyncKhatma: onSyncActiveKhatma,
      isAutoScrollActive: autoScroll.isActive,
      onToggleAutoScroll: autoScroll.toggle,
      onOpenMasteryLog: openMasteryLog,
    );
  }

  void openMasteryLog() {
    showQuranMasteryLogSheet(
      context: context(),
      currentPage: _currentPage,
      onJumpToPage: (page) => controller.jumpToLocation(page: page),
      onJumpToLocation: (surah, ayah, page) => controller.jumpToLocation(
        surah: surah,
        ayah: ayah,
        page: page,
      ),
    );
  }

  void openMistakeHistory() {
    showMushafMistakeHistorySheet(
      context: context(),
      onJumpToLocation: (surah, ayah, page) => controller.jumpToLocation(
        surah: surah,
        ayah: ayah,
        page: page,
      ),
    );
  }

  void openSmartQuiz() {
    showMushafSmartQuizSheet(
      context: context(),
      currentPage: _currentPage,
      onJumpToLocation: (surah, ayah, page) => controller.jumpToLocation(
        surah: surah,
        ayah: ayah,
        page: page,
      ),
    );
  }

  void showMistakeExplanation(QuranRecitationMistake mistake) {
    showMushafMistakeExplanationSheet(
      context: context(),
      mistake: mistake,
      onListenCorrectWord: () {
        unawaited(
          audio.playWord(
            surah: mistake.surah,
            ayah: mistake.ayah,
            wordIndex: mistake.wordIndex,
            isTajweed: _settings.isTajweed,
          ),
        );
      },
    );
  }
}
