import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/quran_surah_metadata.dart';
import 'quran_tafsir_pack_fetcher.dart';

/// Metadata for a verified Gharib Al-Quran book inside `meanings.json.gz`.
class GharibBookMeta {
  final int id;
  final String nameAr;
  final String shortNameAr;
  final String authorAr;
  final bool isClassical;

  const GharibBookMeta({
    required this.id,
    required this.nameAr,
    required this.shortNameAr,
    required this.authorAr,
    required this.isClassical,
  });
}

/// Single verified word-meaning entry linked to a specific `(surah, ayah)` and book.
class GharibWordEntry {
  final int bookId;
  final String word;
  final String meaning;

  const GharibWordEntry({
    required this.bookId,
    required this.word,
    required this.meaning,
  });
}

/// Offline search hit inside installed Gharib Al-Quran books.
class GharibSearchHit {
  final int surah;
  final int ayah;
  final GharibWordEntry entry;

  const GharibSearchHit({
    required this.surah,
    required this.ayah,
    required this.entry,
  });
}

/// On-demand offline store for structured Gharib Al-Quran word meanings sourced
/// from `https://api.quranpedia.net/dumps/meanings.json.gz` (748 KB gzipped,
/// 20,244 word entries across 4,799 ayahs from 4 scholarly books).
class QuranGharibStore {
  QuranGharibStore._();

  static final QuranGharibStore instance = QuranGharibStore._();

  static const String dumpUrl =
      'https://api.quranpedia.net/dumps/meanings.json.gz';
  static const String sourceName = 'الموسوعة القرآنية (Quranpedia — مركز أصول)';
  static const String licenseLabel = 'Quranpedia Data License (2026-12-16)';

  static const List<GharibBookMeta> knownBooks = [
    GharibBookMeta(
      id: 491,
      nameAr: 'السراج في بيان غريب القرآن',
      shortNameAr: 'السراج',
      authorAr: 'د. محمد بن عبد العزيز الخضيري',
      isClassical: false,
    ),
    GharibBookMeta(
      id: 1424,
      nameAr: 'كلمات القرآن تفسير وبيان',
      shortNameAr: 'مخلوف',
      authorAr: 'الشيخ حسنين محمد مخلوف',
      isClassical: false,
    ),
    GharibBookMeta(
      id: 208,
      nameAr: 'تذكرة الأريب في تفسير الغريب',
      shortNameAr: 'ابن الجوزي',
      authorAr: 'الإمام ابن الجوزي (ت ٥٩٧هـ)',
      isClassical: true,
    ),
    GharibBookMeta(
      id: 327,
      nameAr: 'التبيان في تفسير غريب القرآن',
      shortNameAr: 'ابن الهائم',
      authorAr: 'الإمام ابن الهائم (ت ٨١٥هـ)',
      isClassical: true,
    ),
  ];

  static GharibBookMeta bookMeta(int id) {
    for (final b in knownBooks) {
      if (b.id == id) return b;
    }
    return GharibBookMeta(
      id: id,
      nameAr: 'كتاب غريب القرآن ($id)',
      shortNameAr: 'غريب',
      authorAr: sourceName,
      isClassical: false,
    );
  }

  final ValueNotifier<bool> installedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<double?> downloadProgressNotifier =
      ValueNotifier<double?>(null);

  Map<String, List<GharibWordEntry>> _byAyah = const {};
  bool _loaded = false;
  bool _cancelRequested = false;

  bool get isInstalled => installedNotifier.value;
  int get coveredAyahCount => _byAyah.length;

  Future<File> _localFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final packsDir = Directory(p.join(dir.path, 'quran_packs'));
    if (!await packsDir.exists()) {
      await packsDir.create(recursive: true);
    }
    return File(p.join(packsDir.path, 'gharib_quranpedia.json.gz'));
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final file = await _localFile();
      if (!await file.exists()) {
        installedNotifier.value = false;
        _loaded = true;
        return;
      }
      final bytes = await file.readAsBytes();
      final parsed = await compute(decodeCompactGzip, bytes);
      _byAyah = parsed;
      installedNotifier.value = parsed.isNotEmpty;
      _loaded = true;
    } catch (e) {
      debugPrint('QuranGharibStore load failed: $e');
      installedNotifier.value = false;
      _loaded = true;
    }
  }

  void cancelDownload() => _cancelRequested = true;

  /// Downloads `meanings.json.gz` on-demand, validates integrity, and saves a
  /// compact deduplicated gzipped JSON locally for 100% offline use.
  Future<bool> downloadAndInstall() async {
    if (downloadProgressNotifier.value != null) return false;
    _cancelRequested = false;
    downloadProgressNotifier.value = 0.02;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    File? tmpFile;
    try {
      final rawGz = await QuranTafsirPackFetcher.fetchQuranpediaDump(
        client,
        Uri.parse(dumpUrl),
        onProgress: (v) => downloadProgressNotifier.value = v,
        isCancelled: () => _cancelRequested,
      );
      if (_cancelRequested) {
        downloadProgressNotifier.value = null;
        return false;
      }
      downloadProgressNotifier.value = 0.82;
      final compactGz = await compute(parseAndCompactDump, rawGz);
      final verified = await compute(decodeCompactGzip, compactGz);
      if (!verifyIntegrity(verified)) {
        throw const FormatException('Gharib pack failed integrity check.');
      }

      final target = await _localFile();
      tmpFile = File('${target.path}.tmp');
      downloadProgressNotifier.value = 0.94;
      await tmpFile.writeAsBytes(compactGz, flush: true);
      await tmpFile.rename(target.path);
      tmpFile = null;

      _byAyah = verified;
      _loaded = true;
      installedNotifier.value = true;
      downloadProgressNotifier.value = null;
      return true;
    } catch (e) {
      if (tmpFile != null && await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      debugPrint('QuranGharibStore download failed: $e');
      downloadProgressNotifier.value = null;
      return false;
    } finally {
      client.close(force: true);
      _cancelRequested = false;
    }
  }

  List<GharibWordEntry> getAyahEntries(int surah, int ayah, {int? bookId}) {
    final list = _byAyah['$surah:$ayah'];
    if (list == null || list.isEmpty) return const [];
    if (bookId == null) return list;
    return list.where((e) => e.bookId == bookId).toList(growable: false);
  }

  static String _normWord(String s) {
    final withAlif = s.replaceAll('\u0670', 'ا');
    return QuranSurahMetadata.normalizeArabicForSearch(withAlif);
  }

  /// Matches a tapped Mushaf word against verified Gharib entries of the same ayah.
  List<GharibWordEntry> getWordEntries(
    int surah,
    int ayah,
    String displayWord,
  ) {
    final list = getAyahEntries(surah, ayah);
    if (list.isEmpty) return const [];
    final normTarget = _normWord(displayWord);
    if (normTarget.length < 2) return const [];
    final noAlifTarget = normTarget.replaceAll('ا', '');
    final out = <GharibWordEntry>[];
    for (final e in list) {
      final normPhrase = _normWord(e.word);
      final tokens = normPhrase.split(' ');
      final matched = normPhrase == normTarget ||
          tokens.contains(normTarget) ||
          (normTarget.length >= 3 && normPhrase.contains(normTarget)) ||
          (noAlifTarget.length >= 3 &&
              tokens.any((t) => t.replaceAll('ا', '') == noAlifTarget));
      if (matched) out.add(e);
    }
    return out;
  }

  List<GharibSearchHit> searchOffline(
    String query, {
    int? bookId,
    int limit = 40,
  }) {
    final qNorm = QuranSurahMetadata.normalizeArabicForSearch(query);
    if (qNorm.length < 2) return const [];
    final hits = <GharibSearchHit>[];
    for (final kv in _byAyah.entries) {
      if (hits.length >= limit) break;
      final parts = kv.key.split(':');
      if (parts.length != 2) continue;
      final s = int.tryParse(parts[0]);
      final a = int.tryParse(parts[1]);
      if (s == null || a == null) continue;
      for (final e in kv.value) {
        if (hits.length >= limit) break;
        if (bookId != null && e.bookId != bookId) continue;
        if (QuranSurahMetadata.normalizeArabicForSearch(e.word)
                .contains(qNorm) ||
            QuranSurahMetadata.normalizeArabicForSearch(e.meaning)
                .contains(qNorm)) {
          hits.add(GharibSearchHit(surah: s, ayah: a, entry: e));
        }
      }
    }
    return hits;
  }

  @visibleForTesting
  void loadForTest(Map<String, List<GharibWordEntry>> data) {
    _byAyah = data;
    _loaded = true;
    installedNotifier.value = data.isNotEmpty;
  }

  @visibleForTesting
  void resetForTest() {
    _byAyah = const {};
    _loaded = false;
    installedNotifier.value = false;
    downloadProgressNotifier.value = null;
  }

  static bool verifyIntegrity(
    Map<String, List<GharibWordEntry>> map, {
    int minAyahs = 3000,
    int minEntries = 10000,
  }) {
    if (map.length < minAyahs) return false;
    int total = 0;
    for (final list in map.values) {
      for (final e in list) {
        if (e.word.trim().isEmpty || e.meaning.trim().isEmpty) return false;
        total++;
      }
    }
    return total >= minEntries;
  }

  /// Parses official Quranpedia `meanings.json.gz` into a compact local gzip.
  static List<int> parseAndCompactDump(List<int> rawGzBytes) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(rawGzBytes)));
    if (decoded is! Map || decoded['data'] is! List) {
      throw const FormatException('Invalid Quranpedia meanings dump.');
    }
    final compact = <String, List<List<Object>>>{};
    for (final rec in decoded['data'] as List) {
      if (rec is! Map) continue;
      final s = (rec['surah'] as num?)?.toInt();
      final a = (rec['ayah'] as num?)?.toInt();
      if (s == null || a == null || s < 1 || s > 114 || a < 1) continue;
      final meanings = rec['meanings'];
      if (meanings is! List) continue;
      final entries = <List<Object>>[];
      for (final m in meanings) {
        if (m is! Map) continue;
        final bi = m['book_info'];
        final bookId = (bi is Map ? (bi['id'] as num?)?.toInt() : null) ?? 0;
        final words = m['words'];
        if (words is! List) continue;
        for (final w in words) {
          if (w is! Map) continue;
          final txt = QuranTafsirPackFetcher.cleanText('${w['text'] ?? ''}');
          final mn = QuranTafsirPackFetcher.cleanText('${w['meaning'] ?? ''}');
          if (txt.isNotEmpty && mn.isNotEmpty) {
            entries.add([bookId, txt, mn]);
          }
        }
      }
      if (entries.isNotEmpty) {
        compact['$s:$a'] = entries;
      }
    }
    return gzip.encode(utf8.encode(jsonEncode({'v': 1, 'a': compact})));
  }

  static Map<String, List<GharibWordEntry>> decodeCompactGzip(
    List<int> gzBytes,
  ) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(gzBytes)));
    if (decoded is! Map || decoded['a'] is! Map) {
      throw const FormatException('Corrupt local Gharib pack.');
    }
    final out = <String, List<GharibWordEntry>>{};
    final rawMap = decoded['a'] as Map;
    for (final kv in rawMap.entries) {
      if (kv.value is! List) continue;
      final list = <GharibWordEntry>[];
      for (final row in kv.value as List) {
        if (row is List && row.length >= 3) {
          final bid = (row[0] as num?)?.toInt() ?? 0;
          final w = row[1].toString();
          final m = row[2].toString();
          if (w.isNotEmpty && m.isNotEmpty) {
            list.add(GharibWordEntry(bookId: bid, word: w, meaning: m));
          }
        }
      }
      if (list.isNotEmpty) out[kv.key.toString()] = list;
    }
    return out;
  }
}
