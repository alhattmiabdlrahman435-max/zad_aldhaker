import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quran_digital_qiraat_models.dart';
import '../models/quran_nahhas_mushaf_models.dart';
import '../models/quran_nahhas_page_models.dart';
import 'nahhas_moshaf_pack_manager.dart';

/// Offline-first lazy store for Section 3 (Ali Al-Nahhas Mushafs).
/// Loads compressed JSON assets on demand and caches parsed models in memory.
class QuranNahhasMushafStore {
  QuranNahhasMushafStore._();
  static final QuranNahhasMushafStore instance = QuranNahhasMushafStore._();

  final Map<String, NahhasMushafData> _cache = {};
  final Map<String, Future<NahhasMushafData>> _inFlight = {};
  final Map<String, NahhasPageIndexData> _pageIndexCache = {};
  final Map<String, Future<NahhasPageIndexData>> _pageIndexInFlight = {};
  final Map<String, DigitalQiraatMushafData> _digitalCache = {};
  final Map<String, Future<DigitalQiraatMushafData>> _digitalInFlight = {};
  DigitalQiraatMushafData? _baseDigitalData;
  final Map<String, NahhasAyahRectsData> _ayahRectsCache = {};
  final Map<String, Future<NahhasAyahRectsData>> _ayahRectsInFlight = {};

  static const String qaloonPageIndexAsset =
      'assets/quran/nahhas_qaloon_page_index.json.gz';
  static const String qaloonDigitalPagesAsset =
      'assets/quran/nahhas_qaloon_digital_pages.json.gz';
  static const String qaloonAyahRectsAsset =
      'assets/quran/nahhas_qaloon_ayah_rects.json.gz';

  bool isCached(String mushafId) => _cache.containsKey(mushafId);

  NahhasMushafData? getCached(String mushafId) => _cache[mushafId];

  Future<NahhasMushafData> loadMushaf(NahhasMushafCatalogEntry entry) {
    if (entry.assetPath.isEmpty) {
      return Future.value(
        NahhasMushafData(entry: entry, surahs: const [], notes: const []),
      );
    }
    final cached = _cache[entry.id];
    if (cached != null) return Future.value(cached);
    return _inFlight.putIfAbsent(entry.id, () async {
      try {
        final bd = await rootBundle.load(entry.assetPath);
        final rawBytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        final decodedBytes = entry.assetPath.endsWith('.gz')
            ? gzip.decode(rawBytes)
            : rawBytes;
        final jsonStr = utf8.decode(decodedBytes);
        final data = parseJsonString(jsonStr, entry);
        _cache[entry.id] = data;
        return data;
      } finally {
        _inFlight.remove(entry.id);
      }
    });
  }

  NahhasMushafData parseJsonString(
    String jsonStr,
    NahhasMushafCatalogEntry entry,
  ) {
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    final surahsRaw = (decoded['surahs'] as List?) ?? const [];
    final notesRaw = (decoded['notes'] as List?) ?? const [];
    final surahs = surahsRaw
        .whereType<Map>()
        .map((e) => NahhasMushafSurah.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
    final notes = notesRaw
        .whereType<Map>()
        .map((e) => NahhasMarginNote.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
    return NahhasMushafData(entry: entry, surahs: surahs, notes: notes);
  }

  Future<int> loadLastSurah(String mushafId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getInt('nahhas_last_surah_$mushafId') ?? 1).clamp(1, 114);
    } catch (_) {
      return 1;
    }
  }

  Future<void> saveLastSurah(String mushafId, int surah) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('nahhas_last_surah_$mushafId', surah.clamp(1, 114));
    } catch (_) {}
  }

  Future<NahhasPageIndexData> loadPageIndex(
    NahhasMushafCatalogEntry entry,
  ) {
    final cached = _pageIndexCache[entry.id];
    if (cached != null) return Future.value(cached);
    return _pageIndexInFlight.putIfAbsent(entry.id, () async {
      try {
        final bd = await rootBundle.load(qaloonPageIndexAsset);
        final rawBytes =
            bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        final decodedBytes = gzip.decode(rawBytes);
        final decoded =
            jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
        final index = NahhasPageIndexData.fromJson(decoded);
        _pageIndexCache[entry.id] = index;
        return index;
      } finally {
        _pageIndexInFlight.remove(entry.id);
      }
    });
  }

  Future<int> loadLastPdfPage(String mushafId, {int defaultPage = 3}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getInt('nahhas_last_pdf_page_$mushafId') ?? defaultPage)
          .clamp(1, 605);
    } catch (_) {
      return defaultPage;
    }
  }

  Future<void> saveLastPdfPage(String mushafId, int pdfPage) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'nahhas_last_pdf_page_$mushafId',
        pdfPage.clamp(1, 605),
      );
    } catch (_) {}
  }

  Future<DigitalQiraatMushafData> _loadBaseDigitalData() async {
    if (_baseDigitalData != null) return _baseDigitalData!;
    final bd = await rootBundle.load(qaloonDigitalPagesAsset);
    final rawBytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    final decodedBytes = gzip.decode(rawBytes);
    final decoded =
        jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
    _baseDigitalData = DigitalQiraatMushafData.fromJson(decoded);
    return _baseDigitalData!;
  }

  Future<DigitalQiraatMushafData> loadDigitalPages(
    NahhasMushafCatalogEntry entry,
  ) {
    final cached = _digitalCache[entry.id];
    if (cached != null) return Future.value(cached);
    return _digitalInFlight.putIfAbsent(entry.id, () async {
      try {
        final base = await _loadBaseDigitalData();
        if (entry.id == NahhasMushafCatalogEntry.qaloon.id) {
          _digitalCache[entry.id] = base;
          return base;
        }
        final mData = await loadMushaf(entry);
        final byAyah = <String, List<String>>{};
        for (final n in mData.notes) {
          if (n.surah != null && n.ayah != null) {
            (byAyah['${n.surah}:${n.ayah}'] ??= []).add(n.id);
          }
        }
        final pages = base.pages.map((pg) {
          final blocks = pg.blocks.map((blk) {
            final ayahs = blk.ayahs.map((a) {
              final ids = byAyah['${blk.surah}:${a.number}'] ?? const <String>[];
              return DigitalQiraatAyah(
                number: a.number,
                text: a.text,
                noteIds: ids,
              );
            }).toList(growable: false);
            return DigitalQiraatSurahBlock(
              surah: blk.surah,
              name: blk.name,
              isStart: blk.isStart,
              ayahs: ayahs,
            );
          }).toList(growable: false);
          return DigitalQiraatPage(
            page: pg.page,
            jozz: pg.jozz,
            blocks: blocks,
            footnoteIds: const [],
          );
        }).toList(growable: false);
        final rebound = DigitalQiraatMushafData(
          title: entry.title,
          riwaya: entry.rawi,
          totalPages: base.totalPages,
          surahs: base.surahs,
          pages: pages,
        );
        _digitalCache[entry.id] = rebound;
        return rebound;
      } finally {
        _digitalInFlight.remove(entry.id);
      }
    });
  }

  Future<int> loadLastDigitalPage(String mushafId, {int defaultPage = 1}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getInt('nahhas_last_digital_page_$mushafId') ?? defaultPage)
          .clamp(1, 604);
    } catch (_) {
      return defaultPage;
    }
  }

  Future<void> saveLastDigitalPage(String mushafId, int page) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'nahhas_last_digital_page_$mushafId',
        page.clamp(1, 604),
      );
    } catch (_) {}
  }

  Future<NahhasAyahRectsData> loadAyahRects(NahhasMushafCatalogEntry entry) {
    final cached = _ayahRectsCache[entry.id];
    if (cached != null) return Future.value(cached);
    return _ayahRectsInFlight.putIfAbsent(entry.id, () async {
      try {
        final bd = await rootBundle.load(qaloonAyahRectsAsset);
        final rawBytes =
            bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        final decodedBytes = gzip.decode(rawBytes);
        final decoded =
            jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
        final data = NahhasAyahRectsData.fromJson(decoded);
        _ayahRectsCache[entry.id] = data;
        return data;
      } finally {
        _ayahRectsInFlight.remove(entry.id);
      }
    });
  }

  Future<bool> isIllustratedPackDownloaded(
    String mushafId, {
    int expectedPages = 604,
  }) =>
      NahhasMoshafPackManager.instance.isPackDownloaded(
        mushafId,
        expectedPages: expectedPages,
      );

  Future<File?> localIllustratedPageFile(String mushafId, int page) =>
      NahhasMoshafPackManager.instance.localPageFile(mushafId, page);

  File? localIllustratedPageFileSync(String mushafId, int page) =>
      NahhasMoshafPackManager.instance.localPageFileSync(mushafId, page);

  Future<int> illustratedPackSizeBytes(String mushafId) =>
      NahhasMoshafPackManager.instance.downloadedSizeBytes(mushafId);

  Future<void> downloadIllustratedPack({
    required NahhasMushafCatalogEntry entry,
    String? urlOverride,
    void Function(double progress, String statusLabel)? onProgress,
  }) async {
    final custom = await NahhasMoshafPackManager.instance.loadCustomPackUrl(
      entry.id,
    );
    final url = (urlOverride?.trim().isNotEmpty == true)
        ? urlOverride!.trim()
        : (custom ?? entry.illustratedPackUrl);
    final storageKey = NahhasMoshafPackManager.storageKeyFor(entry.id, url);
    await NahhasMoshafPackManager.instance.downloadAndInstallPack(
      mushafId: storageKey,
      zipUrl: url,
      onProgress: onProgress,
    );
  }

  Future<void> deleteIllustratedPack(String mushafId) =>
      NahhasMoshafPackManager.instance.deletePack(mushafId);

  void clearCacheForTest() {
    _cache.clear();
    _inFlight.clear();
    _pageIndexCache.clear();
    _pageIndexInFlight.clear();
    _digitalCache.clear();
    _digitalInFlight.clear();
    _ayahRectsCache.clear();
    _ayahRectsInFlight.clear();
  }
}
