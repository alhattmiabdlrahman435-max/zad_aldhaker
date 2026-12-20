import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/nahhas_audio_models.dart';
import '../models/quran_nahhas_page_models.dart';
import 'nahhas_audio_downloader.dart';

export '../models/nahhas_audio_models.dart';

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
  ValueChanged<int>? onPageTurnRequested;

  bool _isDownloading = false;
  bool _cancelDownloadFlag = false;
  double _downloadProgress = 0.0;
  String _downloadStatus = '';
  Directory? _baseDirCache;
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

  NahhasAyahObject? get activeAyah => (_queueIndex >= 0 && _queueIndex < _queue.length) ? _queue[_queueIndex].ayah : null;
  int? get activePage => (_queueIndex >= 0 && _queueIndex < _queue.length) ? _queue[_queueIndex].pageNumber : null;

  void setBaseDirForTest(Directory? dir) {
    _testDirOverride = dir;
    _baseDirCache = dir;
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _reciter = NahhasQaloonReciter.byId(prefs.getString(_prefReciterKey));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> configureForMushaf({
    required String mushafId,
    required List<int> rawiIndices,
    required String defaultReciterId,
  }) async {
    _activeMushafId = mushafId;
    final allowed = NahhasQaloonReciter.forRawiIndices(rawiIndices, preferredId: defaultReciterId);
    _allowedReciters = allowed;
    if (allowed.isEmpty) {
      notifyListeners();
      return;
    }
    String? savedId;
    try {
      savedId = (await SharedPreferences.getInstance()).getString('nahhas_reciter_$mushafId');
    } catch (_) {}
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
      final key = _activeMushafId != null
          ? 'nahhas_reciter_$_activeMushafId'
          : _prefReciterKey;
      await prefs.setString(key, next.id);
    } catch (_) {}
  }

  void toggleRepeatAyah() {
    _repeatAyah = !_repeatAyah;
    notifyListeners();
  }

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer();
    unawaited(p.setReleaseMode(ReleaseMode.stop));
    _stateSub = p.onPlayerStateChanged.listen((st) {
      final playing = st == PlayerState.playing;
      if (_isPlaying != playing) {
        _isPlaying = playing;
        notifyListeners();
      }
    });
    _completeSub = p.onPlayerComplete.listen((_) => unawaited(_handleComplete()));
    _player = p;
    return p;
  }

  Future<Directory> _reciterDir(String reciterId) async {
    if (_testDirOverride != null) {
      return Directory(
        '${_testDirOverride!.path}${Platform.pathSeparator}$reciterId',
      );
    }
    _baseDirCache ??= Directory(
      '${(await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}nahhas_audio',
    );
    return Directory(
      '${_baseDirCache!.path}${Platform.pathSeparator}$reciterId',
    );
  }

  Future<File> _localAyahFile(
    String reciterId,
    int surah,
    int ayahKufi,
  ) async {
    final dir = await _reciterDir(reciterId);
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    final a = ayahKufi.clamp(1, 286).toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}$s$a.mp3');
  }

  Future<File> _localSurahFile(String reciterId, int surah) async {
    final dir = await _reciterDir(reciterId);
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}$s.mp3');
  }

  Future<int> downloadedBytes(String reciterId) async {
    final dir = await _reciterDir(reciterId);
    if (!dir.existsSync()) return 0;
    var sum = 0;
    for (final e in dir.listSync()) {
      if (e is File && e.path.endsWith('.mp3')) sum += e.lengthSync();
    }
    return sum;
  }

  Future<void> deleteReciterDownloads(String reciterId) async {
    final dir = await _reciterDir(reciterId);
    if (dir.existsSync()) await dir.delete(recursive: true);
    notifyListeners();
  }

  void cancelDownload() {
    _cancelDownloadFlag = true;
  }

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

  Future<void> playAyah({required int pageNumber, required NahhasAyahObject ayah}) async {
    if (!_guardHasReciter()) return;
    _mode = NahhasPlayMode.ayahOnly;
    _activeFullSurah = null;
    if (!_reciter.isAyahByAyah) {
      final ayahReciter = _findAllowedAyahReciter();
      if (ayahReciter != null) {
        await selectReciter(ayahReciter);
      } else {
        _activeFullSurah = ayah.surah;
        await _playFullSurahFile(ayah.surah);
        return;
      }
    }
    _queue = [NahhasQueuedAyah(pageNumber: pageNumber, ayah: ayah)];
    _queueIndex = 0;
    await _playCurrentQueueItem();
  }

  Future<void> playPage({required int pageNumber, required NahhasAyahRectsData rects, int? startAtMadaniAyah}) async {
    if (!_guardHasReciter()) return;
    _mode = NahhasPlayMode.currentPage;
    _activeFullSurah = null;
    final objs = rects.ayahsOnPage(pageNumber);
    if (objs.isEmpty) return;
    if (!_reciter.isAyahByAyah) {
      final ayahReciter = _findAllowedAyahReciter();
      if (ayahReciter != null) {
        await selectReciter(ayahReciter);
      } else {
        _activeFullSurah = objs.first.surah;
        await _playFullSurahFile(objs.first.surah);
        return;
      }
    }
    _queue = objs
        .map((o) => NahhasQueuedAyah(pageNumber: pageNumber, ayah: o))
        .toList(growable: false);
    _queueIndex = 0;
    if (startAtMadaniAyah != null) {
      final idx = objs.indexWhere((o) => o.ayahMadani == startAtMadaniAyah);
      if (idx >= 0) _queueIndex = idx;
    }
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

  List<NahhasQueuedAyah> buildSurahQueue(
    int surah,
    NahhasAyahRectsData rects,
  ) {
    final out = <NahhasQueuedAyah>[];
    final seenKufi = <int>{};
    for (var p = 1; p <= rects.totalPages; p++) {
      for (final o in rects.ayahsOnPage(p)) {
        if (o.surah == surah && seenKufi.add(o.ayahKufi)) {
          out.add(NahhasQueuedAyah(pageNumber: p, ayah: o));
        }
      }
    }
    return out;
  }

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
      final local = await _localAyahFile(
        _reciter.id,
        item.ayah.surah,
        mappedAyah,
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
      final local = await _localSurahFile(_reciter.id, surah);
      if (local.existsSync() && local.lengthSync() > 1000) {
        await p.play(DeviceFileSource(local.path));
      } else {
        await p.play(UrlSource(_reciter.urlForSurah(surah)));
      }
      _isLoading = false;
      _isPlaying = true;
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
    if (_queueIndex + 1 < _queue.length) {
      _queueIndex++;
      await _playCurrentQueueItem();
    } else {
      _isPlaying = false;
      notifyListeners();
    }
  }

  Future<void> togglePauseResume() async {
    final p = _player;
    if (p == null) return;
    if (_isPlaying) {
      await p.pause();
      _isPlaying = false;
    } else {
      await p.resume();
      _isPlaying = true;
    }
    notifyListeners();
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
    _isPlaying = false;
    _isLoading = false;
    _queue = const [];
    _queueIndex = -1;
    _activeFullSurah = null;
    _error = null;
    notifyListeners();
  }

  Future<void> downloadPage({
    required int pageNumber,
    required NahhasAyahRectsData rects,
    required int fallbackSurah,
  }) async {
    if (_isDownloading) return;
    if (!_reciter.isAyahByAyah) {
      await downloadSurah(surah: fallbackSurah, rects: rects);
      return;
    }
    final objs = rects.ayahsOnPage(pageNumber);
    await _downloadAyahList(objs, 'صفحة $pageNumber');
  }

  Future<void> downloadSurah({
    required int surah,
    required NahhasAyahRectsData rects,
  }) async {
    if (_isDownloading) return;
    if (!_reciter.isAyahByAyah) {
      await _downloadSingleSurah(surah);
      return;
    }
    final queue = buildSurahQueue(surah, rects);
    await _downloadAyahList(
      queue.map((e) => e.ayah).toList(growable: false),
      'السورة $surah',
    );
  }

  Future<void> _downloadAyahList(
    List<NahhasAyahObject> ayahs,
    String label,
  ) async {
    if (ayahs.isEmpty) return;
    _isDownloading = true;
    _cancelDownloadFlag = false;
    _downloadProgress = 0.02;
    _downloadStatus = 'جاري تحميل $label...';
    _error = null;
    notifyListeners();
    try {
      await NahhasAudioDownloader.downloadAyahList(
        reciter: _reciter,
        reciterDir: await _reciterDir(_reciter.id),
        ayahs: ayahs,
        isCancelled: () => _cancelDownloadFlag,
        onProgress: (p, st) {
          _downloadProgress = p;
          _downloadStatus = st;
          notifyListeners();
        },
      );
    } catch (e) {
      _error = 'تعذّر التحميل: $e';
    } finally {
      _isDownloading = false;
      notifyListeners();
    }
  }

  Future<void> _downloadSingleSurah(int surah) async {
    _isDownloading = true;
    _cancelDownloadFlag = false;
    _downloadProgress = 0.05;
    _downloadStatus = 'جاري تحميل السورة...';
    _error = null;
    notifyListeners();
    try {
      await NahhasAudioDownloader.downloadSingleSurah(
        reciter: _reciter,
        reciterDir: await _reciterDir(_reciter.id),
        surah: surah,
        isCancelled: () => _cancelDownloadFlag,
        onProgress: (p, st) {
          _downloadProgress = p;
          _downloadStatus = st;
          notifyListeners();
        },
      );
    } catch (e) {
      _error = 'تعذّر تحميل السورة: $e';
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
