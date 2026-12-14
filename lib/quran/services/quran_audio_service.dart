import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';

/// Represents a contiguous verse range (`startSurah:startAyah` .. `endSurah:endAyah`).
class QuranAyahRange {
  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;

  const QuranAyahRange({
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
  });

  factory QuranAyahRange.fullQuran() => const QuranAyahRange(
        startSurah: 1,
        startAyah: 1,
        endSurah: 114,
        endAyah: 6,
      );

  factory QuranAyahRange.singleAyah(int surah, int ayah) => QuranAyahRange(
        startSurah: surah,
        startAyah: ayah,
        endSurah: surah,
        endAyah: ayah,
      );

  factory QuranAyahRange.forSurah(int surah) {
    final s = surah.clamp(1, totalSurahCount);
    return QuranAyahRange(
      startSurah: s,
      startAyah: 1,
      endSurah: s,
      endAyah: getVerseCount(s),
    );
  }

  factory QuranAyahRange.forPage(int pageNumber) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    final data = getPageData(clamped);
    if (data.isEmpty) return QuranAyahRange.forSurah(1);
    final first = data.first;
    final last = data.last;
    return QuranAyahRange(
      startSurah: (first['surah'] as num).toInt(),
      startAyah: (first['start'] as num).toInt(),
      endSurah: (last['surah'] as num).toInt(),
      endAyah: (last['end'] as num).toInt(),
    );
  }

  bool contains(int surah, int ayah) {
    final afterStart = surah > startSurah ||
        (surah == startSurah && ayah >= startAyah);
    final beforeEnd = surah < endSurah ||
        (surah == endSurah && ayah <= endAyah);
    return afterStart && beforeEnd;
  }

  /// Enumerates all `(surah, ayah)` pairs inside this range in Mushaf order.
  List<(int, int)> expandAyahs() {
    final list = <(int, int)>[];
    for (int s = startSurah; s <= endSurah; s++) {
      final firstA = s == startSurah ? startAyah : 1;
      final lastA = s == endSurah ? endAyah : getVerseCount(s);
      for (int a = firstA; a <= lastA; a++) {
        list.add((s, a));
      }
    }
    return list;
  }
}

/// Progress snapshot for offline Surah or Page audio downloads.
class QuranAudioDownloadProgress {
  final String labelAr;
  final int? surahNumber;
  final int? pageNumber;
  final String reciterId;
  final int completedFiles;
  final int totalFiles;
  final bool isDownloading;
  final String? error;

  const QuranAudioDownloadProgress({
    required this.labelAr,
    this.surahNumber,
    this.pageNumber,
    required this.reciterId,
    required this.completedFiles,
    required this.totalFiles,
    this.isDownloading = false,
    this.error,
  });

  double get fraction =>
      totalFiles <= 0 ? 0.0 : (completedFiles / totalFiles).clamp(0.0, 1.0);
}

/// Utilities that inspect `qcf_quran_lite` verse data so word indices,
/// readable Uthmani tokens, and spoken word audio (`QuranCDN WBW`) align
/// accurately in both standard QCF glyph mode and Tajweed mode.
class QuranWordTokenHelper {
  static final RegExp _arabicLetterRegex =
      RegExp(r'[\u0621-\u064A\u066E-\u06D3]');
  static final RegExp _trailingNumberRegex =
      RegExp(r'^[\u0660-\u0669\u06F0-\u06F90-9\u06DD]+$');

  static Map<dynamic, dynamic>? _findAyahRecord(int surah, int ayah) {
    final list = activeQuran;
    // Fast lookup: scan surah slice
    for (final item in list) {
      if (item is Map && item['sora'] == surah && item['aya_no'] == ayah) {
        return item;
      }
    }
    return null;
  }

  /// Returns the ordered non-glyph word chunks for `[surah]:[ayah]` matching
  /// the exact `0..N-1` `wordIndex` produced by `QuranPageView` and `QuranSurahListView`.
  static List<String> getRenderedWordChunks(
    int surah,
    int ayah, {
    required bool isTajweed,
  }) {
    final rec = _findAyahRecord(surah, ayah);
    if (rec == null) return const [];

    if (isTajweed) {
      final rawStandard = rec['aya_text']
          .toString()
          .replaceAll('\n', ' ')
          .replaceAll('\u00a0', ' ')
          .trim();
      final chunks =
          rawStandard.split(RegExp(r'\s+')).where((c) => c.isNotEmpty).toList();
      if (chunks.isEmpty) return const [];
      return _trailingNumberRegex.hasMatch(chunks.last)
          ? chunks.sublist(0, chunks.length - 1)
          : chunks;
    } else {
      final rawOthmanic =
          rec['aya_text_othmanic'].toString().replaceAll('\n', ' ').trim();
      final chunks =
          rawOthmanic.split(RegExp(r'\s+')).where((c) => c.isNotEmpty).toList();
      if (chunks.length <= 1) return const [];
      return chunks.sublist(0, chunks.length - 1);
    }
  }

  /// Returns readable Uthmani Arabic word chunks (always human-readable Arabic,
  /// never Private Use Area QCF glyphs).
  static List<String> getReadableUthmaniWords(int surah, int ayah) {
    return getRenderedWordChunks(surah, ayah, isTajweed: true);
  }

  /// Returns clean modern Imla'i Arabic words (`aya_text_emlaey`) for accurate
  /// matching against speech-to-text output.
  static List<String> getEmlaeyWords(int surah, int ayah) {
    final rec = _findAyahRecord(surah, ayah);
    if (rec == null) return const [];
    final raw = (rec['aya_text_emlaey'] ?? '').toString().trim();
    if (raw.isEmpty) return getReadableUthmaniWords(surah, ayah);
    return raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  }

  /// Resolves a human-readable Uthmani word for any `wordIndex` tapped in either
  /// QCF glyph mode or Tajweed mode.
  static String readableWordAt(
    int surah,
    int ayah,
    int wordIndex, {
    required bool isTajweed,
    String? fallbackText,
  }) {
    final uthmaniChunks = getReadableUthmaniWords(surah, ayah);
    if (uthmaniChunks.isEmpty) return fallbackText ?? '';

    if (isTajweed) {
      if (wordIndex >= 0 && wordIndex < uthmaniChunks.length) {
        return uthmaniChunks[wordIndex];
      }
      return fallbackText ?? uthmaniChunks.last;
    }

    // In QCF mode, standalone rub/hizb mark `۞` is attached to the first word
    // glyph rather than split into its own token. Align spoken words cleanly:
    final spokenUthmani = uthmaniChunks
        .where((w) => _arabicLetterRegex.hasMatch(w))
        .toList(growable: false);
    if (wordIndex >= 0 && wordIndex < spokenUthmani.length) {
      return spokenUthmani[wordIndex];
    }
    if (wordIndex >= 0 && wordIndex < uthmaniChunks.length) {
      return uthmaniChunks[wordIndex];
    }
    return fallbackText ?? spokenUthmani.firstOrNull ?? '';
  }

  /// Maps a rendered `0`-based `wordIndex` to the `1`-based spoken word index
  /// expected by `https://audio.qurancdn.com/wbw/SSS_AAA_WWW.mp3`.
  /// Returns `null` if the tapped token is a non-spoken ornament (e.g. `۞`).
  static int? toSpokenWordPosition1Based(
    int surah,
    int ayah,
    int wordIndex, {
    required bool isTajweed,
  }) {
    if (!isTajweed) {
      final qcfChunks = getRenderedWordChunks(surah, ayah, isTajweed: false);
      if (wordIndex < 0 || wordIndex >= qcfChunks.length) return null;
      return wordIndex + 1;
    }

    final tajweedChunks = getRenderedWordChunks(surah, ayah, isTajweed: true);
    if (wordIndex < 0 || wordIndex >= tajweedChunks.length) return null;
    if (!_arabicLetterRegex.hasMatch(tajweedChunks[wordIndex])) {
      return null;
    }

    int spokenCount = 0;
    for (int i = 0; i <= wordIndex; i++) {
      if (_arabicLetterRegex.hasMatch(tajweedChunks[i])) {
        spokenCount++;
      }
    }
    return spokenCount > 0 ? spokenCount : null;
  }
}

/// Synchronized Quran audio playback, word-by-word pronunciation, memorization
/// loop engine, and offline caching/downloading service.
class QuranAudioService extends ChangeNotifier {
  QuranAudioService._();

  static final QuranAudioService instance = QuranAudioService._();

  AudioPlayer? _ayahPlayer;
  AudioPlayer? _wordPlayer;
  StreamSubscription<void>? _ayahCompleteSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<void>? _wordCompleteSub;

  bool _playersInitialized = false;
  Directory? _baseCacheDir;

  // ─── Playback State ────────────────────────────────────────────────────────
  QuranReciter _reciter = QuranReciter.all.first;
  double _playbackSpeed = 1.0;
  int _ayahRepeatCount = 1;
  int _rangeRepeatCount = 1; // 0 = infinite loop
  QuranRepeatScope _repeatScope = QuranRepeatScope.continuous;
  QuranReviewMode _reviewMode = QuranReviewMode.off;

  QuranAyahRange _activeRange = QuranAyahRange.fullQuran();
  int? _activeSurah;
  int? _activeAyah;
  int? _activeWordIndex;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  bool _isPlaying = false;
  bool _isPaused = false;
  bool _isBuffering = false;
  bool _isWaitingTestDelay = false;
  String? _errorMessage;

  int _currentAyahIteration = 1;
  int _currentRangeIteration = 1;
  int _playbackSessionToken = 0;
  Timer? _testDelayTimer;
  bool _singleAyahTestMode = false;
  VoidCallback? _singleAyahTestCallback;

  ({int surah, int ayah, int wordIndex})? _speakingWord;
  bool _isWordLoading = false;

  // ─── Download State ────────────────────────────────────────────────────────
  QuranAudioDownloadProgress? _downloadProgress;
  bool _cancelDownloadRequested = false;

  // ─── Listeners for Mushaf UI Sync ──────────────────────────────────────────
  /// Invoked whenever active recitation moves to a new `(surah, ayah)`.
  void Function(int surah, int ayah)? onActiveAyahChanged;

  // ─── Getters ───────────────────────────────────────────────────────────────
  QuranReciter get reciter => _reciter;
  double get playbackSpeed => _playbackSpeed;
  int get ayahRepeatCount => _ayahRepeatCount;
  int get rangeRepeatCount => _rangeRepeatCount;
  QuranRepeatScope get repeatScope => _repeatScope;
  QuranReviewMode get reviewMode => _reviewMode;
  QuranAyahRange get activeRange => _activeRange;

  int? get activeSurah => _activeSurah;
  int? get activeAyah => _activeAyah;
  int? get activeWordIndex => _activeWordIndex;
  Duration get position => _position;
  Duration get duration => _duration;

  bool get isPlaying => _isPlaying;
  bool get isPaused => _isPaused;
  bool get isBuffering => _isBuffering;
  bool get isWaitingTestDelay => _isWaitingTestDelay;
  bool get isSingleAyahTestMode => _singleAyahTestMode;
  bool get hasActiveSession =>
      _isPlaying || _isPaused || _isBuffering || _isWaitingTestDelay;
  String? get errorMessage => _errorMessage;

  int get currentAyahIteration => _currentAyahIteration;
  int get currentRangeIteration => _currentRangeIteration;

  ({int surah, int ayah, int wordIndex})? get speakingWord => _speakingWord;
  bool get isWordLoading => _isWordLoading;
  QuranAudioDownloadProgress? get downloadProgress => _downloadProgress;

  /// Syncs persisted reader settings into the audio engine without interrupting
  /// active playback unless the reciter or speed changed.
  Future<void> applyReaderSettings(QuranReaderSettings settings) async {
    final nextReciter = settings.reciter;
    final reciterChanged = nextReciter.id != _reciter.id;
    final speedChanged = settings.playbackSpeed != _playbackSpeed;

    _reciter = nextReciter;
    _playbackSpeed = settings.playbackSpeed;
    _ayahRepeatCount = settings.ayahRepeatCount;
    _rangeRepeatCount = settings.rangeRepeatCount;
    _repeatScope = settings.repeatScope;
    _reviewMode = settings.reviewMode;

    if (speedChanged && _ayahPlayer != null) {
      try {
        await _ayahPlayer!.setPlaybackRate(_playbackSpeed);
      } catch (_) {}
    }

    if (reciterChanged && _isPlaying && _activeSurah != null && _activeAyah != null) {
      await playFromAyah(
        surah: _activeSurah!,
        ayah: _activeAyah!,
        currentPage: getPageNumber(_activeSurah!, _activeAyah!),
        isTajweed: settings.isTajweed,
      );
      return;
    }

    notifyListeners();
  }

  Future<void> _ensurePlayers() async {
    if (_playersInitialized) return;
    _playersInitialized = true;

    _ayahPlayer = AudioPlayer();
    _wordPlayer = AudioPlayer();

    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
          ),
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
    } catch (_) {
      // Safe fallback on desktop / test environments without native audio session.
    }

    await _ayahPlayer!.setReleaseMode(ReleaseMode.stop);
    await _wordPlayer!.setReleaseMode(ReleaseMode.stop);

    _positionSub = _ayahPlayer!.onPositionChanged.listen((pos) {
      _position = pos;
      _updateEstimatedWordIndex();
      notifyListeners();
    });

    _durationSub = _ayahPlayer!.onDurationChanged.listen((dur) {
      _duration = dur;
      _updateEstimatedWordIndex();
      notifyListeners();
    });

    _ayahCompleteSub = _ayahPlayer!.onPlayerComplete.listen((_) {
      _handleAyahCompleted();
    });

    _wordCompleteSub = _wordPlayer!.onPlayerComplete.listen((_) {
      _speakingWord = null;
      _isWordLoading = false;
      notifyListeners();
    });
  }

  bool _currentIsTajweed = false;
  int _currentAyahRenderedWordCount = 0;

  void _updateEstimatedWordIndex() {
    if (!_isPlaying ||
        _activeSurah == null ||
        _activeAyah == null ||
        _currentAyahRenderedWordCount <= 0 ||
        _duration.inMilliseconds <= 0) {
      return;
    }
    final ratio =
        (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 0.999);
    final idx = (ratio * _currentAyahRenderedWordCount).floor();
    if (idx != _activeWordIndex) {
      _activeWordIndex = idx;
    }
  }

  Future<Directory> _getAudioCacheRoot() async {
    if (_baseCacheDir != null) return _baseCacheDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'quran_audio'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _baseCacheDir = dir;
    return dir;
  }

  Future<File> _localAyahFile(
    QuranReciter reciter,
    int surah,
    int ayah,
  ) async {
    final root = await _getAudioCacheRoot();
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    final dir = Directory(p.join(root.path, reciter.id));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, '$s$a.mp3'));
  }

  Future<File> _localWordFile(int surah, int ayah, int wordPos1Based) async {
    final root = await _getAudioCacheRoot();
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    final w = wordPos1Based.toString().padLeft(3, '0');
    final dir = Directory(p.join(root.path, 'wbw'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, '${s}_${a}_$w.mp3'));
  }

  /// Checks whether every ayah of [surahNumber] is cached locally for [reciterId].
  Future<bool> isSurahDownloaded(
    int surahNumber, {
    String? reciterId,
  }) async {
    try {
      final rec = QuranReciter.byId(reciterId ?? _reciter.id);
      final root = await _getAudioCacheRoot();
      final dir = Directory(p.join(root.path, rec.id));
      if (!await dir.exists()) return false;
      final total = getVerseCount(surahNumber);
      final s = surahNumber.toString().padLeft(3, '0');
      for (int a = 1; a <= total; a++) {
        final f = File(
          p.join(dir.path, '$s${a.toString().padLeft(3, '0')}.mp3'),
        );
        if (!await f.exists() || await f.length() < 256) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Checks whether all ayahs appearing on [pageNumber] are cached locally.
  Future<bool> isPageDownloaded(
    int pageNumber, {
    String? reciterId,
  }) async {
    try {
      final rec = QuranReciter.byId(reciterId ?? _reciter.id);
      final range = QuranAyahRange.forPage(pageNumber);
      for (final (s, a) in range.expandAyahs()) {
        final f = await _localAyahFile(rec, s, a);
        if (!await f.exists() || await f.length() < 256) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Downloads a single MP3 file atomically if not already cached.
  Future<File> _ensureDownloadedFile({
    required String url,
    required File destination,
  }) async {
    if (await destination.exists() && await destination.length() >= 256) {
      return destination;
    }

    final tmp = File('${destination.path}.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
      }
      final sink = tmp.openWrite();
      await res.pipe(sink);
      await sink.flush();
      await sink.close();
      if (await tmp.length() < 256) {
        throw const FileSystemException('Incomplete audio payload');
      }
      if (await destination.exists()) {
        await destination.delete();
      }
      return await tmp.rename(destination.path);
    } finally {
      client.close(force: false);
      if (await tmp.exists()) {
        try {
          await tmp.delete();
        } catch (_) {}
      }
    }
  }

  /// Downloads all ayahs of [surahNumber] for offline listening.
  Future<bool> downloadSurah(
    int surahNumber, {
    QuranReciter? reciterOverride,
    String? surahNameAr,
  }) async {
    if (_downloadProgress?.isDownloading == true) return false;
    final rec = reciterOverride ?? _reciter;
    final ayahs = QuranAyahRange.forSurah(surahNumber).expandAyahs();
    return _runBatchDownload(
      reciter: rec,
      ayahs: ayahs,
      labelAr: surahNameAr != null ? 'سورة $surahNameAr' : 'السورة $surahNumber',
      surahNumber: surahNumber,
    );
  }

  /// Downloads all ayahs on [pageNumber] for quick offline Hifz & review.
  Future<bool> downloadPage(
    int pageNumber, {
    QuranReciter? reciterOverride,
  }) async {
    if (_downloadProgress?.isDownloading == true) return false;
    final rec = reciterOverride ?? _reciter;
    final ayahs = QuranAyahRange.forPage(pageNumber).expandAyahs();
    return _runBatchDownload(
      reciter: rec,
      ayahs: ayahs,
      labelAr: 'صفحة $pageNumber',
      pageNumber: pageNumber,
    );
  }

  Future<bool> _runBatchDownload({
    required QuranReciter reciter,
    required List<(int, int)> ayahs,
    required String labelAr,
    int? surahNumber,
    int? pageNumber,
  }) async {
    _cancelDownloadRequested = false;
    _downloadProgress = QuranAudioDownloadProgress(
      labelAr: labelAr,
      surahNumber: surahNumber,
      pageNumber: pageNumber,
      reciterId: reciter.id,
      completedFiles: 0,
      totalFiles: ayahs.length,
      isDownloading: true,
    );
    notifyListeners();

    try {
      int done = 0;
      for (final (s, a) in ayahs) {
        if (_cancelDownloadRequested) {
          _downloadProgress = null;
          notifyListeners();
          return false;
        }
        final dest = await _localAyahFile(reciter, s, a);
        await _ensureDownloadedFile(
          url: reciter.ayahAudioUrl(s, a),
          destination: dest,
        );
        done++;
        _downloadProgress = QuranAudioDownloadProgress(
          labelAr: labelAr,
          surahNumber: surahNumber,
          pageNumber: pageNumber,
          reciterId: reciter.id,
          completedFiles: done,
          totalFiles: ayahs.length,
          isDownloading: done < ayahs.length,
        );
        notifyListeners();
      }
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (_downloadProgress != null && !_downloadProgress!.isDownloading) {
          _downloadProgress = null;
          notifyListeners();
        }
      });
      return true;
    } catch (_) {
      _downloadProgress = QuranAudioDownloadProgress(
        labelAr: labelAr,
        surahNumber: surahNumber,
        pageNumber: pageNumber,
        reciterId: reciter.id,
        completedFiles: _downloadProgress?.completedFiles ?? 0,
        totalFiles: ayahs.length,
        isDownloading: false,
        error: 'تعذر إكمال التحميل — تحقق من اتصال الإنترنت أو تاريخ الجهاز.',
      );
      notifyListeners();
      return false;
    }
  }

  void cancelDownload() {
    _cancelDownloadRequested = true;
  }

  // ─── Playback Controls ─────────────────────────────────────────────────────

  QuranAyahRange _resolveRangeForStart({
    required int surah,
    required int ayah,
    required int currentPage,
    QuranAyahRange? customRangeOverride,
  }) {
    if (customRangeOverride != null) return customRangeOverride;
    switch (_repeatScope) {
      case QuranRepeatScope.continuous:
        return QuranAyahRange(
          startSurah: surah,
          startAyah: ayah,
          endSurah: 114,
          endAyah: 6,
        );
      case QuranRepeatScope.currentPage:
        return QuranAyahRange.forPage(currentPage);
      case QuranRepeatScope.currentSurah:
        return QuranAyahRange.forSurah(surah);
      case QuranRepeatScope.singleAyah:
        return QuranAyahRange.singleAyah(surah, ayah);
      case QuranRepeatScope.customRange:
        if (_activeRange.contains(surah, ayah)) return _activeRange;
        return QuranAyahRange.forPage(currentPage);
    }
  }

  /// Starts synchronized recitation from `[surah]:[ayah]`.
  Future<void> playFromAyah({
    required int surah,
    required int ayah,
    required int currentPage,
    bool isTajweed = false,
    QuranAyahRange? customRange,
  }) async {
    await _ensurePlayers();
    _testDelayTimer?.cancel();
    _singleAyahTestMode = false;
    _singleAyahTestCallback = null;
    _playbackSessionToken++;
    final token = _playbackSessionToken;

    _currentIsTajweed = isTajweed;
    _errorMessage = null;
    if (customRange != null) {
      _repeatScope = QuranRepeatScope.customRange;
    }
    _activeRange = _resolveRangeForStart(
      surah: surah,
      ayah: ayah,
      currentPage: currentPage,
      customRangeOverride: customRange,
    );
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;

    await _startAyahInternal(
      surah: surah,
      ayah: ayah,
      sessionToken: token,
      applyTestDelayIfConfigured: _reviewMode == QuranReviewMode.testBeforeAudio,
    );
  }

  /// Plays ONLY a single completed ayah for voice-first «اختبر ثم اسمع» mode,
  /// invoking [onCompleted] cleanly once finished without auto-advancing.
  Future<void> playSingleAyah({
    required int surah,
    required int ayah,
    required bool isTajweed,
    VoidCallback? onCompleted,
  }) async {
    await _ensurePlayers();
    _testDelayTimer?.cancel();
    _playbackSessionToken++;
    final token = _playbackSessionToken;

    _singleAyahTestMode = true;
    _singleAyahTestCallback = onCompleted;
    _currentIsTajweed = isTajweed;
    _errorMessage = null;
    _activeRange = QuranAyahRange.singleAyah(surah, ayah);
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;

    await _startAyahInternal(
      surah: surah,
      ayah: ayah,
      sessionToken: token,
      applyTestDelayIfConfigured: false,
    );
  }

  Future<void> _startAyahInternal({
    required int surah,
    required int ayah,
    required int sessionToken,
    required bool applyTestDelayIfConfigured,
  }) async {
    if (sessionToken != _playbackSessionToken) return;

    _activeSurah = surah;
    _activeAyah = ayah;
    _activeWordIndex = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _errorMessage = null;
    _currentAyahRenderedWordCount = QuranWordTokenHelper.getRenderedWordChunks(
      surah,
      ayah,
      isTajweed: _currentIsTajweed,
    ).length;

    if (applyTestDelayIfConfigured &&
        _reviewMode == QuranReviewMode.testBeforeAudio) {
      // Give the memorizer a silent self-recitation window BEFORE revealing & playing!
      await _ayahPlayer?.stop();
      _isWaitingTestDelay = true;
      _isPlaying = false;
      _isPaused = false;
      _isBuffering = false;
      notifyListeners();

      final waitSeconds = (_currentAyahRenderedWordCount * 0.45).clamp(2.5, 7.0);
      _testDelayTimer?.cancel();
      _testDelayTimer = Timer(
        Duration(milliseconds: (waitSeconds * 1000).round()),
        () {
          if (sessionToken != _playbackSessionToken) return;
          _isWaitingTestDelay = false;
          unawaited(
            _startAyahInternal(
              surah: surah,
              ayah: ayah,
              sessionToken: sessionToken,
              applyTestDelayIfConfigured: false,
            ),
          );
        },
      );
      return;
    }

    _isWaitingTestDelay = false;
    _isBuffering = true;
    _isPaused = false;
    // Notify listener immediately so Review Mode reveals the ayah right as recitation begins
    // and Mushaf auto-turns page if needed!
    onActiveAyahChanged?.call(surah, ayah);
    notifyListeners();

    try {
      final localFile = await _localAyahFile(_reciter, surah, ayah);
      Source audioSource;
      if (await localFile.exists() && await localFile.length() >= 256) {
        audioSource = DeviceFileSource(localFile.path);
      } else {
        final url = _reciter.ayahAudioUrl(surah, ayah);
        // Download & cache first so playback is gapless, offline-persisted, and surfaces clear errors.
        final cached = await _ensureDownloadedFile(
          url: url,
          destination: localFile,
        );
        audioSource = DeviceFileSource(cached.path);
      }

      if (sessionToken != _playbackSessionToken) return;

      await _ayahPlayer!.stop();
      await _ayahPlayer!.setPlaybackRate(_playbackSpeed);
      await _ayahPlayer!.play(audioSource);

      _isBuffering = false;
      _isPlaying = true;
      _isPaused = false;
      _activeWordIndex = 0;
      notifyListeners();

      // Prefetch the next ayah silently in the background for zero-latency transitions!
      final next = _peekNextAyah(surah, ayah);
      if (next != null) {
        unawaited(_prefetchAyahSilently(_reciter, next.$1, next.$2));
      }
    } catch (e) {
      if (sessionToken != _playbackSessionToken) return;
      _isBuffering = false;
      _isPlaying = false;
      _isPaused = false;
      _errorMessage = _friendlyNetworkError(e);
      final wasSingleTest = _singleAyahTestMode;
      final cb = _singleAyahTestCallback;
      _singleAyahTestMode = false;
      _singleAyahTestCallback = null;
      notifyListeners();
      if (wasSingleTest && cb != null) {
        cb();
      }
    }
  }

  Future<void> _prefetchAyahSilently(
    QuranReciter reciter,
    int surah,
    int ayah,
  ) async {
    try {
      final dest = await _localAyahFile(reciter, surah, ayah);
      if (await dest.exists() && await dest.length() >= 256) return;
      await _ensureDownloadedFile(
        url: reciter.ayahAudioUrl(surah, ayah),
        destination: dest,
      );
    } catch (_) {}
  }

  String _friendlyNetworkError(Object error) {
    final msg = error.toString();
    if (msg.contains('CERTIFICATE_VERIFY_FAILED') ||
        msg.contains('HandshakeException')) {
      return 'تعذر التحقق من شهادة الأمان — يرجى ضبط تاريخ ووقت الجهاز على التاريخ الصحيح لتشغيل التلاوات عبر الإنترنت.';
    }
    return 'تعذر تشغيل التلاوة — تحقق من الاتصال بالإنترنت أو قم بتحميل السورة مسبقاً.';
  }

  (int, int)? _peekNextAyah(int surah, int ayah) {
    final maxAyah = getVerseCount(surah);
    if (surah == _activeRange.endSurah && ayah >= _activeRange.endAyah) {
      return null;
    }
    if (ayah < maxAyah) {
      return (surah, ayah + 1);
    }
    if (surah < totalSurahCount) {
      return (surah + 1, 1);
    }
    return null;
  }

  (int, int)? _peekPreviousAyah(int surah, int ayah) {
    if (surah == _activeRange.startSurah && ayah <= _activeRange.startAyah) {
      return null;
    }
    if (ayah > 1) {
      return (surah, ayah - 1);
    }
    if (surah > 1) {
      final prevSurah = surah - 1;
      return (prevSurah, getVerseCount(prevSurah));
    }
    return null;
  }

  void _handleAyahCompleted() {
    final surah = _activeSurah;
    final ayah = _activeAyah;
    if (surah == null || ayah == null) return;

    if (_singleAyahTestMode) {
      final cb = _singleAyahTestCallback;
      _singleAyahTestMode = false;
      _singleAyahTestCallback = null;
      _isPlaying = false;
      _isPaused = false;
      _isBuffering = false;
      _isWaitingTestDelay = false;
      _activeWordIndex = null;
      notifyListeners();
      cb?.call();
      return;
    }

    final token = _playbackSessionToken;

    // 1. Check per-ayah repetition count
    if (_currentAyahIteration < _ayahRepeatCount) {
      _currentAyahIteration++;
      unawaited(
        _startAyahInternal(
          surah: surah,
          ayah: ayah,
          sessionToken: token,
          applyTestDelayIfConfigured: false,
        ),
      );
      return;
    }

    _currentAyahIteration = 1;

    // 2. Advance to next ayah inside active range
    final next = _peekNextAyah(surah, ayah);
    if (next != null) {
      unawaited(
        _startAyahInternal(
          surah: next.$1,
          ayah: next.$2,
          sessionToken: token,
          applyTestDelayIfConfigured:
              _reviewMode == QuranReviewMode.testBeforeAudio,
        ),
      );
      return;
    }

    // 3. Reached end of range: check range loop count (`0` = infinite)
    final shouldLoopRange = _rangeRepeatCount == 0 ||
        _currentRangeIteration < _rangeRepeatCount;
    if (shouldLoopRange && _repeatScope != QuranRepeatScope.continuous) {
      _currentRangeIteration++;
      unawaited(
        _startAyahInternal(
          surah: _activeRange.startSurah,
          ayah: _activeRange.startAyah,
          sessionToken: token,
          applyTestDelayIfConfigured:
              _reviewMode == QuranReviewMode.testBeforeAudio,
        ),
      );
      return;
    }

    // 4. Finished cleanly
    _isPlaying = false;
    _isPaused = false;
    _isBuffering = false;
    _isWaitingTestDelay = false;
    _activeWordIndex = null;
    notifyListeners();
  }

  Future<void> togglePlayPause({
    required int fallbackSurah,
    required int fallbackAyah,
    required int currentPage,
    bool isTajweed = false,
  }) async {
    await _ensurePlayers();
    if (_isWaitingTestDelay) {
      // Skip remaining test delay and play immediately!
      _testDelayTimer?.cancel();
      _isWaitingTestDelay = false;
      if (_activeSurah != null && _activeAyah != null) {
        await _startAyahInternal(
          surah: _activeSurah!,
          ayah: _activeAyah!,
          sessionToken: _playbackSessionToken,
          applyTestDelayIfConfigured: false,
        );
      }
      return;
    }

    if (_isPlaying) {
      await _ayahPlayer?.pause();
      _isPlaying = false;
      _isPaused = true;
      notifyListeners();
      return;
    }

    if (_isPaused && _activeSurah != null && _activeAyah != null) {
      _errorMessage = null;
      await _ayahPlayer?.resume();
      _isPlaying = true;
      _isPaused = false;
      notifyListeners();
      return;
    }

    await playFromAyah(
      surah: _activeSurah ?? fallbackSurah,
      ayah: _activeAyah ?? fallbackAyah,
      currentPage: currentPage,
      isTajweed: isTajweed,
    );
  }

  Future<void> skipToNextAyah() async {
    if (_activeSurah == null || _activeAyah == null) return;
    _testDelayTimer?.cancel();
    _singleAyahTestMode = false;
    _singleAyahTestCallback = null;
    final next = _peekNextAyah(_activeSurah!, _activeAyah!);
    if (next == null) return;
    _playbackSessionToken++;
    _currentAyahIteration = 1;
    await _startAyahInternal(
      surah: next.$1,
      ayah: next.$2,
      sessionToken: _playbackSessionToken,
      applyTestDelayIfConfigured: _reviewMode == QuranReviewMode.testBeforeAudio,
    );
  }

  Future<void> skipToPreviousAyah() async {
    if (_activeSurah == null || _activeAyah == null) return;
    _testDelayTimer?.cancel();
    _singleAyahTestMode = false;
    _singleAyahTestCallback = null;
    final prev = _peekPreviousAyah(_activeSurah!, _activeAyah!);
    if (prev == null) return;
    _playbackSessionToken++;
    _currentAyahIteration = 1;
    await _startAyahInternal(
      surah: prev.$1,
      ayah: prev.$2,
      sessionToken: _playbackSessionToken,
      applyTestDelayIfConfigured: false,
    );
  }

  Future<void> stop() async {
    _testDelayTimer?.cancel();
    _singleAyahTestMode = false;
    _singleAyahTestCallback = null;
    _playbackSessionToken++;
    try {
      await _ayahPlayer?.stop();
    } catch (_) {}
    _isPlaying = false;
    _isPaused = false;
    _isBuffering = false;
    _isWaitingTestDelay = false;
    _activeSurah = null;
    _activeAyah = null;
    _activeWordIndex = null;
    _errorMessage = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    notifyListeners();
  }

  // ─── Single Word Pronunciation (نطق الكلمة باللمس) ─────────────────────────

  /// Plays the individual pronunciation of a tapped word (`0`-based `wordIndex`)
  /// using QuranCDN word-by-word audio with local disk caching.
  Future<bool> playWord({
    required int surah,
    required int ayah,
    required int wordIndex,
    required bool isTajweed,
  }) async {
    final spokenPos = QuranWordTokenHelper.toSpokenWordPosition1Based(
      surah,
      ayah,
      wordIndex,
      isTajweed: isTajweed,
    );
    if (spokenPos == null) return false;

    await _ensurePlayers();

    // Pause continuous recitation if currently speaking so the word is heard clearly
    if (_isPlaying) {
      await _ayahPlayer?.pause();
      _isPlaying = false;
      _isPaused = true;
    }

    _speakingWord = (surah: surah, ayah: ayah, wordIndex: wordIndex);
    _isWordLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final localFile = await _localWordFile(surah, ayah, spokenPos);
      final cached = await _ensureDownloadedFile(
        url: QuranReciter.wordAudioUrl(surah, ayah, spokenPos),
        destination: localFile,
      );
      await _wordPlayer!.stop();
      await _wordPlayer!.play(DeviceFileSource(cached.path));
      _isWordLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _speakingWord = null;
      _isWordLoading = false;
      _errorMessage = _friendlyNetworkError(e);
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _testDelayTimer?.cancel();
    _ayahCompleteSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _wordCompleteSub?.cancel();
    _ayahPlayer?.dispose();
    _wordPlayer?.dispose();
    super.dispose();
  }
}
