import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/nahhas_audio_models.dart';
import '../models/quran_nahhas_page_models.dart';

/// Pure HTTP offline audio downloader helper for Section 3 (`NahhasAudioController`).
class NahhasAudioDownloader {
  const NahhasAudioDownloader._();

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
