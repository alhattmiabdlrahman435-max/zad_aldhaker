import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import 'quran_audio_helpers.dart';

/// Manages offline MP3 caching and batch Surah/Page downloads for [QuranAudioService].
class QuranAudioCacheManager {
  final VoidCallback onChanged;

  Directory? _baseCacheDir;
  QuranAudioDownloadProgress? _downloadProgress;
  bool _cancelDownloadRequested = false;

  QuranAudioCacheManager({required this.onChanged});

  QuranAudioDownloadProgress? get downloadProgress => _downloadProgress;

  Future<Directory> getAudioCacheRoot() async {
    if (_baseCacheDir != null) return _baseCacheDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'quran_audio'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _baseCacheDir = dir;
    return dir;
  }

  Future<File> localAyahFile(
    QuranReciter reciter,
    int surah,
    int ayah,
  ) async {
    final root = await getAudioCacheRoot();
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    final dir = Directory(p.join(root.path, reciter.id));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, '$s$a.mp3'));
  }

  Future<File> localWordFile(int surah, int ayah, int wordPos1Based) async {
    final root = await getAudioCacheRoot();
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    final w = wordPos1Based.toString().padLeft(3, '0');
    final dir = Directory(p.join(root.path, 'wbw'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, '${s}_${a}_$w.mp3'));
  }

  Future<bool> isSurahDownloaded(
    int surahNumber, {
    required String defaultReciterId,
    String? reciterId,
  }) async {
    try {
      final rec = QuranReciter.byId(reciterId ?? defaultReciterId);
      final root = await getAudioCacheRoot();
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

  Future<bool> isPageDownloaded(
    int pageNumber, {
    required String defaultReciterId,
    String? reciterId,
  }) async {
    try {
      final rec = QuranReciter.byId(reciterId ?? defaultReciterId);
      final range = QuranAyahRange.forPage(pageNumber);
      for (final (s, a) in range.expandAyahs()) {
        final f = await localAyahFile(rec, s, a);
        if (!await f.exists() || await f.length() < 256) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<File> ensureDownloadedFile({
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

  Future<bool> downloadSurah(
    int surahNumber, {
    required QuranReciter reciter,
    String? surahNameAr,
  }) async {
    if (_downloadProgress?.isDownloading == true) return false;
    final ayahs = QuranAyahRange.forSurah(surahNumber).expandAyahs();
    return _runBatchDownload(
      reciter: reciter,
      ayahs: ayahs,
      labelAr: surahNameAr != null ? 'سورة $surahNameAr' : 'السورة $surahNumber',
      surahNumber: surahNumber,
    );
  }

  Future<bool> downloadPage(
    int pageNumber, {
    required QuranReciter reciter,
  }) async {
    if (_downloadProgress?.isDownloading == true) return false;
    final ayahs = QuranAyahRange.forPage(pageNumber).expandAyahs();
    return _runBatchDownload(
      reciter: reciter,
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
    onChanged();

    try {
      int done = 0;
      for (final (s, a) in ayahs) {
        if (_cancelDownloadRequested) {
          _downloadProgress = null;
          onChanged();
          return false;
        }
        final dest = await localAyahFile(reciter, s, a);
        await ensureDownloadedFile(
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
        onChanged();
      }
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (_downloadProgress != null && !_downloadProgress!.isDownloading) {
          _downloadProgress = null;
          onChanged();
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
      onChanged();
      return false;
    }
  }

  void cancelDownload() {
    _cancelDownloadRequested = true;
  }

  Future<void> prefetchAyahSilently(
    QuranReciter reciter,
    int surah,
    int ayah,
  ) async {
    try {
      final dest = await localAyahFile(reciter, surah, ayah);
      if (await dest.exists() && await dest.length() >= 256) return;
      await ensureDownloadedFile(
        url: reciter.ayahAudioUrl(surah, ayah),
        destination: dest,
      );
    } catch (_) {}
  }

  String friendlyNetworkError(Object error) {
    final msg = error.toString();
    if (msg.contains('CERTIFICATE_VERIFY_FAILED') ||
        msg.contains('HandshakeException')) {
      return 'تعذر التحقق من شهادة الأمان — يرجى ضبط تاريخ ووقت الجهاز على التاريخ الصحيح لتشغيل التلاوات عبر الإنترنت.';
    }
    return 'تعذر تشغيل التلاوة — تحقق من الاتصال بالإنترنت أو قم بتحميل السورة مسبقاً.';
  }

  Future<Source> resolveAyahSource(
    QuranReciter reciter,
    int surah,
    int ayah,
  ) async {
    final localFile = await localAyahFile(reciter, surah, ayah);
    if (await localFile.exists() && await localFile.length() >= 256) {
      return DeviceFileSource(localFile.path);
    }
    final cached = await ensureDownloadedFile(
      url: reciter.ayahAudioUrl(surah, ayah),
      destination: localFile,
    );
    return DeviceFileSource(cached.path);
  }
}
