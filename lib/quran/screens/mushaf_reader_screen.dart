import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../main.dart' show appHapticsNotifier;
import '../../ramadan/models/ramadan_models.dart';
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_review_controller.dart';
import '../services/quran_storage_service.dart';
import '../services/quran_tafsir_service.dart';
import '../services/quran_voice_recitation_service.dart';
import '../widgets/quran_audio_player_bar.dart';
import '../widgets/sanaa_mushaf_chrome.dart';

/// Complete offline 604-page Madinah Mushaf reader with two-page tablet spread,
/// Surah scrollable view, color-coded Tajweed, offline Tafsir Al-Muyassar,
/// normalized Arabic search, bookmarks, 4 paper themes, and Khatma progress sync.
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

  final QuranAudioService _audio = QuranAudioService.instance;
  final QuranVoiceRecitationService _voice =
      QuranVoiceRecitationService.instance;
  final QuranReviewController _reviewController = QuranReviewController();

  PageController? _pageController;
  final ItemScrollController _surahScrollController = ItemScrollController();
  final ItemPositionsListener _surahPositionsListener =
      ItemPositionsListener.create();
  Timer? _saveDebounce;
  Timer? _voiceAutoTurnTimer;
  Timer? _testAyahAudioTriggerTimer;
  String? _lastAutoPlayedTestAyahKey;

  @override
  void initState() {
    super.initState();
    _surahPositionsListener.itemPositions.addListener(_onSurahListScrolled);
    _audio.addListener(_onAudioSessionVisibilityChanged);
    _audio.onActiveAyahChanged = _handleActiveAudioAyahChanged;
    _voice.onWordRecited = _handleUserVoiceWordRecited;
    _voice.onMistake = _handleUserVoiceMistake;
    _voice.onMistakeResolved = _handleUserVoiceMistakeResolved;
    _voice.onCursorMoved = _handleUserVoiceCursorMoved;
    _initReader();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _voiceAutoTurnTimer?.cancel();
    _testAyahAudioTriggerTimer?.cancel();
    _surahPositionsListener.itemPositions.removeListener(_onSurahListScrolled);
    _audio.removeListener(_onAudioSessionVisibilityChanged);
    if (_audio.onActiveAyahChanged == _handleActiveAudioAyahChanged) {
      _audio.onActiveAyahChanged = null;
    }
    if (_voice.onWordRecited == _handleUserVoiceWordRecited) {
      _voice.onWordRecited = null;
    }
    if (_voice.onMistake == _handleUserVoiceMistake) {
      _voice.onMistake = null;
    }
    if (_voice.onMistakeResolved == _handleUserVoiceMistakeResolved) {
      _voice.onMistakeResolved = null;
    }
    if (_voice.onCursorMoved == _handleUserVoiceCursorMoved) {
      _voice.onCursorMoved = null;
    }
    unawaited(_voice.stopListening());
    _reviewController.dispose();
    _pageController?.dispose();
    super.dispose();
  }

  void _handleUserVoiceWordRecited(
    int surah,
    int ayah,
    int revealedWordsCount,
    int totalWordsInAyah,
    bool isLastOnPage,
  ) {
    if (!mounted) return;
    _reviewController.revealWordsProgress(
      surah,
      ayah,
      revealedWordsCount: revealedWordsCount,
      totalWordsInAyah: totalWordsInAyah,
      alsoRevealPrecedingOnPage: true,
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
          _reviewController.currentMistake != null) {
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
      _voiceAutoTurnTimer?.cancel();
      _voiceAutoTurnTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted || !_voice.isActive) return;
        _reviewController.resetPage(nextPage);
        _jumpToLocation(page: nextPage);
        _voice.bindToPage(
          nextPage,
          startAyahIdx: 0,
          isTajweed: _settings.isTajweed,
        );
      });
    }
  }

  Future<void> _playCompletedTestAyahAndPrepareNext(
    int surah,
    int ayah,
    int totalWordsInAyah,
    bool isLastOnPage,
  ) async {
    if (!mounted || _settings.reviewMode != QuranReviewMode.testBeforeAudio) {
      return;
    }
    if (_settings.strictCorrectionHold &&
        _reviewController.currentMistake != null) {
      return;
    }
    final completedKey = '$surah:$ayah';
    if (_lastAutoPlayedTestAyahKey == completedKey) return;
    if (!_reviewController.isAyahRevealed(surah, ayah) &&
        _reviewController.revealedWordCount(surah, ayah) < totalWordsInAyah) {
      return;
    }

    _lastAutoPlayedTestAyahKey = completedKey;
    await _voice.stopListening();
    if (!mounted || _settings.reviewMode != QuranReviewMode.testBeforeAudio) {
      return;
    }

    await _audio.playSingleAyah(
      surah: surah,
      ayah: ayah,
      isTajweed: _settings.isTajweed,
      onCompleted: () => _onCompletedTestAyahAudio(surah, ayah, isLastOnPage),
    );
  }

  void _onCompletedTestAyahAudio(int surah, int ayah, bool isLastOnPage) {
    if (!mounted || _settings.reviewMode != QuranReviewMode.testBeforeAudio) {
      return;
    }
    if (isLastOnPage) {
      if (_settings.autoTurnPage &&
          _settings.readingMode == QuranReadingMode.mushafPage &&
          _currentPage < totalPagesCount) {
        final nextPage = _currentPage + 1;
        _lastAutoPlayedTestAyahKey = null;
        _reviewController.resetPage(nextPage);
        _jumpToLocation(page: nextPage);
        unawaited(
          _voice.startListening(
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
    _reviewController.setCursor(nextPair.$1, nextPair.$2, 0);
    unawaited(
      _voice.startListening(
        pageNumber: _currentPage,
        startAyahIdx: nextIdx,
        isTajweed: _settings.isTajweed,
      ),
    );
  }

  void _handleUserVoiceMistake(QuranRecitationMistake mistake) {
    if (!mounted) return;
    if (_settings.reviewMode == QuranReviewMode.voiceFollowOnly) return;
    if (appHapticsNotifier.value) {
      unawaited(_voice.triggerErrorVibration());
    }
    _reviewController.reportMistake(
      mistake,
      rollBackProgress: _settings.strictCorrectionHold,
    );
  }

  void _handleUserVoiceMistakeResolved(int surah, int ayah, int wordIndex) {
    if (!mounted) return;
    _reviewController.clearMistakeAt(surah, ayah, wordIndex, notify: false);
  }

  void _handleUserVoiceCursorMoved(int surah, int ayah, int wordIndex) {
    if (!mounted) return;
    _reviewController.setCursor(surah, ayah, wordIndex);
  }

  void _onAudioSessionVisibilityChanged() {
    if (!mounted) return;
    if (_audio.hasActiveSession &&
        !_audio.isSingleAyahTestMode &&
        !_playerBarOpen) {
      setState(() {
        _playerBarOpen = true;
      });
    }
  }

  void _handleActiveAudioAyahChanged(int surah, int ayah) {
    if (!mounted) return;
    _reviewController.revealAyah(surah, ayah);

    final targetPage = getPageNumber(surah, ayah).clamp(1, totalPagesCount);
    if (_settings.autoTurnPage) {
      if (_settings.readingMode == QuranReadingMode.mushafPage) {
        if (targetPage != _currentPage) {
          setState(() {
            _currentPage = targetPage;
            _currentSurah = surah;
          });
          if (_pageController != null && _pageController!.hasClients) {
            _pageController!.animateToPage(
              targetPage - 1,
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeInOutCubic,
            );
          }
        }
      } else {
        if (surah != _currentSurah) {
          setState(() {
            _currentSurah = surah;
            _currentPage = targetPage;
          });
        }
        if (_surahScrollController.isAttached) {
          _surahScrollController.scrollTo(
            index: ayah,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: 0.18,
          );
        }
      }
    }
  }

  Future<void> _initReader() async {
    unawaited(QuranTafsirService.ensureLoaded());
    final results = await Future.wait<dynamic>([
      QuranStorageService.loadSettings(),
      QuranStorageService.loadBookmarks(),
      QuranStorageService.getActiveKhatma(),
    ]);
    final settings = results[0] as QuranReaderSettings;
    final bookmarks = results[1] as List<QuranBookmark>;
    final khatma = results[2] as KhatmaPlan?;

    try {
      setMushafEdition(settings.edition);
    } catch (_) {}

    int startPage = settings.lastPage;
    int startSurah = settings.lastSurah;
    int? selSurah;
    int? selAyah;

    if (widget.highlightSurah != null && widget.highlightAyah != null) {
      selSurah = widget.highlightSurah!.clamp(1, totalSurahCount);
      selAyah = widget.highlightAyah!.clamp(1, getVerseCount(selSurah));
      startSurah = selSurah;
      startPage =
          (widget.initialPage ?? getPageNumber(selSurah, selAyah))
              .clamp(1, totalPagesCount);
    } else if (widget.initialPage != null) {
      startPage = widget.initialPage!.clamp(1, totalPagesCount);
      startSurah = _firstSurahOnPage(startPage);
    } else if (widget.initialSurah != null) {
      startSurah = widget.initialSurah!.clamp(1, totalSurahCount);
      startPage = getPageNumber(startSurah, 1).clamp(1, totalPagesCount);
    }

    if (!mounted) return;
    _pageController?.dispose();
    _pageController = PageController(initialPage: startPage - 1);
    unawaited(_audio.applyReaderSettings(settings));
    _voice.setStrictHoldOnMistake(settings.strictCorrectionHold);
    _voice.setSingleAyahGate(
      settings.reviewMode == QuranReviewMode.testBeforeAudio,
    );
    _voice.setTrackingOnlyNoMistakes(
      settings.reviewMode == QuranReviewMode.voiceFollowOnly,
    );
    unawaited(_voice.warmUp(highAccuracy: settings.useHighAccuracyVoiceModel));

    setState(() {
      _settings = settings;
      _bookmarks = bookmarks;
      _activeKhatma = khatma;
      _currentPage = startPage;
      _currentSurah = startSurah;
      _selectedSurah = selSurah;
      _selectedAyah = selAyah;
      _playerBarOpen = _audio.hasActiveSession;
      _isLoading = false;
    });

    if (widget.initialPage != null ||
        widget.initialSurah != null ||
        widget.highlightSurah != null) {
      _scheduleSaveLastRead(
        pageNumber: startPage,
        surahNumber: startSurah,
        ayahNumber: selAyah ?? 1,
      );
    }
  }

  int _firstSurahOnPage(int page) {
    try {
      final data = getPageData(page.clamp(1, totalPagesCount));
      if (data.isNotEmpty) {
        return (data.first['surah'] as int).clamp(1, totalSurahCount);
      }
    } catch (_) {}
    return 1;
  }

  int _firstAyahOnPage(int page) {
    try {
      final data = getPageData(page.clamp(1, totalPagesCount));
      if (data.isNotEmpty) {
        return (data.first['start'] as int?) ?? 1;
      }
    } catch (_) {}
    return 1;
  }

  void _hapticLight() {
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
  }

  void _hapticMedium() {
    if (appHapticsNotifier.value) {
      HapticFeedback.mediumImpact();
    }
  }

  void _scheduleSaveLastRead({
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

  void _onPageChanged(int pageNumber) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    final firstSurah = _firstSurahOnPage(clamped);
    final firstAyah = _firstAyahOnPage(clamped);
    if (!mounted) return;
    setState(() {
      _currentPage = clamped;
      _currentSurah = firstSurah;
    });
    if (_voice.isActive &&
        _settings.reviewMode == QuranReviewMode.revealWithUserVoice) {
      final prog = _reviewController.pageProgress(clamped);
      _voice.bindToPage(
        clamped,
        startAyahIdx: prog.revealed,
        isTajweed: _settings.isTajweed,
      );
    }
    _scheduleSaveLastRead(
      pageNumber: clamped,
      surahNumber: firstSurah,
      ayahNumber: firstAyah,
    );
  }

  void _onSurahListScrolled() {
    if (_settings.readingMode != QuranReadingMode.surahList) return;
    final positions = _surahPositionsListener.itemPositions.value;
    if (positions.isEmpty) return;
    final visible = positions
        .where((p) => p.itemTrailingEdge > 0)
        .toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    if (visible.isEmpty) return;

    final firstIndex = visible.first.index;
    final ayahNum = (firstIndex <= 0 ? 1 : firstIndex)
        .clamp(1, getVerseCount(_currentSurah));
    final computedPage =
        getPageNumber(_currentSurah, ayahNum).clamp(1, totalPagesCount);
    if (computedPage != _currentPage && mounted) {
      setState(() {
        _currentPage = computedPage;
      });
      _scheduleSaveLastRead(
        pageNumber: computedPage,
        surahNumber: _currentSurah,
        ayahNumber: ayahNum,
      );
    }
  }

  void _jumpToLocation({
    int? page,
    int? surah,
    int? ayah,
    bool switchToMushafPage = false,
  }) {
    final targetSurah = (surah ?? _firstSurahOnPage(page ?? _currentPage))
        .clamp(1, totalSurahCount);
    final int? targetAyah = ayah?.clamp(1, getVerseCount(targetSurah));
    final targetPage =
        (page ?? getPageNumber(targetSurah, targetAyah ?? 1))
            .clamp(1, totalPagesCount);

    setState(() {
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
    });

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
      }
    } else if (targetAyah != null && _surahScrollController.isAttached) {
      _surahScrollController.jumpTo(index: targetAyah);
    }

    _scheduleSaveLastRead(
      pageNumber: targetPage,
      surahNumber: targetSurah,
      ayahNumber: targetAyah ?? 1,
    );
  }

  Future<void> _updateSettings(QuranReaderSettings next) async {
    final editionChanged = next.edition != _settings.edition;
    final enteringReview =
        next.reviewMode.isEnabled && !_settings.reviewMode.isEnabled;
    int newPage = _currentPage;

    if (editionChanged) {
      final anchorSurah = _selectedSurah ?? _currentSurah;
      final anchorAyah = _selectedAyah ?? _firstAyahOnPage(_currentPage);
      try {
        setMushafEdition(next.edition);
      } catch (_) {}
      newPage = getPageNumber(anchorSurah, anchorAyah).clamp(1, totalPagesCount);
      _pageController?.dispose();
      _pageController = PageController(initialPage: newPage - 1);
    }

    if (enteringReview) {
      _reviewController.resetPage(newPage);
    }
    if (!next.reviewMode.usesVoiceMic) {
      _testAyahAudioTriggerTimer?.cancel();
      _lastAutoPlayedTestAyahKey = null;
      if (_voice.isActive) {
        unawaited(_voice.stopListening());
      }
    }
    _voice.setSingleAyahGate(
      next.reviewMode == QuranReviewMode.testBeforeAudio,
    );
    _voice.setTrackingOnlyNoMistakes(
      next.reviewMode == QuranReviewMode.voiceFollowOnly,
    );

    final updated = next.copyWith(lastPage: newPage, lastSurah: _currentSurah);
    setState(() {
      _settings = updated;
      _currentPage = newPage;
    });
    unawaited(_audio.applyReaderSettings(updated));
    await QuranStorageService.saveSettings(updated);
  }

  Future<void> _playFromAyah(
    int surah,
    int ayah, {
    QuranAyahRange? customRange,
  }) async {
    _hapticLight();
    setState(() {
      _playerBarOpen = true;
    });
    await _audio.playFromAyah(
      surah: surah,
      ayah: ayah,
      currentPage: _currentPage,
      isTajweed: _settings.isTajweed,
      customRange: customRange,
    );
  }

  Future<void> _startPageReviewWithVoice([
    QuranReviewMode targetMode = QuranReviewMode.revealWithUserVoice,
  ]) async {
    _hapticMedium();
    _testAyahAudioTriggerTimer?.cancel();
    _lastAutoPlayedTestAyahKey = null;
    if (_audio.hasActiveSession) {
      await _audio.stop();
    }
    _reviewController.resetPage(_currentPage);
    if (_settings.reviewMode != targetMode) {
      await _updateSettings(_settings.copyWith(reviewMode: targetMode));
    }
    _voice.setSingleAyahGate(targetMode == QuranReviewMode.testBeforeAudio);
    _voice.setTrackingOnlyNoMistakes(
      targetMode == QuranReviewMode.voiceFollowOnly,
    );
    await _voice.startListening(
      pageNumber: _currentPage,
      startAyahIdx: 0,
      isTajweed: _settings.isTajweed,
    );
  }

  Future<void> _toggleVoiceRecitation() async {
    _hapticLight();
    _testAyahAudioTriggerTimer?.cancel();
    if (_voice.isActive ||
        (_settings.reviewMode == QuranReviewMode.testBeforeAudio &&
            _audio.hasActiveSession)) {
      await _voice.stopListening();
      if (_audio.hasActiveSession) {
        await _audio.stop();
      }
      return;
    }
    if (_audio.hasActiveSession) {
      await _audio.stop();
    }
    _voice.setSingleAyahGate(
      _settings.reviewMode == QuranReviewMode.testBeforeAudio,
    );
    _voice.setTrackingOnlyNoMistakes(
      _settings.reviewMode == QuranReviewMode.voiceFollowOnly,
    );
    final prog = _reviewController.pageProgress(_currentPage);
    await _voice.startListening(
      pageNumber: _currentPage,
      startAyahIdx: prog.revealed,
      isTajweed: _settings.isTajweed,
    );
  }

  void _startPageReviewWithAudio() {
    if (_voice.isActive) {
      unawaited(_voice.stopListening());
    }
    _reviewController.resetPage(_currentPage);
    if (!_settings.reviewMode.isEnabled ||
        _settings.reviewMode == QuranReviewMode.tapToReveal ||
        _settings.reviewMode.usesVoiceMic) {
      _updateSettings(
        _settings.copyWith(reviewMode: QuranReviewMode.revealWithAudio),
      );
    }
    final firstSurah = _firstSurahOnPage(_currentPage);
    final firstAyah = _firstAyahOnPage(_currentPage);
    unawaited(_playFromAyah(firstSurah, firstAyah));
  }

  void _openAudioSettingsModal() {
    final startSurah =
        _audio.activeSurah ?? _selectedSurah ?? _firstSurahOnPage(_currentPage);
    final startAyah =
        _audio.activeAyah ?? _selectedAyah ?? _firstAyahOnPage(_currentPage);
    showQuranAudioSettingsSheet(
      context: context,
      settings: _settings,
      currentSurah: startSurah,
      currentPage: _currentPage,
      currentAyah: startAyah,
      onUpdateSettings: _updateSettings,
      onStartPlayback: (customRange) {
        final s = customRange?.startSurah ?? startSurah;
        final a = customRange?.startAyah ?? startAyah;
        unawaited(_playFromAyah(s, a, customRange: customRange));
      },
    );
  }

  void _openReviewModeModal() {
    showQuranReviewModeSheet(
      context: context,
      settings: _settings,
      onSelectMode: (mode) {
        _updateSettings(_settings.copyWith(reviewMode: mode));
        if (mode.usesVoiceMic) {
          unawaited(_startPageReviewWithVoice(mode));
        }
      },
      onSelectHighAccuracyModel: (useFull) {
        _updateSettings(
          _settings.copyWith(useHighAccuracyVoiceModel: useFull),
        );
        unawaited(_voice.setHighAccuracyModel(useFull));
      },
      onSelectStrictHold: (strict) {
        _updateSettings(
          _settings.copyWith(strictCorrectionHold: strict),
        );
        _voice.setStrictHoldOnMistake(strict);
      },
      onResetAndStartVoice: () => unawaited(
        _startPageReviewWithVoice(
          _settings.reviewMode.usesVoiceMic
              ? _settings.reviewMode
              : QuranReviewMode.revealWithUserVoice,
        ),
      ),
      onResetAndStartAudio: _startPageReviewWithAudio,
    );
  }

  Future<void> _toggleBookmark(QuranBookmark bookmark) async {
    _hapticLight();
    final updated = await QuranStorageService.toggleBookmark(bookmark);
    if (!mounted) return;
    setState(() {
      _bookmarks = updated;
    });
  }

  Future<void> _syncActiveKhatma([int? page]) async {
    final targetPage = (page ?? _currentPage).clamp(1, totalPagesCount);
    final message = await QuranStorageService.syncPageToActiveKhatma(targetPage);
    final refreshedKhatma = await QuranStorageService.getActiveKhatma();
    if (!mounted) return;
    setState(() {
      _activeKhatma = refreshedKhatma;
    });
    if (message != null) {
      _hapticMedium();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openAyahSheet(int surah, int ayah) {
    _hapticMedium();
    setState(() {
      _selectedSurah = surah;
      _selectedAyah = ayah;
      _selectedWordIndex = null;
    });

    final key = '$surah:$ayah';
    final isBookmarked = _bookmarks.any((b) => b.key == key);

    showAyahDetailsSheet(
      context: context,
      surahNumber: surah,
      ayahNumber: ayah,
      isBookmarked: isBookmarked,
      initialShowTranslation: _settings.showTranslationInSheet,
      onShowTranslationChanged: (show) {
        _updateSettings(_settings.copyWith(showTranslationInSheet: show));
      },
      onToggleBookmark: _toggleBookmark,
      onSyncKhatma: _activeKhatma != null ? _syncActiveKhatma : null,
      onPlayAyah: () => _playFromAyah(surah, ayah),
    );
  }

  void _handleWordTap(int surah, int ayah, int wordIndex, String wordText) {
    if (_settings.reviewMode.isEnabled) {
      final hasMistake =
          _reviewController.getMistakeAt(surah, ayah, wordIndex) != null;
      if (hasMistake) {
        _hapticLight();
        unawaited(
          _audio.playWord(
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
        final isHoldingOnThis =
            _reviewController.currentMistake?.surah == surah &&
            _reviewController.currentMistake?.ayah == ayah &&
            _reviewController.currentMistake?.wordIndex == wordIndex;
        _reviewController.clearMistakeAt(surah, ayah, wordIndex);
        if (isHoldingOnThis ||
            !_reviewController.isWordRevealed(surah, ayah, wordIndex)) {
          final nextRevealed = wordIndex + 1;
          _reviewController.revealWordsProgress(
            surah,
            ayah,
            revealedWordsCount: nextRevealed,
            totalWordsInAyah: totalWords,
            bypassMistakeHold: true,
          );
          _voice.syncCursorToAyah(
            surah,
            ayah,
            wordIdx: nextRevealed >= totalWords ? 0 : nextRevealed,
          );
        }
        return;
      }

      if (!_reviewController.isWordRevealed(surah, ayah, wordIndex)) {
        _hapticMedium();
        final totalWords = QuranWordTokenHelper.getRenderedWordChunks(
          surah,
          ayah,
          isTajweed: _settings.isTajweed,
        ).length;
        if (_settings.reviewMode.usesVoiceMic) {
          _reviewController.revealWordsProgress(
            surah,
            ayah,
            revealedWordsCount: wordIndex + 1,
            totalWordsInAyah: totalWords,
            bypassMistakeHold: true,
          );
          _voice.syncCursorToAyah(
            surah,
            ayah,
            wordIdx: (wordIndex + 1 >= totalWords) ? 0 : wordIndex + 1,
          );
        } else {
          _reviewController.revealAyah(surah, ayah);
        }
        return;
      }
    }

    _hapticLight();
    setState(() {
      _selectedSurah = surah;
      _selectedAyah = ayah;
      _selectedWordIndex = wordIndex;
    });

    if (_settings.playWordOnTap) {
      unawaited(
        _audio.playWord(
          surah: surah,
          ayah: ayah,
          wordIndex: wordIndex,
          isTajweed: _settings.isTajweed,
        ),
      );
    }

    if (_settings.isTajweed) {
      showWordTajweedSheet(
        context: context,
        surahNumber: surah,
        ayahNumber: ayah,
        wordIndex: wordIndex,
        wordText: wordText,
        isTajweed: _settings.isTajweed,
        onPlayAyah: () => _playFromAyah(surah, ayah),
        onOpenFullAyahSheet: () => _openAyahSheet(surah, ayah),
      );
    }
  }

  List<HighlightVerse> _buildHighlights() {
    final paper = _settings.paperTheme;
    final list = <HighlightVerse>[];
    final audioSurah = _audio.activeSurah;
    final audioAyah = _audio.activeAyah;

    for (final bm in _bookmarks) {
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

    if (audioSurah != null && audioAyah != null && _audio.hasActiveSession) {
      final s = audioSurah.clamp(1, totalSurahCount);
      final a = audioAyah.clamp(1, getVerseCount(s));
      list.add(
        HighlightVerse(
          surah: s,
          verseNumber: a,
          page: getPageNumber(s, a),
          color: _audio.isWaitingTestDelay
              ? AppColors.accent
              : AppColors.primary,
        ),
      );
    } else if (_settings.reviewMode.isEnabled &&
        _reviewController.cursorSurah != null &&
        _reviewController.cursorAyah != null) {
      final s = _reviewController.cursorSurah!.clamp(1, totalSurahCount);
      final a = _reviewController.cursorAyah!.clamp(1, getVerseCount(s));
      list.add(
        HighlightVerse(
          surah: s,
          verseNumber: a,
          page: getPageNumber(s, a),
          color: AppColors.accent,
        ),
      );
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final paper = _settings.paperTheme;

    if (_isLoading || _pageController == null) {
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

    final highlights = _buildHighlights();

    final highlightStyle = AyahHighlightStyle(
      opacity: paper.isDark ? 0.28 : 0.24,
      borderRadius: const BorderRadius.all(Radius.circular(6)),
    );

    final surahNameAr = QuranSurahMetadata.nameAr(_currentSurah);
    final juzNum = getCurrentJuzNumberForPage(_currentPage);
    final fallbackAyah = _selectedAyah ?? _firstAyahOnPage(_currentPage);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: paper.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: paper.paperColor,
          body: SafeArea(
            child: Column(
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  child: _chromeVisible
                      ? _buildTopBar(paper, surahNameAr, juzNum)
                      : _buildMinimalPeekBar(paper, surahNameAr),
                ),
                if (_settings.reviewMode.isEnabled)
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      _reviewController.bannerNotifier,
                      _voice,
                    ]),
                    builder: (context, _) {
                      return QuranReviewModeBanner(
                        paper: paper,
                        settings: _settings,
                        reviewController: _reviewController,
                        currentPage: _currentPage,
                        onStartAudioReview: _startPageReviewWithAudio,
                        onToggleVoiceRecitation: () =>
                            unawaited(_toggleVoiceRecitation()),
                        onOpenReviewSheet: _openReviewModeModal,
                        onExitReviewMode: () {
                          unawaited(_voice.stopListening());
                          _updateSettings(
                            _settings.copyWith(reviewMode: QuranReviewMode.off),
                          );
                        },
                      );
                    },
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      ListenableBuilder(
                        listenable: Listenable.merge([_reviewController, _audio]),
                        builder: (context, _) {
                          final wordHighlights =
                              _reviewController.buildWordHighlights(
                            settings: _settings,
                            paper: paper,
                            currentPage: _currentPage,
                            currentSurah: _currentSurah,
                            activeAudioSurah:
                                _audio.hasActiveSession ? _audio.activeSurah : null,
                            activeAudioAyah:
                                _audio.hasActiveSession ? _audio.activeAyah : null,
                            activeAudioWordIndex: _audio.hasActiveSession
                                ? _audio.activeWordIndex
                                : null,
                            speakingWord: _audio.speakingWord,
                            selectedSurah: _selectedSurah,
                            selectedAyah: _selectedAyah,
                            selectedWordIndex: _selectedWordIndex,
                          );
                          if (_settings.readingMode ==
                              QuranReadingMode.mushafPage) {
                            return _buildMushafPageView(
                              paper: paper,
                              highlights: highlights,
                              wordHighlights: wordHighlights,
                              highlightStyle: highlightStyle,
                            );
                          }
                          return _buildSurahListView(
                            paper: paper,
                            highlights: highlights,
                            wordHighlights: wordHighlights,
                            highlightStyle: highlightStyle,
                          );
                        },
                      ),
                      if (_selectedSurah != null && _selectedAyah != null)
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 10,
                          child: _buildSelectedAyahPill(paper),
                        ),
                    ],
                  ),
                ),
                if (_playerBarOpen || _audio.hasActiveSession)
                  ListenableBuilder(
                    listenable: _audio,
                    builder: (context, _) {
                      return QuranAudioPlayerBar(
                        paper: paper,
                        settings: _settings,
                        currentPage: _currentPage,
                        currentSurah: _selectedSurah ?? _currentSurah,
                        fallbackAyah: fallbackAyah,
                        onOpenAudioSettings: _openAudioSettingsModal,
                        onCloseBar: () {
                          setState(() => _playerBarOpen = false);
                        },
                      );
                    },
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  child: _chromeVisible
                      ? _buildBottomDock(paper)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalPeekBar(MushafPaperTheme paper, String surahNameAr) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: paper.bannerBgColor.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(
            color: paper.borderColor.withValues(alpha: 0.2),
          ),
        ),
      ),
      child: Row(
        children: [
          Text(
            'سورة $surahNameAr • ص ${toArabicIndicDigits(_currentPage)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: paper.inkColor.withValues(alpha: 0.72),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: paper.accentColor,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            ),
            onPressed: () {
              _hapticLight();
              setState(() => _chromeVisible = true);
            },
            icon: const Icon(Icons.fullscreen_exit_rounded, size: 17),
            label: const Text(
              'إظهار الأدوات',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(
    MushafPaperTheme paper,
    String surahNameAr,
    int juzNum,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: paper.bannerBgColor.withValues(alpha: 0.92),
        border: Border(
          bottom: BorderSide(
            color: paper.borderColor.withValues(alpha: 0.35),
            width: 0.9,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'رجوع',
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(
              Icons.arrow_back_rounded,
              color: paper.inkColor,
              size: 22,
            ),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _showQuickJumpSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: paper.paperColor.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: paper.borderColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'سورة $surahNameAr',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: paper.inkColor,
                            ),
                          ),
                          Text(
                            'صفحة ${toArabicIndicDigits(_currentPage)} • الجزء ${toArabicIndicDigits(juzNum)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: paper.accentColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: paper.accentColor,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'البحث في القرآن',
            onPressed: _showSearchSheet,
            icon: Icon(
              CupertinoIcons.search,
              color: paper.inkColor,
              size: 20,
            ),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'العلامات المرجعية',
                onPressed: _showBookmarksSheet,
                icon: Icon(
                  _bookmarks.isEmpty
                      ? CupertinoIcons.bookmark
                      : CupertinoIcons.bookmark_fill,
                  color: _bookmarks.isEmpty
                      ? paper.inkColor
                      : AppColors.accent,
                  size: 20,
                ),
              ),
              if (_bookmarks.isNotEmpty)
                Positioned(
                  top: 7,
                  left: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_bookmarks.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            tooltip: 'المظهر والإعدادات',
            onPressed: _showSettingsSheet,
            icon: Icon(
              CupertinoIcons.slider_horizontal_3,
              color: paper.inkColor,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: 'ملء الشاشة',
            onPressed: () {
              _hapticLight();
              setState(() => _chromeVisible = false);
            },
            icon: Icon(
              Icons.fullscreen_rounded,
              color: paper.inkColor.withValues(alpha: 0.78),
              size: 21,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMushafPageView({
    required MushafPaperTheme paper,
    required List<HighlightVerse> highlights,
    required List<WordHighlight> wordHighlights,
    required AyahHighlightStyle highlightStyle,
  }) {
    return QuranPageView(
      key: ValueKey('mushaf_${_settings.edition.name}'),
      pageController: _pageController!,
      onPageChanged: _onPageChanged,
      highlights: highlights,
      wordHighlights: wordHighlights,
      ayahHighlightStyle: highlightStyle,
      isDarkMode: paper.isDark,
      isTajweed: _settings.isTajweed,
      pageBackgroundColor: paper.paperColor,
      ayahStyle: _settings.isTajweed
          ? QuranTextStyles.tajweedHafsStyle(color: paper.inkColor)
          : QuranTextStyles.hafsStyle(color: paper.inkColor),
      enableTwoPageLayout: true,
      twoPageMinWidth: 750,
      pagePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      twoPagePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      onWordTap: _handleWordTap,
      onAyahNumberTap: _openAyahSheet,
      onLongPressStart: (surah, verse, _) => _openAyahSheet(surah, verse),
      surahHeaderBuilder: (ctx, surahNum) => SanaaSurahHeaderBanner(
        surahNumber: surahNum,
        paperTheme: paper,
        onInfoTap: () => showSurahInfoSheet(context, surahNum),
      ),
      basmallahBuilder: (ctx, surahNum) => SanaaBasmallahBanner(
        surahNumber: surahNum,
        paperTheme: paper,
      ),
      pageBackgroundBuilder: (ctx, pageContent) {
        return Container(
          decoration: BoxDecoration(
            color: paper.paperColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: paper.borderColor.withValues(alpha: 0.55),
              width: 1.25,
            ),
          ),
          child: Container(
            margin: const EdgeInsets.all(2.5),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: paper.borderColor.withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: pageContent,
          ),
        );
      },
      topBarBuilder: (ctx, pageNum) {
        final pageSurah = _firstSurahOnPage(pageNum);
        final pageJuz = getCurrentJuzNumberForPage(pageNum);
        String hizb = '';
        try {
          hizb = getCurrentHizbTextForPage(pageNum, isArabic: true);
        } catch (_) {}
        final hasPageBookmark =
            _bookmarks.any((b) => b.pageNumber == pageNum);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Row(
            children: [
              Text(
                'الجزء ${toArabicIndicDigits(pageJuz)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: paper.accentColor,
                ),
              ),
              if (hizb.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    hizb,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: paper.inkColor.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (hasPageBookmark)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(
                    CupertinoIcons.bookmark_fill,
                    size: 13,
                    color: AppColors.accent,
                  ),
                ),
              Text(
                'سورة ${QuranSurahMetadata.nameAr(pageSurah)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: paper.inkColor.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        );
      },
      bottomBarBuilder: (ctx, pageNum) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              decoration: BoxDecoration(
                color: paper.bannerBgColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: paper.borderColor.withValues(alpha: 0.45),
                  width: 0.9,
                ),
              ),
              child: Text(
                toArabicIndicDigits(pageNum),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: paper.accentColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSurahListView({
    required MushafPaperTheme paper,
    required List<HighlightVerse> highlights,
    required List<WordHighlight> wordHighlights,
    required AyahHighlightStyle highlightStyle,
  }) {
    final initialIndex =
        (_selectedSurah == _currentSurah && _selectedAyah != null)
            ? _selectedAyah!
            : 0;

    return Column(
      children: [
        Expanded(
          child: QuranSurahListView(
            key: ValueKey(
              'surah_list_${_currentSurah}_${_settings.edition.name}_${_settings.isTajweed}',
            ),
            surahNumber: _currentSurah,
            highlights: highlights,
            wordHighlights: wordHighlights,
            ayahHighlightStyle: highlightStyle,
            itemScrollController: _surahScrollController,
            itemPositionsListener: _surahPositionsListener,
            initialScrollIndex: initialIndex,
            isTajweed: _settings.isTajweed,
            isDarkMode: paper.isDark,
            fontSize: _settings.listFontSize,
            ayahStyle: _settings.isTajweed
                ? QuranTextStyles.tajweedHafsStyle(
                    color: paper.inkColor,
                    fontSize: _settings.listFontSize,
                    height: 1.85,
                  )
                : QuranTextStyles.hafsStyle(
                    color: paper.inkColor,
                    fontSize: _settings.listFontSize,
                    height: 1.85,
                  ),
            onWordTap: _handleWordTap,
            onAyahNumberTap: _openAyahSheet,
            onLongPress: (surah, verse, _) => _openAyahSheet(surah, verse),
            surahHeaderBuilder: (ctx, surahNum) => SanaaSurahHeaderBanner(
              surahNumber: surahNum,
              paperTheme: paper,
              onInfoTap: () => showSurahInfoSheet(context, surahNum),
            ),
            basmallahBuilder: (ctx, surahNum) => SanaaBasmallahBanner(
              surahNumber: surahNum,
              paperTheme: paper,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: paper.bannerBgColor,
            border: Border(
              top: BorderSide(
                color: paper.borderColor.withValues(alpha: 0.3),
              ),
            ),
          ),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: _currentSurah > 1
                    ? () {
                        _hapticLight();
                        _jumpToLocation(surah: _currentSurah - 1, ayah: 1);
                      }
                    : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                label: const Text('السورة السابقة'),
              ),
              const Spacer(),
              Text(
                '${toArabicIndicDigits(_currentSurah)} / ${toArabicIndicDigits(totalSurahCount)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: paper.accentColor,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _currentSurah < totalSurahCount
                    ? () {
                        _hapticLight();
                        _jumpToLocation(surah: _currentSurah + 1, ayah: 1);
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                label: const Text('السورة التالية'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedAyahPill(MushafPaperTheme paper) {
    final surah = _selectedSurah!;
    final ayah = _selectedAyah!;
    final key = '$surah:$ayah';
    final isBookmarked = _bookmarks.any((b) => b.key == key);
    final hasSajda = QuranTafsirService.isSajda(surah, ayah);

    return Material(
      color: paper.isDark ? AppColors.darkSurface : Colors.white,
      elevation: 6,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.accent.withValues(alpha: 0.55),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'سورة ${QuranSurahMetadata.nameAr(surah)} • آية ${toArabicIndicDigits(ayah)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: paper.inkColor,
                    ),
                  ),
                  if (hasSajda)
                    const Text(
                      'موضع سجدة تلاوة',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'تلاوة هذه الآية',
              visualDensity: VisualDensity.compact,
              onPressed: () => _playFromAyah(surah, ayah),
              icon: Icon(
                CupertinoIcons.play_circle_fill,
                color: paper.accentColor,
                size: 21,
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: paper.accentColor,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => _openAyahSheet(surah, ayah),
              icon: const Icon(CupertinoIcons.book, size: 16),
              label: const Text('التفسير'),
            ),
            IconButton(
              tooltip: isBookmarked ? 'إزالة العلامة' : 'حفظ علامة',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final excerpt =
                    QuranTafsirService.getArabicAyahText(surah, ayah) ?? '';
                _toggleBookmark(
                  QuranBookmark(
                    surahNumber: surah,
                    ayahNumber: ayah,
                    pageNumber: getPageNumber(surah, ayah),
                    surahNameAr: QuranSurahMetadata.nameAr(surah),
                    excerpt: excerpt,
                    createdAt: DateTime.now(),
                  ),
                );
              },
              icon: Icon(
                isBookmarked
                    ? CupertinoIcons.bookmark_fill
                    : CupertinoIcons.bookmark,
                color: isBookmarked ? AppColors.accent : paper.inkColor,
                size: 19,
              ),
            ),
            IconButton(
              tooltip: 'إغلاق التحديد',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                setState(() {
                  _selectedSurah = null;
                  _selectedAyah = null;
                  _selectedWordIndex = null;
                });
              },
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: paper.inkColor.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomDock(MushafPaperTheme paper) {
    final nextThemeIndex =
        (MushafPaperTheme.values.indexOf(paper) + 1) %
            MushafPaperTheme.values.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      decoration: BoxDecoration(
        color: paper.bannerBgColor.withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(
            color: paper.borderColor.withValues(alpha: 0.35),
            width: 0.9,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_settings.readingMode == QuranReadingMode.mushafPage)
            Row(
              children: [
                Text(
                  toArabicIndicDigits(1),
                  style: TextStyle(
                    fontSize: 11,
                    color: paper.inkColor.withValues(alpha: 0.65),
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                      activeTrackColor: paper.accentColor,
                      inactiveTrackColor:
                          paper.borderColor.withValues(alpha: 0.3),
                      thumbColor: AppColors.accent,
                    ),
                    child: Slider(
                      value: _currentPage.toDouble().clamp(1, 604),
                      min: 1,
                      max: totalPagesCount.toDouble(),
                      divisions: totalPagesCount - 1,
                      label: 'صفحة $_currentPage',
                      onChanged: (val) {
                        _jumpToLocation(page: val.round());
                      },
                    ),
                  ),
                ),
                Text(
                  toArabicIndicDigits(totalPagesCount),
                  style: TextStyle(
                    fontSize: 11,
                    color: paper.inkColor.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _DockChipButton(
                  paper: paper,
                  icon: _audio.isPlaying
                      ? CupertinoIcons.pause_fill
                      : CupertinoIcons.speaker_2_fill,
                  label: _audio.isPlaying ? 'التلاوة جارية' : 'التلاوة',
                  isActive: _playerBarOpen || _audio.hasActiveSession,
                  onTap: () {
                    _hapticLight();
                    if (_playerBarOpen && !_audio.hasActiveSession) {
                      _openAudioSettingsModal();
                    } else if (!_playerBarOpen) {
                      setState(() => _playerBarOpen = true);
                      final s =
                          _selectedSurah ?? _firstSurahOnPage(_currentPage);
                      final a =
                          _selectedAyah ?? _firstAyahOnPage(_currentPage);
                      unawaited(_playFromAyah(s, a));
                    } else {
                      final s = _audio.activeSurah ??
                          _selectedSurah ??
                          _firstSurahOnPage(_currentPage);
                      final a = _audio.activeAyah ??
                          _selectedAyah ??
                          _firstAyahOnPage(_currentPage);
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
                ),
                const SizedBox(width: 8),
                _DockChipButton(
                  paper: paper,
                  icon: _settings.reviewMode.isEnabled
                      ? CupertinoIcons.eye_slash_fill
                      : CupertinoIcons.eye_slash,
                  label: _settings.reviewMode.isEnabled
                      ? _settings.reviewMode.shortLabelAr
                      : 'المراجعة',
                  isActive: _settings.reviewMode.isEnabled,
                  onTap: () {
                    _hapticLight();
                    _openReviewModeModal();
                  },
                ),
                const SizedBox(width: 8),
                _DockChipButton(
                  paper: paper,
                  icon: _settings.readingMode == QuranReadingMode.mushafPage
                      ? CupertinoIcons.list_bullet
                      : CupertinoIcons.book_fill,
                  label: _settings.readingMode == QuranReadingMode.mushafPage
                      ? 'قائمة السور'
                      : 'صفحة المصحف',
                  onTap: () {
                    _hapticLight();
                    final nextMode =
                        _settings.readingMode == QuranReadingMode.mushafPage
                            ? QuranReadingMode.surahList
                            : QuranReadingMode.mushafPage;
                    _updateSettings(_settings.copyWith(readingMode: nextMode));
                  },
                ),
                const SizedBox(width: 8),
                _DockChipButton(
                  paper: paper,
                  icon: CupertinoIcons.color_filter,
                  label: _settings.isTajweed ? 'التجويد: مفعّل' : 'التجويد',
                  isActive: _settings.isTajweed,
                  onTap: () {
                    _hapticLight();
                    _updateSettings(
                      _settings.copyWith(isTajweed: !_settings.isTajweed),
                    );
                  },
                ),
                if (_settings.isTajweed) ...[
                  const SizedBox(width: 6),
                  _DockChipButton(
                    paper: paper,
                    icon: CupertinoIcons.info_circle,
                    label: 'دليل التجويد',
                    onTap: () => showTajweedGuideSheet(context),
                  ),
                ],
                const SizedBox(width: 8),
                _DockChipButton(
                  paper: paper,
                  icon: CupertinoIcons.paintbrush,
                  label: paper.labelAr,
                  onTap: () {
                    _hapticLight();
                    _updateSettings(
                      _settings.copyWith(
                        paperTheme: MushafPaperTheme.values[nextThemeIndex],
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _DockChipButton(
                  paper: paper,
                  icon: CupertinoIcons.list_number_rtl,
                  label: 'الفهرس',
                  onTap: _showQuickJumpSheet,
                ),
                if (_activeKhatma != null) ...[
                  const SizedBox(width: 8),
                  _DockChipButton(
                    paper: paper,
                    icon: CupertinoIcons.checkmark_seal_fill,
                    label: 'حفظ في الختمة',
                    isActive: true,
                    onTap: () => _syncActiveKhatma(_currentPage),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MODALS: Quick Jump, Search, Bookmarks, Settings
  // ═══════════════════════════════════════════════════════════════════════════

  void _showQuickJumpSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _QuickJumpSheet(
        currentSurah: _currentSurah,
        currentPage: _currentPage,
        currentJuz: getCurrentJuzNumberForPage(_currentPage),
        onSelectLocation: ({int? page, int? surah, int? ayah}) {
          Navigator.pop(ctx);
          _jumpToLocation(page: page, surah: surah, ayah: ayah);
        },
      ),
    );
  }

  void _showSearchSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _MushafSearchSheet(
        onSelectAyah: (surah, ayah) {
          Navigator.pop(ctx);
          _jumpToLocation(
            surah: surah,
            ayah: ayah,
            switchToMushafPage:
                _settings.readingMode == QuranReadingMode.mushafPage,
          );
        },
      ),
    );
  }

  void _showBookmarksSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                height: MediaQuery.of(ctx).size.height * 0.68,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.background,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.bookmark_fill,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'العلامات المرجعية',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${toArabicIndicDigits(_bookmarks.length)} علامة',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _bookmarks.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'لا توجد علامات مرجعية بعد.\nاضغط مطولاً على أي آية لحفظ موضعك.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(height: 1.6),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(14),
                              itemCount: _bookmarks.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, index) {
                                final bm = _bookmarks[index];
                                return Container(
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF212E29)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.accent
                                          .withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: ListTile(
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _jumpToLocation(
                                        page: bm.pageNumber,
                                        surah: bm.surahNumber,
                                        ayah: bm.ayahNumber,
                                      );
                                    },
                                    leading: CircleAvatar(
                                      backgroundColor: AppColors.primary
                                          .withValues(alpha: 0.12),
                                      child: Text(
                                        toArabicIndicDigits(bm.pageNumber),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      'سورة ${bm.surahNameAr} • الآية ${toArabicIndicDigits(bm.ayahNumber)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    subtitle: bm.excerpt.isNotEmpty
                                        ? Text(
                                            bm.excerpt,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12),
                                          )
                                        : Text('صفحة ${bm.pageNumber}'),
                                    trailing: IconButton(
                                      tooltip: 'حذف',
                                      icon: const Icon(
                                        CupertinoIcons.trash,
                                        color: Colors.redAccent,
                                        size: 19,
                                      ),
                                      onPressed: () async {
                                        final updated =
                                            await QuranStorageService
                                                .removeBookmark(bm.key);
                                        if (mounted) {
                                          setState(() => _bookmarks = updated);
                                        }
                                        setModalState(() {});
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.84,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.background,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'مظهر المصحف وإعدادات القراءة',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'نمط القراءة',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<QuranReadingMode>(
                        segments: const [
                          ButtonSegment(
                            value: QuranReadingMode.mushafPage,
                            icon: Icon(CupertinoIcons.book_fill, size: 17),
                            label: Text('صفحات المصحف (٦٠٤)'),
                          ),
                          ButtonSegment(
                            value: QuranReadingMode.surahList,
                            icon: Icon(CupertinoIcons.list_bullet, size: 17),
                            label: Text('قائمة السور والآيات'),
                          ),
                        ],
                        selected: {_settings.readingMode},
                        onSelectionChanged: (sel) {
                          _updateSettings(
                            _settings.copyWith(readingMode: sel.first),
                          );
                          setModalState(() {});
                        },
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'لون ورق المصحف',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: 2.5,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        children: MushafPaperTheme.values.map((theme) {
                          final selected = _settings.paperTheme == theme;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              _hapticLight();
                              _updateSettings(
                                _settings.copyWith(paperTheme: theme),
                              );
                              setModalState(() {});
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: theme.paperColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.accent
                                      : theme.borderColor.withValues(alpha: 0.45),
                                  width: selected ? 2.2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? CupertinoIcons.checkmark_circle_fill
                                        : CupertinoIcons.circle,
                                    color: selected
                                        ? AppColors.accent
                                        : theme.accentColor,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      theme.labelAr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: theme.inkColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'مصحف التجويد الملون',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'تلوين أحكام التجويد مع شرح كل كلمة ومتون التجويد عند اللمس',
                        ),
                        value: _settings.isTajweed,
                        onChanged: (val) {
                          _updateSettings(_settings.copyWith(isTajweed: val));
                          setModalState(() {});
                        },
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => showTajweedGuideSheet(context),
                          icon: const Icon(CupertinoIcons.info_circle),
                          label: const Text('عرض دليل ألوان وأحكام التجويد'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'طبعة مصحف المدينة النبوية',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<MushafEdition>(
                        segments: const [
                          ButtonSegment(
                            value: MushafEdition.edition2003,
                            label: Text('طبعة ١٤٢٣هـ (٢٠٠٣)'),
                          ),
                          ButtonSegment(
                            value: MushafEdition.edition1985,
                            label: Text('طبعة ١٤٠٥هـ (١٩٨٥)'),
                          ),
                        ],
                        selected: {_settings.edition},
                        onSelectionChanged: (sel) {
                          _updateSettings(_settings.copyWith(edition: sel.first));
                          setModalState(() {});
                        },
                      ),
                      if (_settings.readingMode ==
                          QuranReadingMode.surahList) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'حجم خط قائمة السور',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              '${_settings.listFontSize.round()}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: _settings.listFontSize,
                          min: 18,
                          max: 38,
                          divisions: 20,
                          onChanged: (val) {
                            _updateSettings(
                              _settings.copyWith(listFontSize: val),
                            );
                            setModalState(() {});
                          },
                        ),
                      ],
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'إظهار الترجمة الإنجليزية مع التفسير',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text('صحيح إنترناشونال أسفل التفسير الميسر'),
                        value: _settings.showTranslationInSheet,
                        onChanged: (val) {
                          _updateSettings(
                            _settings.copyWith(showTranslationInSheet: val),
                          );
                          setModalState(() {});
                        },
                      ),
                      if (_activeKhatma != null) ...[
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _syncActiveKhatma(_currentPage);
                          },
                          icon: const Icon(CupertinoIcons.checkmark_seal_fill),
                          label: Text(
                            'تحديث «${_activeKhatma!.title}» إلى صفحة ${toArabicIndicDigits(_currentPage)}',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DockChipButton extends StatelessWidget {
  final MushafPaperTheme paper;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  const _DockChipButton({
    required this.paper,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive
          ? AppColors.primary.withValues(alpha: 0.16)
          : paper.paperColor.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? AppColors.primary
                  : paper.borderColor.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isActive ? AppColors.primary : paper.accentColor,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isActive ? AppColors.primary : paper.inkColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickJumpSheet extends StatefulWidget {
  final int currentSurah;
  final int currentPage;
  final int currentJuz;
  final void Function({int? page, int? surah, int? ayah}) onSelectLocation;

  const _QuickJumpSheet({
    required this.currentSurah,
    required this.currentPage,
    required this.currentJuz,
    required this.onSelectLocation,
  });

  @override
  State<_QuickJumpSheet> createState() => _QuickJumpSheetState();
}

class _QuickJumpSheetState extends State<_QuickJumpSheet> {
  int _tabIndex = 0;
  String _surahFilter = '';
  final TextEditingController _pageCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pageCtrl.text = widget.currentPage.toString();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  static String _stripAr(String input) =>
      QuranSurahMetadata.normalizeArabicForSearch(input);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.80,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('السور (١١٤)')),
                  ButtonSegment(value: 1, label: Text('الأجزاء (٣٠)')),
                  ButtonSegment(value: 2, label: Text('صفحة (٦٠٤)')),
                ],
                selected: {_tabIndex},
                onSelectionChanged: (sel) => setState(() => _tabIndex = sel.first),
              ),
            ),
            Expanded(
              child: switch (_tabIndex) {
                0 => _buildSurahIndex(isDark),
                1 => _buildJuzIndex(isDark),
                _ => _buildPageJump(isDark),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahIndex(bool isDark) {
    final normQuery = _stripAr(_surahFilter);
    final filtered = surah.where((s) {
      if (normQuery.isEmpty) return true;
      final id = s['id'] as int;
      final idStr = '$id';
      final ar = _stripAr(QuranSurahMetadata.nameAr(id));
      final rawAr = _stripAr(s['arabic'] as String? ?? '');
      final eng = (s['name'] as String? ?? '').toLowerCase();
      return ar.contains(normQuery) ||
          rawAr.contains(normQuery) ||
          idStr == normQuery ||
          eng.contains(normQuery.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: TextField(
            onChanged: (v) => setState(() => _surahFilter = v),
            decoration: InputDecoration(
              hintText: 'ابحث باسم السورة أو رقمها...',
              prefixIcon: const Icon(CupertinoIcons.search),
              filled: true,
              fillColor: isDark ? const Color(0xFF212E29) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: filtered.length,
            itemBuilder: (_, idx) {
              final s = filtered[idx];
              final id = s['id'] as int;
              final isCurrent = id == widget.currentSurah;
              final page = getPageNumber(id, 1);
              final ayaCount = s['aya'] as int;
              final isMakkah = QuranSurahMetadata.isMakkah(id);
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                selected: isCurrent,
                selectedTileColor: AppColors.primary.withValues(alpha: 0.1),
                onTap: () => widget.onSelectLocation(surah: id, ayah: 1),
                leading: CircleAvatar(
                  backgroundColor: isCurrent
                      ? AppColors.primary
                      : AppColors.accent.withValues(alpha: 0.16),
                  child: Text(
                    toArabicIndicDigits(id),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isCurrent ? Colors.white : AppColors.accent,
                    ),
                  ),
                ),
                title: Text(
                  'سورة ${QuranSurahMetadata.nameAr(id)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${isMakkah ? 'مكية' : 'مدنية'} • ${toArabicIndicDigits(ayaCount)} ${QuranSurahMetadata.ayahUnit(ayaCount)}',
                ),
                trailing: Text(
                  'ص ${toArabicIndicDigits(page)}',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildJuzIndex(bool isDark) {
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: juz.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final j = juz[idx];
        final juzId = j['id'] as int;
        final verses = j['verses'] as Map<dynamic, dynamic>;
        final firstSurah = verses.keys.first as int;
        final firstRange = verses[firstSurah] as List<dynamic>;
        final startAyah = firstRange.first as int;
        final startPage = getPageNumber(firstSurah, startAyah);
        final isCurrent = juzId == widget.currentJuz;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF212E29) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCurrent
                  ? AppColors.primary
                  : AppColors.accent.withValues(alpha: 0.2),
            ),
          ),
          child: ListTile(
            onTap: () => widget.onSelectLocation(
              page: startPage,
              surah: firstSurah,
              ayah: startAyah,
            ),
            leading: CircleAvatar(
              backgroundColor: isCurrent
                  ? AppColors.primary
                  : AppColors.primary.withValues(alpha: 0.12),
              child: Text(
                toArabicIndicDigits(juzId),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isCurrent ? Colors.white : AppColors.primary,
                ),
              ),
            ),
            title: Text(
              'الجزء ${toArabicIndicDigits(juzId)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'يبدأ من سورة ${QuranSurahMetadata.nameAr(firstSurah)} (${toArabicIndicDigits(startAyah)})',
            ),
            trailing: Text(
              'صفحة ${toArabicIndicDigits(startPage)}',
              style: const TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPageJump(bool isDark) {
    const presets = <(String, int)>[
      ('الفاتحة', 1),
      ('آية الكرسي', 42),
      ('الكهف', 293),
      ('يس', 440),
      ('الرحمن', 531),
      ('الملك', 562),
      ('جزء عم', 582),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _pageCtrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'أدخل رقم الصفحة (١ - ٦٠٤)',
              filled: true,
              fillColor: isDark ? const Color(0xFF212E29) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () {
              final parsed = int.tryParse(_pageCtrl.text.trim()) ?? 1;
              widget.onSelectLocation(page: parsed.clamp(1, totalPagesCount));
            },
            child: const Text(
              'انتقال إلى الصفحة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'انتقال سريع',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets.map((item) {
              return ActionChip(
                label: Text('${item.$1} (ص ${toArabicIndicDigits(item.$2)})'),
                onPressed: () => widget.onSelectLocation(page: item.$2),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _MushafSearchSheet extends StatefulWidget {
  final void Function(int surah, int ayah) onSelectAyah;

  const _MushafSearchSheet({required this.onSelectAyah});

  @override
  State<_MushafSearchSheet> createState() => _MushafSearchSheetState();
}

class _MushafSearchSheetState extends State<_MushafSearchSheet> {
  final TextEditingController _ctrl = TextEditingController();
  bool _exactMatch = false;
  int _occurrences = 0;
  List<Map<String, dynamic>> _results = const [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _runSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _occurrences = 0;
        _results = const [];
      });
      return;
    }

    final res = searchWords(trimmed, limit: 80, exactMatch: _exactMatch);
    final rawList = (res['result'] as List?) ?? const [];
    setState(() {
      _occurrences = (res['occurences'] as int?) ?? rawList.length;
      _results = rawList
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const suggestions = ['الرحمن', 'الله لا إله', 'العسر', 'الصابرين', 'الحمد لله'];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.84,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _runSearch,
                decoration: InputDecoration(
                  hintText: 'ابحث في آيات القرآن الكريم (بدون تشكيل)...',
                  prefixIcon: const Icon(CupertinoIcons.search),
                  suffixIcon: _ctrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _ctrl.clear();
                            _runSearch('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor:
                      isDark ? const Color(0xFF212E29) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('تطابق تام مع التشكيل'),
                    selected: _exactMatch,
                    onSelected: (v) {
                      setState(() => _exactMatch = v);
                      _runSearch(_ctrl.text);
                    },
                  ),
                  const Spacer(),
                  if (_ctrl.text.trim().length >= 2)
                    Text(
                      '${toArabicIndicDigits(_occurrences)} نتيجة',
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            if (_ctrl.text.trim().length < 2)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'اقتراحات البحث',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: suggestions.map((s) {
                        return ActionChip(
                          label: Text(s),
                          onPressed: () {
                            _ctrl.text = s;
                            _runSearch(s);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              )
            else if (_results.isEmpty)
              const Expanded(
                child: Center(
                  child: Text('لم يتم العثور على آيات مطابقة لهذا البحث.'),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: _results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = _results[idx];
                    final s = (item['sora'] as num).toInt();
                    final a = (item['aya_no'] as num).toInt();
                    final page = getPageNumber(s, a);
                    final text = (item['text_emlaey'] as String?) ??
                        QuranTafsirService.getArabicAyahText(s, a) ??
                        '';

                    return Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF212E29)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.22),
                        ),
                      ),
                      child: ListTile(
                        onTap: () => widget.onSelectAyah(s, a),
                        title: Text(
                          text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.65,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'سورة ${QuranSurahMetadata.nameAr(s)} • آية ${toArabicIndicDigits(a)} • ص ${toArabicIndicDigits(page)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
