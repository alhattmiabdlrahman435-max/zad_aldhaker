import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../ramadan/models/ramadan_models.dart';
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_review_controller.dart';
import '../services/quran_storage_service.dart';
import '../services/quran_tafsir_service.dart';
import '../services/quran_voice_recitation_service.dart';

/// Holds and coordinates the persistent UI state, navigation controllers,
/// bookmarks, active Khatma sync, and page/ayah highlights for [MushafReaderScreen].
class MushafReaderController extends ChangeNotifier {
  final QuranAudioService audio;
  final QuranVoiceRecitationService voice;
  final QuranReviewController reviewController;

  MushafReaderController({
    required this.audio,
    required this.voice,
    required this.reviewController,
  });

  QuranReaderSettings _settings = const QuranReaderSettings();
  List<QuranBookmark> _bookmarks = const [];
  KhatmaPlan? _activeKhatma;
  bool _isLoading = true;
  bool _chromeVisible = true;

  int _currentPage = 1;
  int _currentSurah = 1;
  int? _selectedSurah;
  int? _selectedAyah;
  int? _selectedWordIndex;
  bool _playerBarOpen = false;

  PageController? _pageController;
  final ItemScrollController surahScrollController = ItemScrollController();
  final ItemPositionsListener surahPositionsListener =
      ItemPositionsListener.create();
  Timer? _saveDebounce;
  bool _disposed = false;

  QuranReaderSettings get settings => _settings;
  List<QuranBookmark> get bookmarks => _bookmarks;
  KhatmaPlan? get activeKhatma => _activeKhatma;
  bool get isLoading => _isLoading;
  bool get chromeVisible => _chromeVisible;

  int get currentPage => _currentPage;
  int get currentSurah => _currentSurah;
  int? get selectedSurah => _selectedSurah;
  int? get selectedAyah => _selectedAyah;
  int? get selectedWordIndex => _selectedWordIndex;
  bool get playerBarOpen => _playerBarOpen;
  PageController? get pageController => _pageController;

  void _notifySafe() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> init({
    int? initialPage,
    int? initialSurah,
    int? highlightSurah,
    int? highlightAyah,
  }) async {
    unawaited(QuranTafsirService.ensureLoaded());
    final results = await Future.wait<dynamic>([
      QuranStorageService.loadSettings(),
      QuranStorageService.loadBookmarks(),
      QuranStorageService.getActiveKhatma(),
    ]);
    final loadedSettings = results[0] as QuranReaderSettings;
    final loadedBookmarks = results[1] as List<QuranBookmark>;
    final loadedKhatma = results[2] as KhatmaPlan?;

    try {
      setMushafEdition(loadedSettings.edition);
    } catch (_) {}

    int startPage = loadedSettings.lastPage;
    int startSurah = loadedSettings.lastSurah;
    int? selSurah;
    int? selAyah;

    if (highlightSurah != null && highlightAyah != null) {
      selSurah = highlightSurah.clamp(1, totalSurahCount);
      selAyah = highlightAyah.clamp(1, getVerseCount(selSurah));
      startSurah = selSurah;
      startPage = (initialPage ?? getPageNumber(selSurah, selAyah)).clamp(
        1,
        totalPagesCount,
      );
    } else if (initialPage != null) {
      startPage = initialPage.clamp(1, totalPagesCount);
      startSurah = firstSurahOnPage(startPage);
    } else if (initialSurah != null) {
      startSurah = initialSurah.clamp(1, totalSurahCount);
      startPage = getPageNumber(startSurah, 1).clamp(1, totalPagesCount);
    }

    if (_disposed) return;
    _pageController?.dispose();
    _pageController = PageController(initialPage: startPage - 1);
    unawaited(audio.applyReaderSettings(loadedSettings));
    voice.setStrictHoldOnMistake(loadedSettings.strictCorrectionHold);
    voice.setSingleAyahGate(
      loadedSettings.reviewMode == QuranReviewMode.testBeforeAudio,
    );
    voice.setTrackingOnlyNoMistakes(
      loadedSettings.reviewMode == QuranReviewMode.voiceFollowOnly,
    );
    unawaited(
      voice.warmUp(highAccuracy: loadedSettings.useHighAccuracyVoiceModel),
    );

    _settings = loadedSettings;
    _bookmarks = loadedBookmarks;
    _activeKhatma = loadedKhatma;
    _currentPage = startPage;
    _currentSurah = startSurah;
    _selectedSurah = selSurah;
    _selectedAyah = selAyah;
    _playerBarOpen = audio.hasActiveSession;
    _isLoading = false;
    _notifySafe();

    if (initialPage != null || initialSurah != null || highlightSurah != null) {
      scheduleSaveLastRead(
        pageNumber: startPage,
        surahNumber: startSurah,
        ayahNumber: selAyah ?? 1,
      );
    }
  }

  int firstSurahOnPage(int page) {
    try {
      final data = getPageData(page.clamp(1, totalPagesCount));
      if (data.isNotEmpty) {
        return (data.first['surah'] as int).clamp(1, totalSurahCount);
      }
    } catch (_) {}
    return 1;
  }

  int firstAyahOnPage(int page) {
    try {
      final data = getPageData(page.clamp(1, totalPagesCount));
      if (data.isNotEmpty) {
        return (data.first['start'] as int?) ?? 1;
      }
    } catch (_) {}
    return 1;
  }

  void setChromeVisible(bool visible) {
    if (_chromeVisible == visible) return;
    _chromeVisible = visible;
    _notifySafe();
  }

  void setPlayerBarOpen(bool open) {
    if (_playerBarOpen == open) return;
    _playerBarOpen = open;
    _notifySafe();
  }

  void setBookmarks(List<QuranBookmark> updated) {
    _bookmarks = updated;
    _notifySafe();
  }

  void selectAyah(int surah, int ayah, {int? wordIndex}) {
    _selectedSurah = surah;
    _selectedAyah = ayah;
    _selectedWordIndex = wordIndex;
    _notifySafe();
  }

  void clearSelection() {
    _selectedSurah = null;
    _selectedAyah = null;
    _selectedWordIndex = null;
    _notifySafe();
  }

  void setCurrentLocation({required int page, required int surah}) {
    _currentPage = page;
    _currentSurah = surah;
    _notifySafe();
  }

  void scheduleSaveLastRead({
    required int pageNumber,
    required int surahNumber,
    int ayahNumber = 1,
  }) {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 500), () {
      QuranStorageService.updateLastRead(
        pageNumber: pageNumber,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      );
    });
  }

  void onPageChanged(int pageNumber) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    final firstSurah = firstSurahOnPage(clamped);
    final firstAyah = firstAyahOnPage(clamped);
    if (_disposed) return;

    _currentPage = clamped;
    _currentSurah = firstSurah;
    if (_selectedSurah != null &&
        _selectedAyah != null &&
        getPageNumber(_selectedSurah!, _selectedAyah!) != clamped) {
      _selectedSurah = null;
      _selectedAyah = null;
      _selectedWordIndex = null;
    }
    _notifySafe();

    if (voice.isActive &&
        _settings.reviewMode == QuranReviewMode.revealWithUserVoice) {
      final prog = reviewController.pageProgress(clamped);
      voice.bindToPage(
        clamped,
        startAyahIdx: prog.revealed,
        isTajweed: _settings.isTajweed,
      );
    }
    scheduleSaveLastRead(
      pageNumber: clamped,
      surahNumber: firstSurah,
      ayahNumber: firstAyah,
    );
  }

  void onSurahListScrolled() {
    if (_settings.readingMode != QuranReadingMode.surahList) return;
    final positions = surahPositionsListener.itemPositions.value;
    if (positions.isEmpty) return;
    final visible = positions.where((p) => p.itemTrailingEdge > 0).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    if (visible.isEmpty) return;

    final firstIndex = visible.first.index;
    final ayahNum = (firstIndex <= 0 ? 1 : firstIndex).clamp(
      1,
      getVerseCount(_currentSurah),
    );
    final computedPage = getPageNumber(
      _currentSurah,
      ayahNum,
    ).clamp(1, totalPagesCount);
    if (computedPage != _currentPage && !_disposed) {
      _currentPage = computedPage;
      _notifySafe();
      scheduleSaveLastRead(
        pageNumber: computedPage,
        surahNumber: _currentSurah,
        ayahNumber: ayahNum,
      );
    }
  }

  void jumpToLocation({
    int? page,
    int? surah,
    int? ayah,
    bool switchToMushafPage = false,
  }) {
    final targetSurah = (surah ?? firstSurahOnPage(page ?? _currentPage)).clamp(
      1,
      totalSurahCount,
    );
    final int? targetAyah = ayah?.clamp(1, getVerseCount(targetSurah));
    final targetPage = (page ?? getPageNumber(targetSurah, targetAyah ?? 1))
        .clamp(1, totalPagesCount);

    _currentPage = targetPage;
    _currentSurah = targetSurah;
    if (targetAyah != null) {
      _selectedSurah = targetSurah;
      _selectedAyah = targetAyah;
      _selectedWordIndex = null;
    }
    if (switchToMushafPage &&
        _settings.readingMode != QuranReadingMode.mushafPage) {
      _settings = _settings.copyWith(readingMode: QuranReadingMode.mushafPage);
    }
    _notifySafe();

    if (switchToMushafPage) {
      QuranStorageService.saveSettings(_settings);
    }

    if (_settings.readingMode == QuranReadingMode.mushafPage ||
        switchToMushafPage) {
      if (_pageController != null && _pageController!.hasClients) {
        _pageController!.jumpToPage(targetPage - 1);
      } else {
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetPage - 1);
        _notifySafe();
      }
    } else if (targetAyah != null && surahScrollController.isAttached) {
      surahScrollController.jumpTo(index: targetAyah);
    }

    scheduleSaveLastRead(
      pageNumber: targetPage,
      surahNumber: targetSurah,
      ayahNumber: targetAyah ?? 1,
    );
  }

  Future<void> updateSettings(
    QuranReaderSettings next, {
    VoidCallback? onCancelTestTimers,
  }) async {
    final editionChanged = next.edition != _settings.edition;
    final enteringReview =
        next.reviewMode.isEnabled && !_settings.reviewMode.isEnabled;
    int newPage = _currentPage;

    if (editionChanged) {
      final anchorSurah = _selectedSurah ?? _currentSurah;
      final anchorAyah = _selectedAyah ?? firstAyahOnPage(_currentPage);
      try {
        setMushafEdition(next.edition);
      } catch (_) {}
      newPage = getPageNumber(
        anchorSurah,
        anchorAyah,
      ).clamp(1, totalPagesCount);
      _pageController?.dispose();
      _pageController = PageController(initialPage: newPage - 1);
    }

    if (enteringReview) {
      reviewController.resetPage(newPage);
    }
    if (!next.reviewMode.usesVoiceMic) {
      onCancelTestTimers?.call();
      if (voice.isActive) {
        unawaited(voice.stopListening());
      }
    }
    voice.setSingleAyahGate(
      next.reviewMode == QuranReviewMode.testBeforeAudio,
    );
    voice.setTrackingOnlyNoMistakes(
      next.reviewMode == QuranReviewMode.voiceFollowOnly,
    );

    final updated = next.copyWith(lastPage: newPage, lastSurah: _currentSurah);
    _settings = updated;
    _currentPage = newPage;
    _notifySafe();
    unawaited(audio.applyReaderSettings(updated));
    await QuranStorageService.saveSettings(updated);
  }

  Future<void> toggleBookmark(QuranBookmark bookmark) async {
    final updated = await QuranStorageService.toggleBookmark(bookmark);
    if (_disposed) return;
    _bookmarks = updated;
    _notifySafe();
  }

  Future<String?> syncActiveKhatma([int? page]) async {
    final targetPage = (page ?? _currentPage).clamp(1, totalPagesCount);
    final message = await QuranStorageService.syncPageToActiveKhatma(targetPage);
    final refreshedKhatma = await QuranStorageService.getActiveKhatma();
    if (_disposed) return message;
    _activeKhatma = refreshedKhatma;
    _notifySafe();
    return message;
  }

  List<HighlightVerse> buildHighlights() {
    final paper = _settings.paperTheme;
    final list = <HighlightVerse>[];
    final audioSurah = audio.activeSurah;
    final audioAyah = audio.activeAyah;

    for (final bm in _bookmarks.where((b) => b.riwayahId == 0)) {
      final isSelected =
          bm.surahNumber == _selectedSurah && bm.ayahNumber == _selectedAyah;
      final isAudioActive =
          bm.surahNumber == audioSurah && bm.ayahNumber == audioAyah;
      if (!isSelected && !isAudioActive) {
        list.add(
          HighlightVerse(
            surah: bm.surahNumber,
            verseNumber: bm.ayahNumber,
            page: bm.pageNumber,
            color: AppColors.accent,
          ),
        );
      }
    }

    if (_selectedSurah != null &&
        _selectedAyah != null &&
        !(_selectedSurah == audioSurah && _selectedAyah == audioAyah)) {
      final s = _selectedSurah!.clamp(1, totalSurahCount);
      final a = _selectedAyah!.clamp(1, getVerseCount(s));
      list.add(
        HighlightVerse(
          surah: s,
          verseNumber: a,
          page: getPageNumber(s, a),
          color: paper.highlightColor,
        ),
      );
    }

    if (audioSurah != null && audioAyah != null && audio.hasActiveSession) {
      final s = audioSurah.clamp(1, totalSurahCount);
      final a = audioAyah.clamp(1, getVerseCount(s));
      list.add(
        HighlightVerse(
          surah: s,
          verseNumber: a,
          page: getPageNumber(s, a),
          color: audio.isWaitingTestDelay
              ? AppColors.accent
              : AppColors.primary,
        ),
      );
    } else if (_settings.reviewMode.isEnabled &&
        reviewController.cursorSurah != null &&
        reviewController.cursorAyah != null) {
      final s = reviewController.cursorSurah!.clamp(1, totalSurahCount);
      final a = reviewController.cursorAyah!.clamp(1, getVerseCount(s));
      list.add(
        HighlightVerse(
          surah: s,
          verseNumber: a,
          page: getPageNumber(s, a),
          color: AppColors.primary.withValues(alpha: 0.45),
        ),
      );
    }

    return list;
  }

  @override
  void dispose() {
    _disposed = true;
    _saveDebounce?.cancel();
    _pageController?.dispose();
    super.dispose();
  }
}
