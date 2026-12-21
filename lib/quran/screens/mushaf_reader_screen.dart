import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../main.dart' show appHapticsNotifier;
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_hifz_analytics_store.dart';
import '../services/quran_qiraat_store.dart';
import '../services/quran_review_controller.dart';
import '../services/quran_riwayah_audio_service.dart';
import '../services/quran_riwayah_mushaf_store.dart';
import '../services/quran_storage_service.dart';
import '../services/quran_voice_recitation_service.dart';
import '../state/mushaf_reader_controller.dart';
import '../state/mushaf_auto_scroll_controller.dart';
import '../state/mushaf_voice_audio_coordinator.dart';
import 'mushaf_sheet_launchers.dart';
import '../widgets/navigation/mushaf_bottom_dock.dart';
import '../widgets/navigation/mushaf_tools_sidebar.dart';
import '../widgets/navigation/mushaf_top_bar.dart';
import '../widgets/navigation/mushaf_tracking_diagnostics_overlay.dart';
import '../widgets/reader/mushaf_reader_body.dart';
import '../widgets/sanaa_mushaf_chrome.dart';
import '../widgets/sheets/mushaf_mastery_and_results_sheet.dart';
import '../widgets/sheets/mushaf_notes_browser_sheet.dart';
import '../widgets/sheets/mushaf_onboarding_sheet.dart';
import '../widgets/sheets/mushaf_qiraat_sheet.dart';
import '../widgets/sheets/mushaf_tafsir_manager_sheet.dart';

/// Complete offline 604-page Madinah Mushaf reader with two-page tablet spread,
/// Surah scrollable view, color-coded Tajweed, offline Tafsir Al-Muyassar,
/// normalized Arabic search, bookmarks, 4 paper themes, voice review, and Khatma sync.
class MushafReaderScreen extends StatefulWidget {
  final int? initialPage;
  final int? initialSurah;
  final int? highlightSurah;
  final int? highlightAyah;

  const MushafReaderScreen({
    super.key,
    this.initialPage,
    this.initialSurah,
    this.highlightSurah,
    this.highlightAyah,
  });

  @override
  State<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends State<MushafReaderScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final QuranAudioService _audio = QuranAudioService.instance;
  final QuranVoiceRecitationService _voice =
      QuranVoiceRecitationService.instance;
  final QuranReviewController _reviewController = QuranReviewController();
  late final MushafReaderController _controller;

  late final MushafVoiceAudioCoordinator _coordinator;
  late final MushafAutoScrollController _autoScroll;
  late final MushafSheetLaunchers _sheets;

  QuranReaderSettings get _settings => _controller.settings;
  int get _currentPage => _controller.currentPage;

  @override
  void initState() {
    super.initState();
    _controller = MushafReaderController(
      audio: _audio,
      voice: _voice,
      reviewController: _reviewController,
    );
    _coordinator = MushafVoiceAudioCoordinator(
      audio: _audio,
      voice: _voice,
      reviewController: _reviewController,
      controller: _controller,
      isMounted: () => mounted,
      onHapticLight: _hapticLight,
      onHapticMedium: _hapticMedium,
    );
    _controller.surahPositionsListener.itemPositions.addListener(
      _controller.onSurahListScrolled,
    );
    _autoScroll = MushafAutoScrollController(
      controller: _controller,
      isMounted: () => mounted,
      onHapticLight: _hapticLight,
      onStateChanged: () => setState(() {}),
    );
    _sheets = MushafSheetLaunchers(
      context: () => context,
      controller: _controller,
      coordinator: _coordinator,
      autoScroll: _autoScroll,
      audio: _audio,
      voice: _voice,
      onHapticLight: _hapticLight,
      onHapticMedium: _hapticMedium,
      onSyncActiveKhatma: _syncActiveKhatma,
    );
    _coordinator.attach();
    unawaited(_initAsync());
  }

  Future<void> _initAsync() async {
    unawaited(QuranQiraatStore.instance.ensureLoaded());
    await Future.wait([
      QuranRiwayahMushafStore.instance.ensureInitialized(),
      _controller.init(
        initialPage: widget.initialPage,
        initialSurah: widget.initialSurah,
        highlightSurah: widget.highlightSurah,
        highlightAyah: widget.highlightAyah,
      ),
    ]);
  }

  @override
  void dispose() {
    _autoScroll.dispose();
    _controller.surahPositionsListener.itemPositions.removeListener(
      _controller.onSurahListScrolled,
    );
    _coordinator.detachAndDispose();
    _reviewController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _hapticLight() {
    if (appHapticsNotifier.value) HapticFeedback.selectionClick();
  }

  void _hapticMedium() {
    if (appHapticsNotifier.value) HapticFeedback.mediumImpact();
  }

  Future<void> _syncActiveKhatma([int? page]) async {
    final message = await _controller.syncActiveKhatma(page);
    if (!mounted || message == null) return;
    _hapticMedium();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleExitReviewMode() async {
    if (QuranRiwayahMushafStore.instance.isRiwayahActive) {
      await _sheets.exitRiwayahReviewMode();
      return;
    }
    final page = _currentPage;
    final prog = _reviewController.pageProgress(page);
    final mistakes = _reviewController.sessionMistakesCount;
    unawaited(_voice.stopListening());
    await _coordinator.updateSettings(_settings.copyWith(reviewMode: QuranReviewMode.off));
    if (!mounted || prog.revealed <= 0) return;

    final mastery = await QuranStorageService.recordPageMasterySession(
      pageNumber: page,
      revealedAyahs: prog.revealed,
      totalAyahs: prog.total,
      mistakesCount: mistakes,
    );
    await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
      cardType: 'page',
      pageNumber: page,
      surah: _controller.firstSurahOnPage(page),
      ayah: _controller.firstAyahOnPage(page),
      accuracyPct: mastery.lastAccuracyPct,
      mistakesCount: mistakes,
    );
    if (!mounted) return;
    await showQuranSessionSummarySheet(
      context: context,
      mastery: mastery,
      revealedAyahs: prog.revealed,
      totalAyahs: prog.total,
      onRetryPage: () => unawaited(_coordinator.startPageReviewWithVoice()),
      onNextPageReview: page < totalPagesCount
          ? () {
              _controller.jumpToLocation(page: page + 1);
              unawaited(_coordinator.startPageReviewWithVoice());
            }
          : null,
      onOpenMasteryLog: _sheets.openMasteryLog,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _controller,
        _audio,
        QuranRiwayahMushafStore.instance,
      ]),
      builder: (context, _) {
        final paper = _settings.paperTheme;
        final pageCtrl = _controller.pageController;

        if (_controller.isLoading || pageCtrl == null) {
          return Scaffold(
            backgroundColor: paper.paperColor,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CupertinoActivityIndicator(color: paper.accentColor),
                  const SizedBox(height: 12),
                  Text(
                    'جاري فتح المصحف الشريف...',
                    style: TextStyle(
                      color: paper.inkColor.withValues(alpha: 0.78),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final highlights = _controller.buildHighlights();
        final highlightStyle = AyahHighlightStyle(
          opacity: paper.isDark ? 0.28 : 0.24,
          borderRadius: const BorderRadius.all(Radius.circular(6)),
        );
        final riwayahStore = QuranRiwayahMushafStore.instance;
        final displaySurah = (riwayahStore.isRiwayahActive &&
                _settings.readingMode == QuranReadingMode.mushafPage)
            ? riwayahStore.firstSurahOnPage(_currentPage)
            : _controller.currentSurah;
        final surahNameAr = QuranSurahMetadata.nameAr(displaySurah);
        final fallbackAyah = riwayahStore.isRiwayahActive
            ? riwayahStore.firstAyahOnPage(_currentPage)
            : (_controller.selectedAyah ??
                _controller.firstAyahOnPage(_currentPage));

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: paper.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              key: _scaffoldKey,
              backgroundColor: paper.paperColor,
              drawer: MushafToolsSidebar(
                settings: _settings,
                currentPage: _currentPage,
                bookmarksCount: _controller.bookmarks.length,
                activeKhatma: _controller.activeKhatma,
                isAutoScrollActive: _autoScroll.isActive,
                onSelectTheme: (theme) {
                  _hapticLight();
                  unawaited(
                    _coordinator.updateSettings(_settings.copyWith(paperTheme: theme)),
                  );
                },
                onToggleTajweed: (val) {
                  _hapticLight();
                  unawaited(_coordinator.updateSettings(_settings.copyWith(isTajweed: val)));
                },
                onOpenSettings: _sheets.openSettings,
                onOpenQuickJumpTab: _sheets.openQuickJump,
                onOpenSearch: _sheets.openSearch,
                onOpenBookmarks: _sheets.openBookmarks,
                onOpenNotes: () => showMushafNotesBrowserSheet(
                  context: context,
                  onJumpToAyah: (page, surah, ayah) => _controller.jumpToLocation(
                    page: page,
                    surah: surah,
                    ayah: ayah,
                  ),
                ),
                onOpenTafsirManager: () => showMushafTafsirManagerSheet(
                  context: context,
                  onJumpToAyah: (page, surah, ayah) => _controller.jumpToLocation(
                    page: page,
                    surah: surah,
                    ayah: ayah,
                  ),
                ),
                onOpenQiraat: () => showMushafQiraatSheet(
                  context,
                  surahNumber: _controller.currentSurah,
                  ayahNumber: fallbackAyah,
                  pageNumber: _currentPage,
                  onBeforeActivateNonHafs: _sheets.stopHafsVoiceIfActive,
                  onJumpToAyah: (page, surah, ayah) => _controller.jumpToLocation(
                    page: page,
                    surah: surah,
                    ayah: ayah,
                  ),
                ),
                onOpenRiwayahPicker: _sheets.openRiwayahPicker,
                onSyncKhatma: () => unawaited(_syncActiveKhatma(_currentPage)),
                onOpenMasteryLog: _sheets.openMasteryLog,
                onOpenMistakeHistory: _sheets.openMistakeHistory,
                onOpenSmartQuiz: _sheets.openSmartQuiz,
                onToggleAutoScroll: _autoScroll.toggle,
                onOpenTajweedGuide: () => showTajweedGuideSheet(context),
                onShowOnboardingTour: () =>
                    unawaited(showQuranOnboardingTourSheet(context)),
              ),
              body: SafeArea(
                child: Column(
                  children: [
                    MushafTrackingDiagnosticsPanel(voice: _voice),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: _controller.chromeVisible
                          ? MushafTopBar(
                              key: const ValueKey('mushaf_top_bar'),
                              paper: paper,
                              surahNameAr: surahNameAr,
                              currentPage: _currentPage,
                              onBack: () => Navigator.maybePop(context),
                              onOpenQuickJump: _sheets.openQuickJump,
                              onOpenSearch: _sheets.openSearch,
                              onHideChrome: () {
                                _hapticLight();
                                _controller.setChromeVisible(false);
                              },
                            )
                          : MushafMinimalPeekPill(
                              key: const ValueKey('mushaf_minimal_peek_pill'),
                              paper: paper,
                              surahNameAr: surahNameAr,
                              currentPage: _currentPage,
                              onOpenQuickJump: _sheets.openQuickJump,
                              onShowChrome: () {
                                _hapticLight();
                                _controller.setChromeVisible(true);
                              },
                            ),
                    ),
                    Expanded(
                      child: MushafReaderBody(
                        controller: _controller,
                        reviewController: _reviewController,
                        audio: _audio,
                        paper: paper,
                        pageController: pageCtrl,
                        highlights: highlights,
                        highlightStyle: highlightStyle,
                        autoScrollActive: _autoScroll.isActive,
                        autoScrollRemaining: _autoScroll.remainingSeconds,
                        onHapticLight: _hapticLight,
                        onWordTap: (s, a, w, text) => _coordinator.handleWordTap(
                          s,
                          a,
                          w,
                          text,
                          onOpenWordTajweed: (surah, ayah, wordIdx, wordText) =>
                              showWordTajweedSheet(
                            context: context,
                            surahNumber: surah,
                            ayahNumber: ayah,
                            wordIndex: wordIdx,
                            wordText: wordText,
                            isTajweed: _settings.isTajweed,
                            onPlayAyah: () => _coordinator.playFromAyah(surah, ayah),
                            onOpenFullAyahSheet: () => _sheets.openAyahDetails(surah, ayah),
                            onJumpToAyah: (page, s, a) => _controller.jumpToLocation(
                              page: page,
                              surah: s,
                              ayah: a,
                            ),
                          ),
                        ),
                        onOpenQuickJump: _sheets.openQuickJump,
                        onPlayFromAyah: (s, a) => _coordinator.playFromAyah(s, a),
                        onOpenAyahSheet: _sheets.openAyahDetails,
                        onCycleAutoScrollSpeed: () => _autoScroll.cycleSpeed(_coordinator.updateSettings),
                        onStopAutoScroll: _autoScroll.toggle,
                        onOpenRiwayahPicker: _sheets.openRiwayahPicker,
                        onReturnToHafs: _sheets.returnToHafs,
                      ),
                    ),
                    MushafTrackingDiagnosticsPanel(voice: _voice),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: MushafBottomDock(
                        paper: paper,
                        settings: _settings,
                        reviewController: _reviewController,
                        currentPage: _currentPage,
                        currentSurah:
                            _controller.selectedSurah ??
                            _controller.currentSurah,
                        fallbackAyah: fallbackAyah,
                        chromeVisible: _controller.chromeVisible,
                        playerBarOpen: _controller.playerBarOpen,
                        onToggleAudioOrSettings: () {
                          _hapticLight();
                          if (QuranRiwayahMushafStore
                              .instance.isRiwayahActive) {
                            final rStore = QuranRiwayahMushafStore.instance;
                            final rAudio = QuranRiwayahAudioService.instance;
                            final meta = rStore.activeMeta!;
                            if (rAudio.hasActiveSession) {
                              unawaited(rAudio.stop());
                            } else {
                              final pageAyahs = rStore.getPageAyahs(_currentPage);
                              if (pageAyahs.isNotEmpty) {
                                unawaited(rAudio.playAyah(meta, pageAyahs.first));
                              }
                            }
                            return;
                          }
                          if (_controller.playerBarOpen &&
                              !_audio.hasActiveSession) {
                            _sheets.openAudioSettings();
                          } else if (!_controller.playerBarOpen) {
                            _controller.setPlayerBarOpen(true);
                            final s = _controller.selectedSurah ??
                                _controller.firstSurahOnPage(_currentPage);
                            final a = _controller.selectedAyah ??
                                _controller.firstAyahOnPage(_currentPage);
                            unawaited(_coordinator.playFromAyah(s, a));
                          } else {
                            final s = _audio.activeSurah ??
                                _controller.selectedSurah ??
                                _controller.firstSurahOnPage(_currentPage);
                            final a = _audio.activeAyah ??
                                _controller.selectedAyah ??
                                _controller.firstAyahOnPage(_currentPage);
                            unawaited(
                              _audio.togglePlayPause(
                                fallbackSurah: s,
                                fallbackAyah: a,
                                currentPage: _currentPage,
                                isTajweed: _settings.isTajweed,
                              ),
                            );
                          }
                        },
                        onOpenReviewSheet: () {
                          _hapticLight();
                          _sheets.openReviewModeGuarded();
                        },
                        onOpenQuickJump: () {
                          _hapticLight();
                          _sheets.openQuickJump();
                        },
                        onOpenSidebar: () {
                          _hapticLight();
                          _scaffoldKey.currentState?.openDrawer();
                        },
                        onStartAudioReview: _sheets.startAudioReviewGuarded,
                        onToggleVoiceRecitation:
                            _sheets.toggleVoiceRecitationGuarded,
                        onExitReviewMode: () =>
                            unawaited(_handleExitReviewMode()),
                        onExplainMistake: _sheets.showMistakeExplanation,
                        onOpenAudioSettings: _sheets.openAudioSettings,
                        onCloseAudioBar: () =>
                            _controller.setPlayerBarOpen(false),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
