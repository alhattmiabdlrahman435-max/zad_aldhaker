import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'quran_audio_word_player.dart';

/// On-demand offline-caching audio player for Interactive Ten Qira'at spots.
/// - Strictly plays the exact URL of the selected Rawi (never substitutes Hafs).
/// - Reuses identical local cache files by stable URL key.
/// - Prevents duplicate concurrent downloads and reports per-URL progress.
/// - Supports 100% offline playback once an ayah clip is cached.
class QuranQiraatAudioService extends ChangeNotifier {
  QuranQiraatAudioService._();

  static final QuranQiraatAudioService instance = QuranQiraatAudioService._();

  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  String? _playingUrl;
  bool _isLoading = false;
  String? _errorMessage;

  final Map<String, double> _downloadProgress = <String, double>{};
  final Map<String, Future<File?>> _inFlight = <String, Future<File?>>{};
  final Set<String> _cachedUrls = <String>{};

  String? get playingUrl => _playingUrl;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  double? downloadProgressFor(String url) => _downloadProgress[url];
  bool isCachedInMemory(String url) => _cachedUrls.contains(url);

  /// Deterministic safe filename for [url] so shared URLs reuse one local file.
  static String cacheFileNameForUrl(String url) {
    int h1 = 0x811c9dc5;
    int h2 = 0x01000193;
    for (final unit in url.codeUnits) {
      h1 ^= unit;
      h1 = (h1 * 0x01000193) & 0x7fffffff;
      h2 = ((h2 * 31) + unit) & 0x7fffffff;
    }
    final cleanTail = Uri.tryParse(url)?.pathSegments.lastOrNull ?? 'clip.mp3';
    final safeTail = cleanTail.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return '${h1.toRadixString(16)}_${h2.toRadixString(16)}_$safeTail';
  }

  Future<Directory> _cacheDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'quran_packs', 'qiraat_audio'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _cacheFileFor(String url) async {
    final dir = await _cacheDir();
    return File(p.join(dir.path, cacheFileNameForUrl(url)));
  }

  Future<bool> isCachedOffline(String url) async {
    try {
      final f = await _cacheFileFor(url);
      final ok = await f.exists() && await f.length() > 1024;
      if (ok) _cachedUrls.add(url);
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Downloads [url] once (deduplicating concurrent calls) with progress updates.
  Future<File?> ensureCached(String url) {
    final existing = _inFlight[url];
    if (existing != null) return existing;
    final fut = _downloadToCache(url);
    _inFlight[url] = fut;
    fut.whenComplete(() => _inFlight.remove(url));
    return fut;
  }

  Future<File?> _downloadToCache(String url) async {
    final target = await _cacheFileFor(url);
    if (await target.exists() && await target.length() > 1024) {
      _cachedUrls.add(url);
      notifyListeners();
      return target;
    }

    _downloadProgress[url] = 0.05;
    _errorMessage = null;
    notifyListeners();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    File? tmp;
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'ZadAlDhaker/1.0');
      final resp = await req.close().timeout(const Duration(seconds: 25));
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        throw HttpException('HTTP ${resp.statusCode}');
      }
      final total = resp.contentLength;
      final builder = BytesBuilder(copy: false);
      int received = 0;
      await for (final chunk in resp.timeout(const Duration(seconds: 30))) {
        builder.add(chunk);
        received += chunk.length;
        if (total > 0) {
          _downloadProgress[url] = (received / total).clamp(0.05, 0.98);
          notifyListeners();
        }
      }
      final bytes = builder.takeBytes();
      if (bytes.length <= 1024) {
        throw const FormatException('Audio file too small');
      }
      tmp = File('${target.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(target.path);
      _cachedUrls.add(url);
      _downloadProgress.remove(url);
      notifyListeners();
      return target;
    } catch (_) {
      if (tmp != null && await tmp.exists()) {
        try {
          await tmp.delete();
        } catch (_) {}
      }
      _downloadProgress.remove(url);
      _errorMessage = 'تعذر حفظ التلاوة محلياً — تحقق من الاتصال بالإنترنت.';
      notifyListeners();
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> togglePlay(String url) async {
    if (_playingUrl == url) {
      await stop();
      return;
    }
    _playingUrl = url;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (_player == null) {
        _player = AudioPlayer();
        await _player!.setAudioContext(
          QuranWordAudioPlayer.buildPlaybackAudioContext(),
        );
        _completeSub = _player!.onPlayerComplete.listen((_) {
          _playingUrl = null;
          _isLoading = false;
          notifyListeners();
        });
      } else {
        await _player!.stop();
      }

      final localFile = await _cacheFileFor(url);
      if (await localFile.exists() && await localFile.length() > 1024) {
        _cachedUrls.add(url);
        await _player!.play(DeviceFileSource(localFile.path));
      } else {
        await _player!.play(UrlSource(url));
        unawaited(ensureCached(url));
      }
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _playingUrl = null;
      _isLoading = false;
      _errorMessage = 'تعذر تشغيل التلاوة — تحقق من الاتصال أو احفظها دون إنترنت.';
      notifyListeners();
    }
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
    _playingUrl = null;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _completeSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
