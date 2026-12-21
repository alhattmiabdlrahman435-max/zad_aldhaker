import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../models/quran_models.dart';
import '../../services/quran_audio_service.dart';
import '../../services/quran_qiraat_store.dart';
import '../../services/quran_review_controller.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../state/mushaf_reader_controller.dart';
import '../navigation/mushaf_review_dock.dart';
import '../sanaa_mushaf_chrome.dart';
import '../scholarly/unified_word_card_sheet.dart';
import '../sheets/mushaf_gharib_mutashabihat_sheet.dart';
import 'ayah_context_menu.dart';
import 'mushaf_page_canvas.dart';
import 'mushaf_riwayah_reader_canvas.dart';
import 'mushaf_surah_list_canvas.dart';

/// Main Mushaf reading viewport containing the Page/Surah canvas,
/// floating Ayah context menu, and Auto-Scroll indicator pill.
class MushafReaderBody extends StatelessWidget {
  final MushafReaderController controller;
  final QuranReviewController reviewController;
  final QuranAudioService audio;
  final MushafPaperTheme paper;
  final PageController pageController;
  final List<HighlightVerse> highlights;
  final AyahHighlightStyle highlightStyle;
  final bool autoScrollActive;
  final ValueListenable<int>? autoScrollRemaining;
  final VoidCallback onHapticLight;
  final void Function(int surah, int ayah, int wordIndex, String wordText)
      onWordTap;
  final VoidCallback onOpenQuickJump;
  final void Function(int surah, int ayah) onPlayFromAyah;
  final void Function(int surah, int ayah, {int initialTab}) onOpenAyahSheet;
  final VoidCallback onCycleAutoScrollSpeed;
  final VoidCallback onStopAutoScroll;
  final VoidCallback? onOpenRiwayahPicker;
  final VoidCallback? onReturnToHafs;

  const MushafReaderBody({
    super.key,
    required this.controller,
    required this.reviewController,
    required this.audio,
    required this.paper,
    required this.pageController,
    required this.highlights,
    required this.highlightStyle,
    required this.autoScrollActive,
    this.autoScrollRemaining,
    required this.onHapticLight,
    required this.onWordTap,
    required this.onOpenQuickJump,
    required this.onPlayFromAyah,
    required this.onOpenAyahSheet,
    required this.onCycleAutoScrollSpeed,
    required this.onStopAutoScroll,
    this.onOpenRiwayahPicker,
    this.onReturnToHafs,
  });

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    final currentPage = controller.currentPage;

    return Stack(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (controller.selectedSurah != null) {
              controller.clearSelection();
              return;
            }
            onHapticLight();
            controller.setChromeVisible(!controller.chromeVisible);
          },
          child: ListenableBuilder(
            listenable: Listenable.merge([
              reviewController,
              QuranQiraatStore.instance,
              QuranRiwayahMushafStore.instance,
            ]),
            builder: (context, _) {
              final riwayahStore = QuranRiwayahMushafStore.instance;
              if (riwayahStore.isRiwayahActive) {
                return MushafRiwayahReaderCanvas(
                  meta: riwayahStore.activeMeta!,
                  settings: settings,
                  currentPage: currentPage,
                  currentSurah: controller.currentSurah,
                  jumpTargetSurah: controller.selectedSurah,
                  jumpTargetAyah: controller.selectedAyah,
                  bookmarks: controller.bookmarks,
                  pageController: pageController,
                  onPageChanged: controller.onPageChanged,
                  onOpenQuickJump: onOpenQuickJump,
                  onOpenRiwayahPicker: onOpenRiwayahPicker ?? () {},
                  onReturnToHafs: onReturnToHafs ??
                      () => unawaited(riwayahStore.activateRiwayah(null)),
                  onToggleBookmark: controller.toggleBookmark,
                  onOpenAyahSheet: onOpenAyahSheet,
                  onJumpToLocation: ({page, surah, ayah}) =>
                      controller.jumpToLocation(
                    page: page,
                    surah: surah,
                    ayah: ayah,
                  ),
                );
              }

              final reviewHighlights = reviewController.buildWordHighlights(
                settings: settings,
                paper: paper,
                currentPage: currentPage,
                currentSurah: controller.currentSurah,
                activeAudioSurah:
                    audio.hasActiveSession ? audio.activeSurah : null,
                activeAudioAyah:
                    audio.hasActiveSession ? audio.activeAyah : null,
                activeAudioWordIndex:
                    audio.hasActiveSession ? audio.activeWordIndex : null,
                speakingWord: audio.speakingWord,
                selectedSurah: controller.selectedSurah,
                selectedAyah: controller.selectedAyah,
                selectedWordIndex: controller.selectedWordIndex,
              );
              final qiraatStore = QuranQiraatStore.instance;
              final wordHighlights =
                  (settings.reviewMode == QuranReviewMode.off &&
                          qiraatStore.isInstalled &&
                          qiraatStore.highlightOnMushaf)
                      ? [
                          ...reviewHighlights,
                          ...qiraatStore.buildPageWordHighlights(
                            currentPage,
                            isDark: paper.isDark,
                            isTajweed: settings.isTajweed,
                          ),
                        ]
                      : reviewHighlights;

              if (settings.readingMode == QuranReadingMode.mushafPage) {
                return MushafPageCanvas(
                  edition: settings.edition,
                  pageController: pageController,
                  paper: paper,
                  highlights: highlights,
                  wordHighlights: wordHighlights,
                  highlightStyle: highlightStyle,
                  isTajweed: settings.isTajweed,
                  bookmarks: controller.bookmarks,
                  firstSurahOnPage: controller.firstSurahOnPage,
                  onPageChanged: controller.onPageChanged,
                  onWordTap: onWordTap,
                  onAyahTap: (s, a) {
                    onHapticLight();
                    controller.selectAyah(s, a);
                  },
                  onOpenQuickJump: () {
                    onHapticLight();
                    onOpenQuickJump();
                  },
                  onOpenSurahInfo: (s) => showSurahInfoSheet(context, s),
                );
              }

              return MushafSurahListCanvas(
                currentSurah: controller.currentSurah,
                selectedSurah: controller.selectedSurah,
                selectedAyah: controller.selectedAyah,
                edition: settings.edition,
                paper: paper,
                isTajweed: settings.isTajweed,
                listFontSize: settings.listFontSize,
                highlights: highlights,
                wordHighlights: wordHighlights,
                highlightStyle: highlightStyle,
                itemScrollController: controller.surahScrollController,
                itemPositionsListener: controller.surahPositionsListener,
                onWordTap: onWordTap,
                onAyahTap: (s, a) {
                  onHapticLight();
                  controller.selectAyah(s, a);
                },
                onOpenSurahInfo: (s) => showSurahInfoSheet(context, s),
                onPreviousSurah: () {
                  onHapticLight();
                  controller.jumpToLocation(
                    surah: controller.currentSurah - 1,
                    ayah: 1,
                  );
                },
                onNextSurah: () {
                  onHapticLight();
                  controller.jumpToLocation(
                    surah: controller.currentSurah + 1,
                    ayah: 1,
                  );
                },
                onOpenQuickJump: onOpenQuickJump,
              );
            },
          ),
        ),
        if (!QuranRiwayahMushafStore.instance.isRiwayahActive &&
            controller.selectedSurah != null &&
            controller.selectedAyah != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 10,
            child: AyahContextMenu(
              paper: paper,
              surah: controller.selectedSurah!,
              ayah: controller.selectedAyah!,
              isBookmarked: controller.bookmarks.any(
                (b) =>
                    b.key ==
                    '${controller.selectedSurah}:${controller.selectedAyah}',
              ),
              onPlayAyah: () => onPlayFromAyah(
                controller.selectedSurah!,
                controller.selectedAyah!,
              ),
              onOpenTafsir: () => onOpenAyahSheet(
                controller.selectedSurah!,
                controller.selectedAyah!,
                initialTab: 0,
              ),
              onOpenTajweed: () => onOpenAyahSheet(
                controller.selectedSurah!,
                controller.selectedAyah!,
                initialTab: 3,
              ),
              onOpenGharib: () => showAyahGharibAndMutashabihatSheet(
                context: context,
                surahNumber: controller.selectedSurah!,
                ayahNumber: controller.selectedAyah!,
                onJumpToSimilarAyah: (s, a) {
                  controller.jumpToLocation(surah: s, ayah: a);
                },
              ),
              onOpenWordCard: () {
                final s = controller.selectedSurah!;
                final a = controller.selectedAyah!;
                final w = controller.selectedWordIndex ?? 0;
                showUnifiedWordCardSheet(
                  context: context,
                  surahNumber: s,
                  ayahNumber: a,
                  wordIndex: w,
                  wordText: '',
                  isTajweed: settings.isTajweed,
                  onOpenFullAyahSheet: () =>
                      onOpenAyahSheet(s, a, initialTab: 0),
                  onJumpToAyah: (page, surah, ayah) =>
                      controller.jumpToLocation(
                        page: page,
                        surah: surah,
                        ayah: ayah,
                      ),
                );
              },
              onToggleBookmark: (bm) {
                onHapticLight();
                unawaited(controller.toggleBookmark(bm));
              },
              onClose: controller.clearSelection,
            ),
          ),
        if (autoScrollActive)
          Positioned(
            left: 16,
            right: 16,
            bottom: controller.selectedSurah != null &&
                    controller.selectedAyah != null
                ? 170.0
                : 10.0,
            child: Center(
              child: MushafAutoScrollPill(
                paper: paper,
                currentPage: currentPage,
                speedLevel: settings.autoScrollSpeed,
                remainingSeconds: autoScrollRemaining,
                onCycleSpeed: onCycleAutoScrollSpeed,
                onStop: onStopAutoScroll,
              ),
            ),
          ),
      ],
    );
  }
}
