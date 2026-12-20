import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/quran_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_qiraat_store.dart';
import '../../services/quran_riwayah_audio_service.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_riwayah_tasmee_controller.dart';
import '../../services/quran_storage_service.dart';
import '../sanaa_mushaf_chrome.dart'
    show SanaaBasmallahBanner, showSurahInfoSheet;
import '../sheets/mushaf_gharib_mutashabihat_sheet.dart';
import '../sheets/mushaf_note_editor_sheet.dart';
import '../sheets/mushaf_qiraat_sheet.dart';
import 'mushaf_riwayah_ayah_bar.dart';
import 'mushaf_riwayah_svg_page_view.dart';
import 'mushaf_riwayah_text_widgets.dart';
import 'mushaf_unified_page_frame.dart';

/// Unified full-Quran reader canvas for non-Hafs Riwayat matching Hafs's exact
/// triple-bordered page frame, Juz/Hizb/Bookmark top bar, bottom page-number
/// medallion, two-page landscape spread, and bottom-dock controls.
class MushafRiwayahReaderCanvas extends StatefulWidget {
  final RiwayahMushafMeta meta;
  final QuranReaderSettings settings;
  final int currentPage;
  final int currentSurah;
  final int? jumpTargetSurah;
  final int? jumpTargetAyah;
  final List<QuranBookmark> bookmarks;
  final PageController pageController;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onOpenQuickJump;
  final VoidCallback onOpenRiwayahPicker;
  final VoidCallback onReturnToHafs;
  final Future<void> Function(QuranBookmark bookmark)? onToggleBookmark;
  final void Function(int surah, int ayah, {int initialTab}) onOpenAyahSheet;
  final void Function({int? page, int? surah, int? ayah}) onJumpToLocation;

  const MushafRiwayahReaderCanvas({
    super.key,
    required this.meta,
    required this.settings,
    required this.currentPage,
    required this.currentSurah,
    this.jumpTargetSurah,
    this.jumpTargetAyah,
    this.bookmarks = const [],
    required this.pageController,
    required this.onPageChanged,
    required this.onOpenQuickJump,
    required this.onOpenRiwayahPicker,
    required this.onReturnToHafs,
    this.onToggleBookmark,
    required this.onOpenAyahSheet,
    required this.onJumpToLocation,
  });

  @override
  State<MushafRiwayahReaderCanvas> createState() =>
      _MushafRiwayahReaderCanvasState();
}

class _MushafRiwayahReaderCanvasState extends State<MushafRiwayahReaderCanvas> {
  final _store = QuranRiwayahMushafStore.instance;
  final _audio = QuranRiwayahAudioService.instance;
  final _tasmee = QuranRiwayahTasmeeController.instance;
  late final PageController _localPageController;
  RiwayahAyah? _selectedAyah;
  bool _isSvgZoomed = false;
  bool _forceTextFallbackForPage = false;

  @override
  void initState() {
    super.initState();
    final matched = _resolveJumpTarget();
    final startPage = matched?.pageNumber ?? widget.currentPage;
    if (matched != null) _selectedAyah = matched;
    final initIdx = (startPage - 1).clamp(0, widget.meta.totalPages - 1);
    _localPageController = PageController(initialPage: initIdx);
    _audio.onAyahChanged = _handleAudioAyahAdvanced;
    _audio.onRangeCompleted = _handleAudioRangeCompleted;
    _tasmee.onAutoTurnPage = _handleTasmeeAutoTurn;
    _tasmee.onTestAyahCompletedForAudio = _handleTestAyahAudio;
  }

  void _handleTasmeeAutoTurn(int nextPage) {
    if (!mounted) return;
    widget.onPageChanged(nextPage);
    _tasmee.bindPage(
      widget.meta,
      nextPage,
      hideAyahs: _tasmee.hideAyahs,
      mode: _tasmee.reviewMode,
    );
  }

  void _handleTestAyahAudio(RiwayahAyah completedAyah) {
    if (!mounted) return;
    unawaited(
      _audio.playAyah(
        widget.meta,
        completedAyah,
        rangeEndAyah: completedAyah.number,
      ),
    );
  }

  void _handleAudioRangeCompleted() {
    if (!mounted) return;
    if (_tasmee.isActive && _tasmee.awaitingTestAudio) {
      unawaited(_tasmee.resumeAfterTestAudio());
    }
  }

  void _handleAudioAyahAdvanced(RiwayahAyah next) {
    if (!mounted) return;
    if (_tasmee.isActive &&
        _tasmee.reviewMode == QuranReviewMode.revealWithAudio) {
      if (next.pageNumber != _tasmee.pageNumber) {
        _tasmee.bindPage(
          widget.meta,
          next.pageNumber,
          hideAyahs: _tasmee.hideAyahs,
          mode: _tasmee.reviewMode,
        );
      }
      _tasmee.revealSpecificAyah(next.surah, next.number, moveCursor: true);
    } else {
      setState(() => _selectedAyah = next);
    }
    if (next.pageNumber != widget.currentPage) {
      widget.onPageChanged(next.pageNumber);
    }
  }

  RiwayahAyah? _resolveJumpTarget() {
    final s = widget.jumpTargetSurah;
    final a = widget.jumpTargetAyah;
    if (s == null || a == null) return null;
    return _store.findAyah(s, a, matchHafsNumber: true) ?? _store.findAyah(s, a);
  }

  @override
  void didUpdateWidget(covariant MushafRiwayahReaderCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final jumpChanged = oldWidget.jumpTargetSurah != widget.jumpTargetSurah ||
        oldWidget.jumpTargetAyah != widget.jumpTargetAyah;
    int desiredPage = widget.currentPage;

    if (oldWidget.meta.mushafId != widget.meta.mushafId) {
      unawaited(_audio.stop());
      if (_tasmee.isActive) unawaited(_tasmee.finishAndSaveSession());
      _isSvgZoomed = false;
      _forceTextFallbackForPage = false;
      _selectedAyah = jumpChanged ? _resolveJumpTarget() : null;
      if (_selectedAyah != null) desiredPage = _selectedAyah!.pageNumber;
    } else if (jumpChanged) {
      final found = _resolveJumpTarget();
      if (found != null) {
        _selectedAyah = found;
        desiredPage = found.pageNumber;
      }
    } else if (_selectedAyah != null &&
        widget.settings.readingMode == QuranReadingMode.mushafPage &&
        _selectedAyah!.pageNumber != widget.currentPage) {
      _selectedAyah = null;
      _forceTextFallbackForPage = false;
    }

    final targetIdx = (desiredPage - 1).clamp(0, widget.meta.totalPages - 1);
    if (oldWidget.meta.mushafId != widget.meta.mushafId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _localPageController.hasClients) {
          _localPageController.jumpToPage(targetIdx);
        }
      });
    } else if (_localPageController.hasClients) {
      final currIdx = (_localPageController.page ?? targetIdx.toDouble()).round();
      if (currIdx != targetIdx) _localPageController.jumpToPage(targetIdx);
    }
  }

  @override
  void dispose() {
    if (_audio.onAyahChanged == _handleAudioAyahAdvanced) _audio.onAyahChanged = null;
    if (_audio.onRangeCompleted == _handleAudioRangeCompleted) _audio.onRangeCompleted = null;
    if (_tasmee.onAutoTurnPage == _handleTasmeeAutoTurn) _tasmee.onAutoTurnPage = null;
    if (_tasmee.onTestAyahCompletedForAudio == _handleTestAyahAudio) _tasmee.onTestAyahCompletedForAudio = null;
    _localPageController.dispose();
    super.dispose();
  }

  void _selectAyah(RiwayahAyah ayah) {
    if (_tasmee.isActive) {
      if (_tasmee.reviewMode == QuranReviewMode.tapToReveal) {
        _tasmee.revealSpecificAyah(ayah.surah, ayah.number, moveCursor: true);
      }
      return;
    }
    setState(() => _selectedAyah = ayah);
  }

  void _handleSvgAyahTap(int surah, int ayahNumber) {
    if (_tasmee.isActive) {
      if (_tasmee.reviewMode == QuranReviewMode.tapToReveal) {
        _tasmee.revealSpecificAyah(surah, ayahNumber, moveCursor: true);
      }
      return;
    }
    final found = _store.findAyah(surah, ayahNumber) ??
        _store.findAyah(surah, ayahNumber, matchHafsNumber: true);
    if (found != null) _selectAyah(found);
  }

  Set<String> get _bookmarkKeySet => widget.bookmarks
      .where((b) => b.riwayahId == widget.meta.mushafId)
      .map((b) => '${b.surahNumber}:${b.ayahNumber}')
      .toSet();

  @override
  Widget build(BuildContext context) {
    final paper = widget.settings.paperTheme;
    final meta = widget.meta;
    final isSurahMode = widget.settings.readingMode == QuranReadingMode.surahList;

    return ListenableBuilder(
      listenable: Listenable.merge([_audio, _tasmee, QuranQiraatStore.instance]),
      builder: (context, _) {
        return Stack(
          children: [
            isSurahMode
                ? _buildSurahListView(paper, meta)
                : _buildPageView(paper, meta),
            if (!_tasmee.isActive && _selectedAyah != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 8,
                child: _buildActionBar(paper, meta, _selectedAyah!),
              ),
          ],
        );
      },
    );
  }

  Widget _buildActionBar(
    MushafPaperTheme paper,
    RiwayahMushafMeta meta,
    RiwayahAyah ayah,
  ) {
    return RiwayahAyahActionBar(
      meta: meta,
      ayah: ayah,
      paper: paper,
      isPlaying: _audio.isPlayingAyah(meta.mushafId, ayah.surah, ayah.number),
      isLoadingAudio: _audio.isLoading &&
          _audio.activeMushafId == meta.mushafId &&
          _audio.activeSurah == ayah.surah &&
          _audio.activeAyahNumber == ayah.number,
      isBookmarked: _bookmarkKeySet.contains('${ayah.surah}:${ayah.number}'),
      repeatLabel: _audio.repeatLabelAr,
      playbackSpeed: _audio.playbackSpeed,
      surahDownloadProgress: _audio.surahDownloadProgress,
      audioError: _audio.errorMessage,
      onToggleAudio: () => unawaited(_audio.playAyah(meta, ayah)),
      onCycleRepeat: _audio.cycleRepeatCount,
      onCycleSpeed: _audio.cyclePlaybackSpeed,
      onDownloadSurahAudio: () =>
          unawaited(_audio.downloadSurahOffline(meta, ayah.surah)),
      onToggleBookmark: () {
        final cb = widget.onToggleBookmark;
        if (cb == null) return;
        unawaited(
          cb(
            QuranBookmark(
              riwayahId: meta.mushafId,
              surahNumber: ayah.surah,
              ayahNumber: ayah.number,
              pageNumber: ayah.pageNumber,
              surahNameAr: QuranSurahMetadata.nameAr(ayah.surah),
              createdAt: DateTime.now(),
            ),
          ),
        );
      },
      onAddNote: () => showMushafNoteEditorSheet(
        context: context,
        surah: ayah.surah,
        ayah: ayah.primaryHafsAyah,
      ),
      onOpenTafsir: () =>
          widget.onOpenAyahSheet(ayah.surah, ayah.primaryHafsAyah, initialTab: 0),
      onOpenIrab: () =>
          widget.onOpenAyahSheet(ayah.surah, ayah.primaryHafsAyah, initialTab: 2),
      onOpenGharib: () => showAyahGharibAndMutashabihatSheet(
        context: context,
        surahNumber: ayah.surah,
        ayahNumber: ayah.primaryHafsAyah,
        onJumpToSimilarAyah: (s, a) => widget.onJumpToLocation(surah: s, ayah: a),
      ),
      onOpenQiraat: () => showMushafQiraatSheet(
        context,
        surahNumber: ayah.surah,
        ayahNumber: ayah.primaryHafsAyah,
        pageNumber: ayah.pageNumber,
        onJumpToAyah: (pg, s, a) =>
            widget.onJumpToLocation(page: pg, surah: s, ayah: a),
      ),
      onClose: () => setState(() => _selectedAyah = null),
    );
  }

  Widget _buildSingleFramedPage(
    MushafPaperTheme paper,
    RiwayahMushafMeta meta,
    int pageNum,
    bool useSvg,
  ) {
    final pageAyahs = _store.getPageAyahs(pageNum);
    final juz = pageAyahs.isNotEmpty ? pageAyahs.first.juz : 1;
    final hizb = pageAyahs.isNotEmpty ? pageAyahs.first.hizb : 0;
    final hasPageBookmark = widget.bookmarks.any(
      (b) => b.riwayahId == meta.mushafId && b.pageNumber == pageNum,
    );

    final activeAudio = (_audio.hasActiveSession &&
            _audio.activeMushafId == meta.mushafId &&
            _audio.activeSurah != null &&
            _audio.activeAyahNumber != null)
        ? (surah: _audio.activeSurah!, ayah: _audio.activeAyahNumber!)
        : null;

    final innerContent = useSvg
        ? MushafRiwayahSvgPageView(
            meta: meta,
            pageNumber: pageNum,
            paper: paper,
            selectedAyah: _selectedAyah,
            activeAudioAyah: activeAudio,
            activeTasmeeAyah: _tasmee.activeCursorAyah,
            bookmarkedKeys: _bookmarkKeySet,
            maskForMemorization: _tasmee.isActive && _tasmee.hideAyahs,
            revealedAyahKeys: _tasmee.revealedAyahKeys,
            stateVersion: _tasmee.stateVersion,
            onTapAyah: _handleSvgAyahTap,
            onZoomStateChanged: (z) {
              if (_isSvgZoomed != z) setState(() => _isSvgZoomed = z);
            },
            onFallbackToText: () =>
                setState(() => _forceTextFallbackForPage = true),
          )
        : RiwayahTextPageCard(
            meta: meta,
            paper: paper,
            pageNum: pageNum,
            selectedAyah: _selectedAyah,
            activeAudioAyah: activeAudio,
            activeTasmeeAyah: _tasmee.activeCursorAyah,
            maskForMemorization: _tasmee.isActive && _tasmee.hideAyahs,
            revealedAyahKeys: _tasmee.revealedAyahKeys,
            activeVisibleWordCount: _tasmee.visibleWordCountInActiveAyah,
            hasBottomOverlay: _selectedAyah != null || _tasmee.isActive,
            onTapAyah: _selectAyah,
            onOpenQuickJump: widget.onOpenQuickJump,
          );

    return MushafUnifiedPageFrame(
      meta: meta,
      paper: paper,
      pageNumber: pageNum,
      juzNumber: juz,
      hizbNumber: hizb,
      hasPageBookmark: hasPageBookmark,
      onOpenQuickJump: widget.onOpenQuickJump,
      onOpenRiwayahPicker: widget.onOpenRiwayahPicker,
      onReturnToHafs: widget.onReturnToHafs,
      child: innerContent,
    );
  }

  Widget _buildPageView(MushafPaperTheme paper, RiwayahMushafMeta meta) {
    final useSvg = meta.hasSvgPages && !_forceTextFallbackForPage;
    final isTwoPage = MediaQuery.sizeOf(context).width >= 840;
    final itemCount = isTwoPage ? ((meta.totalPages + 1) ~/ 2) : meta.totalPages;

    return PageView.builder(
      key: ValueKey('riwayah_pages_${meta.mushafId}_${useSvg ? 'svg' : 'txt'}_${isTwoPage ? '2p' : '1p'}'),
      controller: _localPageController,
      physics: _isSvgZoomed
          ? const NeverScrollableScrollPhysics()
          : const PageScrollPhysics(),
      itemCount: itemCount,
      onPageChanged: (idx) {
        final page = isTwoPage ? (idx * 2 + 1) : (idx + 1);
        _isSvgZoomed = false;
        _forceTextFallbackForPage = false;
        unawaited(QuranStorageService.saveRiwayahLastPage(meta.mushafId, page));
        if (_tasmee.isActive && _tasmee.pageNumber != page) {
          _tasmee.bindPage(
            meta,
            page,
            hideAyahs: _tasmee.hideAyahs,
            mode: _tasmee.reviewMode,
          );
        }
        widget.onPageChanged(page);
      },
      itemBuilder: (context, index) {
        if (!isTwoPage) {
          return _buildSingleFramedPage(paper, meta, index + 1, useSvg);
        }
        final rightPage = index * 2 + 1;
        final leftPage = rightPage + 1;
        return Row(
          children: [
            Expanded(
              child: _buildSingleFramedPage(paper, meta, rightPage, useSvg),
            ),
            if (leftPage <= meta.totalPages)
              Expanded(
                child: _buildSingleFramedPage(paper, meta, leftPage, useSvg),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSurahListView(MushafPaperTheme paper, RiwayahMushafMeta meta) {
    final ayahs = _store.getSurahAyahs(widget.currentSurah);
    return Column(
      children: [
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(6, 2, 6, 4),
            decoration: BoxDecoration(
              color: paper.paperColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: paper.borderColor.withValues(alpha: 0.48),
                width: 1.1,
              ),
            ),
            child: SingleChildScrollView(
              key: ValueKey('riwayah_surah_${meta.mushafId}_${widget.currentSurah}'),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RiwayahSurahHeaderBanner(
                    surahNumber: widget.currentSurah,
                    riwayahAyahCount: ayahs.length,
                    paperTheme: paper,
                    onInfoTap: () => showSurahInfoSheet(context, widget.currentSurah),
                  ),
                  if (ayahs.isNotEmpty &&
                      RiwayahTextPageCard.shouldShowBasmalah(ayahs.first)) ...[
                    SanaaBasmallahBanner(
                      surahNumber: widget.currentSurah,
                      paperTheme: paper,
                    ),
                    const SizedBox(height: 6),
                  ],
                  RiwayahAyahRunText(
                    ayahs: ayahs,
                    fontFamily: meta.fontFamily,
                    fontSize: widget.settings.listFontSize.clamp(20.0, 30.0),
                    lineHeight: 1.88,
                    paper: paper,
                    selectedAyah: _selectedAyah,
                    onTapAyah: _selectAyah,
                    useOrnateFontMarker: meta.fontUrl.contains('-v-3.0'),
                  ),
                ],
              ),
            ),
          ),
        ),
        RiwayahSurahNavStrip(
          currentSurah: widget.currentSurah,
          paper: paper,
          onPrevious: widget.currentSurah > 1
              ? () => widget.onJumpToLocation(surah: widget.currentSurah - 1)
              : null,
          onNext: widget.currentSurah < 114
              ? () => widget.onJumpToLocation(surah: widget.currentSurah + 1)
              : null,
          onOpenQuickJump: widget.onOpenQuickJump,
        ),
      ],
    );
  }
}
