import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/quran_riwayah_mushaf_models.dart';
import 'quran_audio_word_player.dart';
import 'quran_riwayah_mushaf_store.dart';

/// Dedicated offline-capable audio service for non-Hafs Riwayat.
/// Keeps Hafs `QuranAudioService` completely untouched while providing
/// single-ayah, surah, and range playback, repeat, speed, offline MP3 cache,
/// and per-Riwayah last-listened position persistence.
class QuranRiwayahAudioService extends ChangeNotifier {
  QuranRiwayahAudioService._();

  static final QuranRiwayahAudioService instance = QuranRiwayahAudioService._();

  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;

  RiwayahMushafMeta? _activeMeta;
  RiwayahAyah? _activeAyah;
  int? _rangeEndAyah;
  int _repeatCount = 1; // 1 = once, 0 = infinite
  int _currentRepeatIndex = 0;
  double _playbackSpeed = 1.0;
  bool _isPlaying = false;
  bool _isLoading = false;
  String? _errorMessage;
  double? _surahDownloadProgress;
  bool _cancelSurahDownload = false;

  /// Optional callback invoked when continuous playback advances to a new ayah.
  void Function(RiwayahAyah ayah)? onAyahChanged;

  /// Optional callback invoked when bounded range playback (`rangeEndAyah`) finishes.
  VoidCallback? onRangeCompleted;

  RiwayahMushafMeta? get activeMeta => _activeMeta;
  RiwayahAyah? get activeAyah => _activeAyah;
  int? get activeMushafId => _activeMeta?.mushafId;
  int? get activeSurah => _activeAyah?.surah;
  int? get activeAyahNumber => _activeAyah?.number;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get hasActiveSession => _activeAyah != null && (_isPlaying || _isLoading);
  String? get errorMessage => _errorMessage;
  int get repeatCount => _repeatCount;
  double get playbackSpeed => _playbackSpeed;
  double? get surahDownloadProgress => _surahDownloadProgress;

  bool isPlayingAyah(int mushafId, int surah, int number) =>
      hasActiveSession &&
      _activeMeta?.mushafId == mushafId &&
      _activeAyah?.surah == surah &&
      _activeAyah?.number == number;

  Future<Directory> _audioDir(int mushafId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(
      p.join(docs.path, 'quran_packs', 'riwayah_audio', '$mushafId'),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _ayahFile(int mushafId, int surah, int number) async {
    final dir = await _audioDir(mushafId);
    final s = surah.toString().padLeft(3, '0');
    final a = number.toString().padLeft(3, '0');
    return File(p.join(dir.path, '$s$a.mp3'));
  }

  Future<bool> isAyahCachedOffline(int mushafId, int surah, int number) async {
    final f = await _ayahFile(mushafId, surah, number);
    return await f.exists() && await f.length() > 1024;
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed.clamp(0.75, 1.5);
    try {
      await _player?.setPlaybackRate(_playbackSpeed);
    } catch (_) {}
    notifyListeners();
  }

  void cyclePlaybackSpeed() {
    const speeds = [0.75, 1.0, 1.25, 1.5];
    final idx = speeds.indexOf(_playbackSpeed);
    final next = speeds[(idx + 1) % speeds.length];
    unawaited(setPlaybackSpeed(next));
  }

  void cycleRepeatCount() {
    const counts = [1, 2, 3, 5, 0];
    final idx = counts.indexOf(_repeatCount);
    _repeatCount = counts[(idx + 1) % counts.length];
    _currentRepeatIndex = 0;
    notifyListeners();
  }

  String get repeatLabelAr =>
      _repeatCount == 0 ? 'تكرار ∞' : 'تكرار $_repeatCount×';

  Future<void> playAyah(
    RiwayahMushafMeta meta,
    RiwayahAyah ayah, {
    int? rangeEndAyah,
  }) async {
    if (isPlayingAyah(meta.mushafId, ayah.surah, ayah.number) &&
        rangeEndAyah == _rangeEndAyah) {
      await stop();
      return;
    }

    _activeMeta = meta;
    _activeAyah = ayah;
    _rangeEndAyah = rangeEndAyah;
    _currentRepeatIndex = 0;
    _isLoading = true;
    _isPlaying = false;
    _errorMessage = null;
    notifyListeners();

    await _saveLastListened(meta.mushafId, ayah.surah, ayah.number);
    await _startPlaybackInternal(meta, ayah);
  }

  Future<void> _startPlaybackInternal(
    RiwayahMushafMeta meta,
    RiwayahAyah ayah,
  ) async {
    try {
      if (_player == null) {
        _player = AudioPlayer();
        await _player!.setAudioContext(
          QuranWordAudioPlayer.buildPlaybackAudioContext(),
        );
      } else {
        await _player!.stop();
      }
      await _completeSub?.cancel();
      _completeSub = _player!.onPlayerComplete.listen((_) {
        unawaited(_handleAyahComplete());
      });

      final localFile = await _ayahFile(meta.mushafId, ayah.surah, ayah.number);
      if (await localFile.exists() && await localFile.length() > 1024) {
        await _player!.play(DeviceFileSource(localFile.path));
      } else {
        final url = ayah.audioUrl(meta.audioBaseUrl);
        await _player!.play(UrlSource(url));
        // Cache in background for offline replay
        unawaited(_downloadAyahToCache(url, localFile));
      }

      try {
        await _player!.setPlaybackRate(_playbackSpeed);
      } catch (_) {}

      _isLoading = false;
      _isPlaying = true;
      notifyListeners();
    } catch (_) {
      _isLoading = false;
      _isPlaying = false;
      _errorMessage =
          'تعذر تشغيل تلاوة ${meta.rawiNameAr} — تحقق من الإنترنت أو نزّل السورة للعمل دون اتصال.';
      notifyListeners();
    }
  }

  Future<void> _handleAyahComplete() async {
    final meta = _activeMeta;
    final current = _activeAyah;
    if (meta == null || current == null) return;

    if (_repeatCount == 0 || _currentRepeatIndex + 1 < _repeatCount) {
      _currentRepeatIndex++;
      await _startPlaybackInternal(meta, current);
      return;
    }

    _currentRepeatIndex = 0;
    if (_rangeEndAyah != null && current.number >= _rangeEndAyah!) {
      final cb = onRangeCompleted;
      await stop();
      cb?.call();
      return;
    }

    final next = _findNextAyah(current);
    if (next == null) {
      await stop();
      return;
    }
    _activeAyah = next;
    _isLoading = true;
    notifyListeners();
    onAyahChanged?.call(next);
    await _saveLastListened(meta.mushafId, next.surah, next.number);
    await _startPlaybackInternal(meta, next);
  }

  RiwayahAyah? _findNextAyah(RiwayahAyah current) {
    final store = QuranRiwayahMushafStore.instance;
    final surahList = store.getSurahAyahs(current.surah);
    final idx = surahList.indexWhere((a) => a.number == current.number);
    if (idx >= 0 && idx + 1 < surahList.length) {
      return surahList[idx + 1];
    }
    if (_rangeEndAyah == null && current.surah < 114) {
      final nextSurah = store.getSurahAyahs(current.surah + 1);
      if (nextSurah.isNotEmpty) return nextSurah.first;
    }
    return null;
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
    _isPlaying = false;
    _isLoading = false;
    _activeAyah = null;
    _rangeEndAyah = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Downloads all ayahs of [surah] for [meta] into local offline storage.
  Future<bool> downloadSurahOffline(RiwayahMushafMeta meta, int surah) async {
    if (_surahDownloadProgress != null) return false;
    final ayahs = QuranRiwayahMushafStore.instance.getSurahAyahs(surah);
    if (ayahs.isEmpty) return false;

    _cancelSurahDownload = false;
    _surahDownloadProgress = 0.01;
    notifyListeners();

    int done = 0;
    int failed = 0;
    for (final a in ayahs) {
      if (_cancelSurahDownload) break;
      final file = await _ayahFile(meta.mushafId, a.surah, a.number);
      if (await file.exists() && await file.length() > 1024) {
        done++;
      } else {
        final ok = await _downloadAyahToCache(
          a.audioUrl(meta.audioBaseUrl),
          file,
        );
        if (ok) {
          done++;
        } else {
          failed++;
        }
      }
      _surahDownloadProgress = ((done + failed) / ayahs.length).clamp(0.01, 0.99);
      notifyListeners();
    }

    final cancelled = _cancelSurahDownload;
    _surahDownloadProgress = null;
    _cancelSurahDownload = false;
    notifyListeners();
    return !cancelled && failed == 0 && done == ayahs.length;
  }

  void cancelSurahDownload() {
    _cancelSurahDownload = true;
  }

  Future<bool> _downloadAyahToCache(String url, File target) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    File? tmp;
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'ZadAlDhaker/1.0');
      final resp = await req.close().timeout(const Duration(seconds: 25));
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return false;
      }
      final bytes = await resp
          .fold<BytesBuilder>(BytesBuilder(copy: false), (b, c) => b..add(c))
          .timeout(const Duration(seconds: 35));
      final data = bytes.takeBytes();
      if (data.length < 1024) return false;
      tmp = File('${target.path}.tmp');
      await tmp.writeAsBytes(data, flush: true);
      await tmp.rename(target.path);
      return true;
    } catch (_) {
      if (tmp != null && await tmp.exists()) {
        try {
          await tmp.delete();
        } catch (_) {}
      }
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _saveLastListened(int mushafId, int surah, int ayah) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('riwayah_audio_last_$mushafId', '$surah:$ayah');
    } catch (_) {}
  }

  Future<({int surah, int ayah})?> loadLastListened(int mushafId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('riwayah_audio_last_$mushafId');
      if (raw == null) return null;
      final parts = raw.split(':');
      if (parts.length != 2) return null;
      final s = int.tryParse(parts[0]);
      final a = int.tryParse(parts[1]);
      if (s == null || a == null) return null;
      return (surah: s, ayah: a);
    } catch (_) {
      return null;
    }
  }
}
