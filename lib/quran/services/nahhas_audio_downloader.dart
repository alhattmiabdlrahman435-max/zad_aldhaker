import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/nahhas_audio_models.dart';
import '../models/quran_nahhas_page_models.dart';

/// Pure HTTP offline audio downloader & cache path helper for Section 3.
class NahhasAudioDownloader {
  const NahhasAudioDownloader._();

  static Directory? _baseDirCache;

  static Future<Directory> reciterDir(String reciterId, {Directory? override}) async {
    if (override != null) {
      return Directory('${override.path}${Platform.pathSeparator}$reciterId');
    }
    _baseDirCache ??= Directory(
      '${(await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}nahhas_audio',
    );
    return Directory('${_baseDirCache!.path}${Platform.pathSeparator}$reciterId');
  }

  static Future<File> localAyahFile(String reciterId, int surah, int mappedAyah, {Directory? override}) async {
    final dir = await reciterDir(reciterId, override: override);
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    final a = mappedAyah.clamp(1, 286).toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}$s$a.mp3');
  }

  static Future<File> localSurahFile(String reciterId, int surah, {Directory? override}) async {
    final dir = await reciterDir(reciterId, override: override);
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}$s.mp3');
  }

  static Future<int> downloadedBytes(String reciterId, {Directory? override}) async {
    final dir = await reciterDir(reciterId, override: override);
    if (!dir.existsSync()) return 0;
    var sum = 0;
    for (final e in dir.listSync()) {
      if (e is File && e.path.endsWith('.mp3')) sum += e.lengthSync();
    }
    return sum;
  }

  static Future<void> deleteReciterDownloads(String reciterId, {Directory? override}) async {
    final dir = await reciterDir(reciterId, override: override);
    if (dir.existsSync()) await dir.delete(recursive: true);
  }

  static List<NahhasQueuedAyah> buildSurahQueue(int surah, NahhasAyahRectsData rects) {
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

  static Future<void> downloadAyahList({
    required NahhasQaloonReciter reciter,
    required Directory reciterDir,
    required List<NahhasAyahObject> ayahs,
    required bool Function() isCancelled,
    required void Function(double progress, String status) onProgress,
  }) async {
    await reciterDir.create(recursive: true);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      for (var i = 0; i < ayahs.length; i++) {
        if (isCancelled()) {
          onProgress((i / ayahs.length).clamp(0.0, 1.0), 'تم إلغاء التحميل');
          break;
        }
        final a = ayahs[i];
        final mappedAyah = reciter.ayahNumberFor(a);
        final s = a.surah.clamp(1, 114).toString().padLeft(3, '0');
        final m = mappedAyah.clamp(1, 286).toString().padLeft(3, '0');
        final dst = File('${reciterDir.path}${Platform.pathSeparator}$s$m.mp3');
        if (!dst.existsSync() || dst.lengthSync() < 500) {
          final req = await client.getUrl(
            Uri.parse(reciter.urlForAyah(a.surah, mappedAyah)),
          );
          final res = await req.close();
          if (res.statusCode == HttpStatus.ok) {
            final bytes = await consolidateHttpClientResponseBytes(res);
            await dst.writeAsBytes(bytes, flush: false);
          }
        }
        onProgress((i + 1) / ayahs.length, 'تم تحميل ${i + 1} / ${ayahs.length} آية');
      }
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> downloadSingleSurah({
    required NahhasQaloonReciter reciter,
    required Directory reciterDir,
    required int surah,
    required bool Function() isCancelled,
    required void Function(double progress, String status) onProgress,
  }) async {
    await reciterDir.create(recursive: true);
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    final dst = File('${reciterDir.path}${Platform.pathSeparator}$s.mp3');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(reciter.urlForSurah(surah)));
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      final total = res.contentLength;
      var received = 0;
      final sink = dst.openWrite();
      try {
        await for (final chunk in res) {
          if (isCancelled()) break;
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            final mb = (received / 1048576).toStringAsFixed(1);
            final tot = (total / 1048576).toStringAsFixed(1);
            onProgress((received / total).clamp(0.0, 1.0), 'تحميل السورة: $mb / $tot MB');
          }
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      if (isCancelled() && dst.existsSync()) dst.deleteSync();
    } finally {
      client.close(force: true);
    }
  }
}
