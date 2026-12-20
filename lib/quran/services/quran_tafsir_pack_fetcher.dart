import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getVerseCount;
import '../models/quran_tafsir_pack_models.dart';

/// Network fetcher, Quranpedia dump parser, and integrity validator for
/// downloadable offline Tafsir & Classical I'rab packs.
class QuranTafsirPackFetcher {
  const QuranTafsirPackFetcher._();

  static final RegExp _htmlTagRe = RegExp(r'<[^>]+>');
  static final RegExp _brTagRe = RegExp(r'<br\s*/?>|</p>', caseSensitive: false);

  static List<int>? _surahStartGlobalIds;

  /// Cumulative 1-based global ayah start index for each surah (1..114).
  static List<int> _globalStarts() {
    if (_surahStartGlobalIds != null) return _surahStartGlobalIds!;
    final starts = List<int>.filled(115, 0);
    int acc = 1;
    for (int s = 1; s <= 114; s++) {
      starts[s] = acc;
      acc += getVerseCount(s);
    }
    _surahStartGlobalIds = starts;
    return starts;
  }

  /// Converts a 1-based Global Quran Ayah ID (`1..6236`) to `(surah, ayah)`.
  static ({int surah, int ayah})? globalAyahIdToSurahAyah(int globalId) {
    if (globalId < 1 || globalId > 6236) return null;
    final starts = _globalStarts();
    int lo = 1;
    int hi = 114;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final start = starts[mid];
      final end = start + getVerseCount(mid) - 1;
      if (globalId < start) {
        hi = mid - 1;
      } else if (globalId > end) {
        lo = mid + 1;
      } else {
        return (surah: mid, ayah: globalId - start + 1);
      }
    }
    return null;
  }

  static int? surahAyahToGlobalId(int surah, int ayah) {
    if (surah < 1 || surah > 114) return null;
    final count = getVerseCount(surah);
    if (ayah < 1 || ayah > count) return null;
    return _globalStarts()[surah] + ayah - 1;
  }

  static String cleanText(String raw) {
    var s = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (s.contains('<')) {
      s = s.replaceAll(_brTagRe, '\n').replaceAll(_htmlTagRe, ' ');
    }
    return s.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  /// Downloads an official single-file `.json.gz` dump with streaming progress.
  static Future<List<int>> fetchQuranpediaDump(
    HttpClient client,
    Uri uri, {
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    Object? lastError;
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        final req = await client.getUrl(uri);
        req.headers.set('Accept', '*/*');
        req.headers.set(
          'User-Agent',
          'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 ZadAlDhaker/1.0',
        );
        final resp = await req.close().timeout(const Duration(seconds: 30));
        if (resp.statusCode != 200) {
          await resp.drain<void>();
          throw HttpException('HTTP ${resp.statusCode} for $uri');
        }
        final total = resp.contentLength;
        final builder = BytesBuilder(copy: false);
        int received = 0;
        await for (final chunk in resp.timeout(const Duration(seconds: 45))) {
          if (isCancelled != null && isCancelled()) {
            throw const HttpException('Download cancelled');
          }
          builder.add(chunk);
          received += chunk.length;
          if (onProgress != null && total > 0) {
            onProgress(0.05 + 0.70 * (received / total).clamp(0.0, 1.0));
          }
        }
        return builder.takeBytes();
      } catch (e) {
        if (isCancelled != null && isCancelled()) rethrow;
        lastError = e;
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    }
    throw lastError ?? HttpException('Failed to fetch dump $uri');
  }

  /// Parses an official Quranpedia `.json.gz` dump into deduplicated v2 format
  /// using ONLY explicit `content[i].ayahs` global IDs (zero regex guessing).
  static DecodedTafsirPackData parseQuranpediaDumpBytes(List<int> gzBytes) {
    final rawJson = utf8.decode(gzip.decode(gzBytes));
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map || decoded['ayahs'] is! List) {
      throw const FormatException('Invalid Quranpedia dump JSON structure.');
    }
    final ayahs = decoded['ayahs'] as List;
    final blocks = <String>[];
    final blockIndexByText = <String, int>{};
    final refs = <String, int>{};
    final ranges = <String, String>{};

    for (final rec in ayahs) {
      if (rec is! Map) continue;
      final surah = (rec['surah'] as num?)?.toInt();
      final ayah = (rec['ayah'] as num?)?.toInt();
      if (surah == null || ayah == null || surah < 1 || surah > 114) continue;
      if (ayah < 1 || ayah > getVerseCount(surah)) continue;

      final content = rec['content'];
      final textParts = <String>[];
      final declaredGids = <int>{};
      if (content is List) {
        for (final item in content) {
          if (item is Map) {
            final t = cleanText('${item['text'] ?? ''}');
            if (t.isNotEmpty) textParts.add(t);
            final rawIds = '${item['ayahs'] ?? ''}'.trim();
            if (rawIds.isNotEmpty) {
              for (final token in rawIds.split(',')) {
                final g = int.tryParse(token.trim());
                if (g != null && g >= 1 && g <= 6236) declaredGids.add(g);
              }
            }
          } else if (item is String) {
            final t = cleanText(item);
            if (t.isNotEmpty) textParts.add(t);
          }
        }
      } else if (content is String) {
        final t = cleanText(content);
        if (t.isNotEmpty) textParts.add(t);
      }

      final fullText = textParts.join('\n\n').trim();
      if (fullText.isEmpty) continue;

      final dedupeKey = '$surah|$fullText';
      final blockIdx = blockIndexByText.putIfAbsent(dedupeKey, () {
        blocks.add(fullText);
        return blocks.length - 1;
      });
      final key = '$surah:$ayah';
      refs[key] = blockIdx;

      if (declaredGids.isNotEmpty) {
        final thisGid = surahAyahToGlobalId(surah, ayah);
        final isStandalone =
            declaredGids.length == 1 && declaredGids.first == thisGid;
        if (!isStandalone) {
          final sameSurahAyahs = <int>[];
          for (final g in declaredGids) {
            final sa = globalAyahIdToSurahAyah(g);
            if (sa != null && sa.surah == surah) sameSurahAyahs.add(sa.ayah);
          }
          sameSurahAyahs.sort();
          if (sameSurahAyahs.length > 1) {
            ranges[key] = _formatCompactRange(sameSurahAyahs);
          } else if (sameSurahAyahs.length == 1 && sameSurahAyahs.first != ayah) {
            ranges[key] = '${sameSurahAyahs.first}';
          }
        }
      }
    }

    return DecodedTafsirPackData(
      format: 'quranpedia_v2',
      blocks: blocks,
      refs: refs,
      ranges: ranges,
    );
  }

  static String _formatCompactRange(List<int> sortedAyahs) {
    final first = sortedAyahs.first;
    final last = sortedAyahs.last;
    if (last - first + 1 == sortedAyahs.length) {
      return '$first..$last';
    }
    return sortedAyahs.join(',');
  }

  /// Encodes either `v1` or `quranpedia_v2` pack data to gzipped JSON bytes.
  static List<int> encodePackDataToGzip(DecodedTafsirPackData data) {
    final payload = data.isV2
        ? <String, Object>{
            'format': 'quranpedia_v2',
            'blocks': data.blocks,
            'refs': data.refs,
            'ranges': data.ranges,
          }
        : <String, Object>{'map': data.legacyMap};
    return gzip.encode(utf8.encode(jsonEncode(payload)));
  }

  /// Decodes a local gzipped pack file (`v1` or `quranpedia_v2`).
  static DecodedTafsirPackData decodeGzippedPackData(List<int> gzBytes) {
    final raw = utf8.decode(gzip.decode(gzBytes));
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Corrupt pack JSON root.');
    }
    if (decoded['format'] == 'quranpedia_v2') {
      final blocks = (decoded['blocks'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false);
      final refsRaw = decoded['refs'] as Map? ?? const {};
      final refs = <String, int>{
        for (final e in refsRaw.entries)
          if (e.value is num) e.key.toString(): (e.value as num).toInt(),
      };
      final rangesRaw = decoded['ranges'] as Map? ?? const {};
      final ranges = <String, String>{
        for (final e in rangesRaw.entries)
          e.key.toString(): e.value.toString(),
      };
      return DecodedTafsirPackData(
        format: 'quranpedia_v2',
        blocks: blocks,
        refs: refs,
        ranges: ranges,
      );
    }
    final inner = decoded['map'] as Map? ?? const {};
    return DecodedTafsirPackData(
      format: 'v1',
      legacyMap: <String, String>{
        for (final e in inner.entries) e.key.toString(): e.value.toString(),
      },
    );
  }

  /// Strict integrity verification distinguishing unique blocks vs covered ayahs.
  static bool verifyDecodedPackIntegrity(
    DecodedTafsirPackData data, {
    required int minCoveredAyahs,
    int minUniqueBlocks = 500,
  }) {
    if (data.coveredAyahCount < minCoveredAyahs) return false;
    if (data.uniqueBlockCount < minUniqueBlocks) return false;
    if (data.isV2) {
      if (data.blocks.any((b) => b.trim().isEmpty)) return false;
      for (final e in data.refs.entries) {
        if (!_isValidSurahAyahKey(e.key)) return false;
        if (e.value < 0 || e.value >= data.blocks.length) return false;
      }
    } else {
      for (final e in data.legacyMap.entries) {
        if (!_isValidSurahAyahKey(e.key)) return false;
        if (e.value.trim().isEmpty) return false;
      }
    }
    final hasOpening = data.lookup(1, 1).hasText ||
        data.lookup(1, 2).hasText ||
        data.lookup(2, 1).hasText ||
        data.lookup(2, 2).hasText;
    final hasClosing = data.lookup(114, 1).hasText ||
        data.lookup(114, 2).hasText ||
        data.lookup(113, 1).hasText;
    return hasOpening && hasClosing;
  }

  static bool _isValidSurahAyahKey(String key) {
    final idx = key.indexOf(':');
    if (idx <= 0 || idx >= key.length - 1) return false;
    final s = int.tryParse(key.substring(0, idx));
    final a = int.tryParse(key.substring(idx + 1));
    if (s == null || a == null || s < 1 || s > 114) return false;
    return a >= 1 && a <= getVerseCount(s);
  }

  static List<Uri> surahEndpoints(QuranTafsirPack pack, int surah) {
    if (pack.repoSubPath != null && pack.repoSubPath!.isNotEmpty) {
      final padded = surah.toString().padLeft(3, '0');
      return [
        Uri.parse(
          'https://cdn.jsdelivr.net/gh/meibassam/Quran-Data-JSON@main/${pack.repoSubPath}/$padded.json',
        ),
        Uri.parse(
          'https://raw.githubusercontent.com/meibassam/Quran-Data-JSON/main/${pack.repoSubPath}/$padded.json',
        ),
      ];
    }
    if (pack.packId == 'arabic_mokhtasar') {
      return [
        Uri.parse(
          'https://quranenc.com/api/v1/translation/sura/arabic_mokhtasar/$surah',
        ),
      ];
    }
    return [
      Uri.parse(
        'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/${pack.packId}/$surah.json',
      ),
      Uri.parse(
        'https://raw.githubusercontent.com/spa5k/tafsir_api/main/tafsir/${pack.packId}/$surah.json',
      ),
    ];
  }

  static Future<Object?> fetchSurahWithMirrorFallback(
    HttpClient client,
    QuranTafsirPack pack,
    int surah,
  ) async {
    final endpoints = surahEndpoints(pack, surah);
    Object? lastError;
    for (int attempt = 0; attempt < 2; attempt++) {
      for (final uri in endpoints) {
        try {
          final req = await client.getUrl(uri);
          req.headers.set('Accept', 'application/json');
          final resp = await req.close().timeout(const Duration(seconds: 25));
          if (resp.statusCode == 200) {
            final body = await resp.transform(utf8.decoder).join();
            return jsonDecode(body);
          }
          await resp.drain<void>();
          lastError = HttpException('HTTP ${resp.statusCode} for $uri');
        } catch (e) {
          lastError = e;
        }
      }
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
    }
    throw lastError ?? HttpException('Failed to fetch surah $surah');
  }

  static void extractSurahEntries(
    String packId,
    int surah,
    Object? decoded,
    Map<String, String> out,
  ) {
    if (decoded is List) {
      for (final item in decoded.whereType<Map>()) {
        final aya = int.tryParse('${item['ayah'] ?? item['aya']}');
        final txt = cleanText('${item['text'] ?? item['translation'] ?? ''}');
        if (aya != null && txt.isNotEmpty) out['$surah:$aya'] = txt;
      }
      return;
    }
    if (decoded is! Map) return;
    if (packId == 'arabic_mokhtasar') {
      final list = decoded['result'] as List? ?? const [];
      for (final item in list.whereType<Map>()) {
        final aya = int.tryParse('${item['aya']}');
        final txt = cleanText('${item['translation'] ?? ''}');
        if (aya != null && txt.isNotEmpty) out['$surah:$aya'] = txt;
      }
      return;
    }
    final ayahsField = decoded['ayahs'];
    if (ayahsField is Map) {
      for (final e in ayahsField.entries) {
        final aya = int.tryParse(e.key.toString());
        final txt = cleanText(e.value.toString());
        if (aya != null && txt.isNotEmpty) out['$surah:$aya'] = txt;
      }
    } else if (ayahsField is List) {
      for (final item in ayahsField.whereType<Map>()) {
        final aya = int.tryParse('${item['ayah'] ?? item['aya']}');
        final txt = cleanText('${item['text'] ?? ''}');
        if (aya != null && txt.isNotEmpty) out['$surah:$aya'] = txt;
      }
    }
  }
}
