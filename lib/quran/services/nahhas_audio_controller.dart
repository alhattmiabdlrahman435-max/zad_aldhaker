import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/nahhas_audio_models.dart';
import '../models/nahhas_hifz_loop_config.dart';
import '../models/quran_nahhas_page_models.dart';
import 'nahhas_audio_downloader.dart';
import 'nahhas_media_session_bridge.dart';

export '../models/nahhas_audio_models.dart';
export '../models/nahhas_hifz_loop_config.dart';

/// Independent Section 3 audio playback & offline download controller for Qaloon.
/// Stores audio under `ApplicationDocumentsDirectory/nahhas_audio/<reciterId>/`.
class NahhasAudioController extends ChangeNotifier {
  NahhasAudioController._();
  static final NahhasAudioController instance = NahhasAudioController._();

  static const String _prefReciterKey = 'nahhas_qaloon_reciter_id';

  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  StreamSubscription<PlayerState>? _stateSub;

  NahhasQaloonReciter _reciter = NahhasQaloonReciter.hudhaifyQaloonAyah;
  List<NahhasQaloonReciter> _allowedReciters = NahhasQaloonReciter.all;
  String? _activeMushafId;
  NahhasPlayMode _mode = NahhasPlayMode.ayahOnly;
  bool _repeatAyah = false;
  bool _isPlaying = false;
  bool _isLoading = false;
  String? _error;

  List<NahhasQueuedAyah> _queue = const [];
  int _queueIndex = -1;
  int? _activeFullSurah;
  NahhasHifzLoopConfig? _hifzConfig;
  int _currentAyahRep = 1;
  int _currentRangeRep = 1;
  ValueChanged<int>? onPageTurnRequested;

  bool _isDownloading = false;
  bool _cancelDownloadFlag = false;
  double _downloadProgress = 0.0;
  String _downloadStatus = '';
  Directory? _testDirOverride;

  NahhasQaloonReciter get reciter => _reciter;
  List<NahhasQaloonReciter> get allowedReciters => _allowedReciters;
  NahhasPlayMode get mode => _mode;
  bool get repeatAyah => _repeatAyah;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get hasActiveSession =>
      _isPlaying || _isLoading || _queueIndex >= 0 || _activeFullSurah != null;
  String? get error => _error;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  String get downloadStatus => _downloadStatus;
  int? get activeFullSurah => _activeFullSurah;
  NahhasHifzLoopConfig? get hifzConfig => _hifzConfig;
  String? get hifzBadge => (_mode == NahhasPlayMode.hifzRange && _hifzConfig != null)
      ? _hifzConfig!.progressBadge(currentAyahRep: _currentAyahRep, currentRangeRep: _currentRangeRep)
      : null;

  NahhasAyahObject? get activeAyah => (_queueIndex >= 0 && _queueIndex < _queue.length) ? _queue[_queueIndex].ayah : null;
  int? get activePage => (_queueIndex >= 0 && _queueIndex < _queue.length) ? _queue[_queueIndex].pageNumber : null;

  void setBaseDirForTest(Directory? dir) => _testDirOverride = dir;

  Future<void> init() async {
    try {
      _reciter = NahhasQaloonReciter.byId((await SharedPreferences.getInstance()).getString(_prefReciterKey));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> configureForMushaf({required String mushafId, required List<int> rawiIndices, required String defaultReciterId}) async {
    _activeMushafId = mushafId;
    final allowed = NahhasQaloonReciter.forRawiIndices(rawiIndices, preferredId: defaultReciterId);
    _allowedReciters = allowed;
    if (allowed.isEmpty) { notifyListeners(); return; }
    String? savedId;
    try { savedId = (await SharedPreferences.getInstance()).getString('nahhas_reciter_$mushafId'); } catch (_) {}
    _reciter = (savedId != null && allowed.any((r) => r.id == savedId))
        ? allowed.firstWhere((r) => r.id == savedId)
        : allowed.any((r) => r.isAyahByAyah)
            ? allowed.firstWhere((r) => r.isAyahByAyah)
            : allowed.any((r) => r.id == defaultReciterId)
                ? allowed.firstWhere((r) => r.id == defaultReciterId)
                : allowed.first;
    notifyListeners();
  }

  Future<void> selectReciter(NahhasQaloonReciter next) async {
    if (_reciter.id == next.id) return;
    _reciter = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeMushafId != null ? 'nahhas_reciter_$_activeMushafId' : _prefReciterKey, next.id);
    } catch (_) {}
  }

  void toggleRepeatAyah() { _repeatAyah = !_repeatAyah; notifyListeners(); }

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    NahhasMediaSessionBridge.instance.attach(
      onPlay: () => unawaited(resumePlayback()),
      onPause: () => unawaited(pausePlayback()),
      onNext: () => unawaited(skipToNext()),
      onPrevious: () => unawaited(skipToPrevious()),
      onStop: () => unawaited(stop()),
    );
    final p = AudioPlayer();
    unawaited(p.setReleaseMode(ReleaseMode.stop));
    unawaited(p.setAudioContext(AudioContext(
      android: AudioContextAndroid(
        stayAwake: true,
        audioFocus: AndroidAudioFocus.gain,
        contentType: AndroidContentType.speech,
        usageType: AndroidUsageType.media,
      ),
    )));
    _stateSub = p.onPlayerStateChanged.listen((st) {
      final playing = st == PlayerState.playing;
      if (_isPlaying != playing) {
        _isPlaying = playing;
        _syncMediaSession();
        notifyListeners();
      }
    });
    _completeSub = p.onPlayerComplete.listen((_) => unawaited(_handleComplete()));
    _player = p;
    return p;
  }

  void _syncMediaSession() {
    if (!hasActiveSession) {
      unawaited(NahhasMediaSessionBridge.instance.stop());
      return;
    }
    final a = activeAyah;
    unawaited(NahhasMediaSessionBridge.instance.update(
      surah: a?.surah ?? _activeFullSurah,
      ayah: a?.ayahMadani,
      reciterName: _reciter.nameAr,
      playing: _isPlaying,
      canSkip: _queue.length > 1,
      extraBadge: hifzBadge,
    ));
  }

  Future<int> downloadedBytes(String reciterId) =>
      NahhasAudioDownloader.downloadedBytes(reciterId, override: _testDirOverride);

  Future<void> deleteReciterDownloads(String reciterId) async {
    await NahhasAudioDownloader.deleteReciterDownloads(reciterId, override: _testDirOverride);
    notifyListeners();
  }

  void cancelDownload() => _cancelDownloadFlag = true;

  NahhasQaloonReciter? _findAllowedAyahReciter() {
    for (final r in _allowedReciters) {
      if (r.isAyahByAyah) return r;
    }
    return null;
  }

  bool _guardHasReciter() {
    if (_allowedReciters.isNotEmpty) return true;
    _error = 'لا تتوفر تلاوة صوتية موثّقة لهذه الرواية حالياً';
    notifyListeners();
    return false;
  }

  /// Ensures an ayah-by-ayah reciter is active; returns false if fell back to full surah.
  Future<bool> _ensureAyahReciterOrFallback(int? fallbackSurah) async {
    if (_reciter.isAyahByAyah) return true;
    final ayahReciter = _findAllowedAyahReciter();
    if (ayahReciter != null) {
      await selectReciter(ayahReciter);
      return true;
    }
    if (fallbackSurah != null) {
      _activeFullSurah = fallbackSurah;
      await _playFullSurahFile(fallbackSurah);
    }
    return false;
  }

  Future<void> playAyah({required int pageNumber, required NahhasAyahObject ayah}) async {
    if (!_guardHasReciter()) return;
    _mode = NahhasPlayMode.ayahOnly;
    _activeFullSurah = null;
    if (!await _ensureAyahReciterOrFallback(ayah.surah)) return;
    _queue = [NahhasQueuedAyah(pageNumber: pageNumber, ayah: ayah)];
    _queueIndex = 0;
    await _playCurrentQueueItem();
  }

  Future<void> playPage({required int pageNumber, required NahhasAyahRectsData rects, int? startAtMadaniAyah}) async {
    if (!_guardHasReciter()) return;
    _mode = NahhasPlayMode.currentPage;
    _activeFullSurah = null;
    final objs = rects.ayahsOnPage(pageNumber);
    if (objs.isEmpty || !await _ensureAyahReciterOrFallback(objs.first.surah)) return;
    _queue = objs.map((o) => NahhasQueuedAyah(pageNumber: pageNumber, ayah: o)).toList(growable: false);
    final idx = startAtMadaniAyah == null ? -1 : objs.indexWhere((o) => o.ayahMadani == startAtMadaniAyah);
    _queueIndex = idx >= 0 ? idx : 0;
    await _playCurrentQueueItem();
  }

  Future<void> playSurah({required int surah, required NahhasAyahRectsData rects, int? startAtMadaniAyah}) async {
    if (!_guardHasReciter()) return;
    _mode = NahhasPlayMode.fullSurah;
    _error = null;
    if (!_reciter.isAyahByAyah) {
      _queue = const [];
      _queueIndex = -1;
      _activeFullSurah = surah;
      await _playFullSurahFile(surah);
      return;
    }
    _activeFullSurah = null;
    final items = buildSurahQueue(surah, rects);
    if (items.isEmpty) return;
    _queue = items;
    _queueIndex = 0;
    if (startAtMadaniAyah != null) {
      final idx = items.indexWhere(
        (e) => e.ayah.ayahMadani == startAtMadaniAyah,
      );
      if (idx >= 0) _queueIndex = idx;
    }
    await _playCurrentQueueItem();
  }

  Future<void> playHifzRange({required NahhasHifzLoopConfig config, required NahhasAyahRectsData rects}) async {
    if (!_guardHasReciter()) return;
    if (!await _ensureAyahReciterOrFallback(null)) {
      _error = 'مُكرّر الحفظ يتطلب قارئاً بنظام الآيات (المتوفر لهذه الرواية سورة كاملة فقط)';
      notifyListeners();
      return;
    }
    final items = config.buildRangeQueue(rects);
    if (items.isEmpty) return;
    _mode = NahhasPlayMode.hifzRange;
    _activeFullSurah = null;
    _hifzConfig = config;
    _currentAyahRep = 1;
    _currentRangeRep = 1;
    _queue = items;
    _queueIndex = 0;
    await _playCurrentQueueItem();
  }

  List<NahhasQueuedAyah> buildSurahQueue(int surah, NahhasAyahRectsData rects) =>
      NahhasAudioDownloader.buildSurahQueue(surah, rects);

  Future<void> _playCurrentQueueItem() async {
    if (_queueIndex < 0 || _queueIndex >= _queue.length) return;
    final item = _queue[_queueIndex];
    _isLoading = true;
    _error = null;
    onPageTurnRequested?.call(item.pageNumber);
    notifyListeners();

    try {
      final p = _ensurePlayer();
      await p.stop();
      final mappedAyah = _reciter.ayahNumberFor(item.ayah);
      final local = await NahhasAudioDownloader.localAyahFile(
        _reciter.id,
        item.ayah.surah,
        mappedAyah,
        override: _testDirOverride,
      );
      if (local.existsSync() && local.lengthSync() > 500) {
        await p.play(DeviceFileSource(local.path));
      } else {
        await p.play(
          UrlSource(_reciter.urlForAyah(item.ayah.surah, mappedAyah)),
        );
      }
      _isLoading = false;
      _isPlaying = true;
      _syncMediaSession();
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _isPlaying = false;
      _error = 'تعذّر تشغيل التلاوة: $e';
      notifyListeners();
    }
  }

  Future<void> _playFullSurahFile(int surah) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final p = _ensurePlayer();
      await p.stop();
      final local = await NahhasAudioDownloader.localSurahFile(
        _reciter.id,
        surah,
        override: _testDirOverride,
      );
      if (local.existsSync() && local.lengthSync() > 1000) {
        await p.play(DeviceFileSource(local.path));
      } else {
        await p.play(UrlSource(_reciter.urlForSurah(surah)));
      }
      _isLoading = false;
      _isPlaying = true;
      _syncMediaSession();
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _isPlaying = false;
      _error = 'تعذّر تشغيل تلاوة السورة: $e';
      notifyListeners();
    }
  }

  Future<void> _handleComplete() async {
    if (_activeFullSurah != null) {
      _isPlaying = false;
      notifyListeners();
      return;
    }
    if (_mode == NahhasPlayMode.ayahOnly) {
      if (_repeatAyah && _queueIndex >= 0) {
        await _playCurrentQueueItem();
      } else {
        _isPlaying = false;
        notifyListeners();
      }
      return;
    }
    if (_mode == NahhasPlayMode.hifzRange && _hifzConfig != null) {
      final next = _hifzConfig!.nextStep(
        queueIndex: _queueIndex,
        queueLength: _queue.length,
        ayahRep: _currentAyahRep,
        rangeRep: _currentRangeRep,
      );
      if (next != null) {
        _queueIndex = next.queueIndex;
        _currentAyahRep = next.ayahRep;
        _currentRangeRep = next.rangeRep;
        await _playCurrentQueueItem();
      } else {
        _isPlaying = false;
        _syncMediaSession();
        notifyListeners();
      }
      return;
    }
    if (_queueIndex + 1 < _queue.length) {
      _queueIndex++;
      await _playCurrentQueueItem();
    } else {
      _isPlaying = false;
      notifyListeners();
    }
  }

  Future<void> pausePlayback() async {
    if (!_isPlaying) return;
    await _player?.pause();
    _isPlaying = false;
    _syncMediaSession();
    notifyListeners();
  }

  Future<void> resumePlayback() async {
    if (_isPlaying) return;
    await _player?.resume();
    _isPlaying = true;
    _syncMediaSession();
    notifyListeners();
  }

  Future<void> skipToNext() async {
    if (_queueIndex + 1 < _queue.length) {
      _currentAyahRep = 1;
      _queueIndex++;
      await _playCurrentQueueItem();
    }
  }

  Future<void> skipToPrevious() async {
    if (_queueIndex > 0) {
      _currentAyahRep = 1;
      _queueIndex--;
      await _playCurrentQueueItem();
    }
  }

  Future<void> togglePauseResume() async {
    if (_player == null) return;
    if (_isPlaying) {
      await pausePlayback();
    } else {
      await resumePlayback();
    }
  }

  Future<void> stop() async {
    try { await _player?.stop(); } catch (_) {}
    _isPlaying = false;
    _isLoading = false;
    _queue = const [];
    _queueIndex = -1;
    _activeFullSurah = null;
    _hifzConfig = null;
    _currentAyahRep = 1;
    _currentRangeRep = 1;
    _error = null;
    unawaited(NahhasMediaSessionBridge.instance.stop());
    notifyListeners();
  }

  Future<void> downloadPage({
    required int pageNumber,
    required NahhasAyahRectsData rects,
    required int fallbackSurah,
  }) =>
      _runDownload(
        'جاري تحميل صفحة $pageNumber...',
        (dir, onP) => !_reciter.isAyahByAyah
            ? NahhasAudioDownloader.downloadSingleSurah(
                reciter: _reciter, reciterDir: dir, surah: fallbackSurah,
                isCancelled: () => _cancelDownloadFlag, onProgress: onP,
              )
            : NahhasAudioDownloader.downloadAyahList(
                reciter: _reciter, reciterDir: dir, ayahs: rects.ayahsOnPage(pageNumber),
                isCancelled: () => _cancelDownloadFlag, onProgress: onP,
              ),
      );

  Future<void> downloadSurah({required int surah, required NahhasAyahRectsData rects}) =>
      _runDownload(
        'جاري تحميل السورة $surah...',
        (dir, onP) => !_reciter.isAyahByAyah
            ? NahhasAudioDownloader.downloadSingleSurah(
                reciter: _reciter, reciterDir: dir, surah: surah,
                isCancelled: () => _cancelDownloadFlag, onProgress: onP,
              )
            : NahhasAudioDownloader.downloadAyahList(
                reciter: _reciter, reciterDir: dir,
                ayahs: buildSurahQueue(surah, rects).map((e) => e.ayah).toList(growable: false),
                isCancelled: () => _cancelDownloadFlag, onProgress: onP,
              ),
      );

  Future<void> _runDownload(
    String initialStatus,
    Future<void> Function(Directory dir, void Function(double, String) onProgress) task,
  ) async {
    if (_isDownloading) return;
    _isDownloading = true;
    _cancelDownloadFlag = false;
    _downloadProgress = 0.03;
    _downloadStatus = initialStatus;
    _error = null;
    notifyListeners();
    try {
      final dir = await NahhasAudioDownloader.reciterDir(_reciter.id, override: _testDirOverride);
      await task(dir, (p, st) {
        _downloadProgress = p;
        _downloadStatus = st;
        notifyListeners();
      });
    } catch (e) {
      _error = 'تعذّر التحميل: $e';
    } finally {
      _isDownloading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _completeSub?.cancel();
    _stateSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
