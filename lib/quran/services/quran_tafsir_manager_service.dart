import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../../ramadan/services/ramadan_database.dart';
import '../models/quran_tafsir_pack_models.dart';
import 'quran_tafsir_pack_fetcher.dart';
import 'quran_tafsir_search_helper.dart';
import 'quran_tafsir_service.dart';

/// Manages built-in and downloadable offline Tafsir packs (`quran_tafsir_packs`
/// table in `RamadanDatabase` v5), pack ordering, enable/disable, atomic HTTPS
/// download to gzipped JSON, and offline full-text search across installed packs.
class QuranTafsirManagerService {
  QuranTafsirManagerService._();

  static final QuranTafsirManagerService instance =
      QuranTafsirManagerService._();

  static const String _prefSelectedPackKey = 'quran_selected_tafsir_pack_id';

  final ValueNotifier<int> packsChangedNotifier = ValueNotifier<int>(0);
  final ValueNotifier<Map<String, double>> downloadProgressNotifier =
      ValueNotifier<Map<String, double>>(const {});
  final ValueNotifier<String?> activePackIdNotifier =
      ValueNotifier<String?>(null);

  final Map<String, DecodedTafsirPackData> _loadedPacks = {};
  final Set<String> _corruptPackIds = {};
  final Set<String> _cancelRequested = {};
  bool _seeded = false;
  bool _selectedLoaded = false;

  /// Loads the user's persisted Selected/Active Tafsir choice (independent of
  /// Installed and Enabled states).
  Future<String?> loadSelectedPackId() async {
    if (_selectedLoaded) return activePackIdNotifier.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefSelectedPackKey);
      activePackIdNotifier.value =
          (saved != null && saved.isNotEmpty) ? saved : null;
      _selectedLoaded = true;
    } catch (_) {}
    return activePackIdNotifier.value;
  }

  /// Explicitly updates and persists the user's Selected/Active Tafsir choice.
  Future<void> setSelectedPackId(String? packId) async {
    activePackIdNotifier.value = packId;
    _selectedLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (packId == null || packId.isEmpty) {
        await prefs.remove(_prefSelectedPackKey);
      } else {
        await prefs.setString(_prefSelectedPackKey, packId);
      }
    } catch (_) {}
  }

  Future<Database> _db() async =>
      (await RamadanDatabase.getInstance()).rawDatabase;

  void _notify() => packsChangedNotifier.value = packsChangedNotifier.value + 1;

  void _setProgress(String packId, double? progress) {
    final next = Map<String, double>.from(downloadProgressNotifier.value);
    if (progress == null) {
      next.remove(packId);
    } else {
      next[packId] = progress.clamp(0.0, 1.0);
    }
    downloadProgressNotifier.value = next;
  }

  /// Ensures default bundled + catalog packs exist in SQLite (idempotent).
  Future<void> ensureSeeded() async {
    if (_seeded) return;
    final db = await _db();
    // Clean up obsolete uninstalled legacy pack id superseded by ar-tafsir-al-mukhtasar
    await db.delete(
      'quran_tafsir_packs',
      where: 'pack_id = ? AND is_installed = 0',
      whereArgs: ['arabic_mokhtasar'],
    );
    for (final pack in kDefaultTafsirCatalog) {
      await db.insert(
        'quran_tafsir_packs',
        pack.toDbRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    _seeded = true;
  }

  /// Resets in-memory seed/cache state (useful in isolated SQLite unit tests).
  @visibleForTesting
  void resetCacheForTest() {
    _seeded = false;
    _selectedLoaded = false;
    _loadedPacks.clear();
    _corruptPackIds.clear();
    _cancelRequested.clear();
    downloadProgressNotifier.value = const {};
    activePackIdNotifier.value = null;
  }

  Future<List<QuranTafsirPack>> getAllPacks() async {
    await ensureSeeded();
    final db = await _db();
    final rows = await db.query(
      'quran_tafsir_packs',
      orderBy: 'sort_order ASC, name_ar ASC',
    );
    return rows.map(QuranTafsirPack.fromDbRow).toList(growable: false);
  }

  Future<List<QuranTafsirPack>> getEnabledInstalledPacks() async {
    final all = await getAllPacks();
    return all
        .where((e) => e.isInstalled && e.isEnabled)
        .toList(growable: false);
  }

  Future<void> setPackEnabled(String packId, bool enabled) async {
    await ensureSeeded();
    final db = await _db();
    await db.update(
      'quran_tafsir_packs',
      {'is_enabled': enabled ? 1 : 0},
      where: 'pack_id = ?',
      whereArgs: [packId],
    );
    if (!enabled && activePackIdNotifier.value == packId) {
      await setSelectedPackId(null);
    }
    _notify();
  }

  Future<void> movePackOrder(String packId, int delta) async {
    final all = List<QuranTafsirPack>.from(await getAllPacks());
    final idx = all.indexWhere((e) => e.packId == packId);
    if (idx < 0) return;
    final target = (idx + delta).clamp(0, all.length - 1);
    if (target == idx) return;
    final item = all.removeAt(idx);
    all.insert(target, item);
    final db = await _db();
    final batch = db.batch();
    for (int i = 0; i < all.length; i++) {
      batch.update(
        'quran_tafsir_packs',
        {'sort_order': i},
        where: 'pack_id = ?',
        whereArgs: [all[i].packId],
      );
    }
    await batch.commit(noResult: true);
    _notify();
  }

  void cancelDownload(String packId) {
    _cancelRequested.add(packId);
  }

  void cancelAllDownloads() {
    for (final id in downloadProgressNotifier.value.keys) {
      _cancelRequested.add(id);
    }
  }

  /// Downloads multiple Tafsir packs sequentially with live progress tracking.
  /// Returns `(succeeded, failed)` counts.
  Future<({int succeeded, int failed})> downloadPacks(
    List<String> packIds,
  ) async {
    int ok = 0;
    int fail = 0;
    for (final id in packIds) {
      final success = await downloadPack(id);
      if (success) {
        ok++;
      } else {
        fail++;
      }
    }
    return (succeeded: ok, failed: fail);
  }

  /// Downloads all 114 surahs of [packId] over HTTPS and saves atomically as
  /// `<appDocs>/quran_packs/tafsir_<packId>.json.gz`.
  Future<bool> downloadPack(String packId) async {
    await ensureSeeded();
    final all = await getAllPacks();
    final pack = all.where((e) => e.packId == packId).firstOrNull;
    if (pack == null || pack.isBundled) return false;
    _cancelRequested.remove(packId);
    _setProgress(packId, 0.01);

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = 'ZadAlDhaker/1.0 (Flutter; Offline Quran Library)';
    File? tmpFile;
    try {
      final catalogPack = QuranTafsirPack.catalogMeta(packId);
      final dumpUrl = catalogPack?.directDumpUrl ?? pack.directDumpUrl;
      final DecodedTafsirPackData packData;

      if (dumpUrl != null && dumpUrl.isNotEmpty) {
        final rawGz = await QuranTafsirPackFetcher.fetchQuranpediaDump(
          client,
          Uri.parse(dumpUrl),
          onProgress: (pVal) => _setProgress(packId, pVal),
          isCancelled: () => _cancelRequested.contains(packId),
        );
        if (_cancelRequested.contains(packId)) {
          _setProgress(packId, null);
          return false;
        }
        _setProgress(packId, 0.82);
        packData = await compute(
          QuranTafsirPackFetcher.parseQuranpediaDumpBytes,
          rawGz,
        );
      } else {
        final map = <String, String>{};
        for (int surah = 1; surah <= 114; surah++) {
          if (_cancelRequested.contains(packId)) {
            _setProgress(packId, null);
            return false;
          }
          final decoded =
              await QuranTafsirPackFetcher.fetchSurahWithMirrorFallback(
            client,
            pack,
            surah,
          );
          QuranTafsirPackFetcher.extractSurahEntries(
            packId,
            surah,
            decoded,
            map,
          );
          _setProgress(packId, surah / 114.0);
        }
        packData = DecodedTafsirPackData(format: 'v1', legacyMap: map);
      }

      final expectedAyahs =
          catalogPack?.expectedAyahCount ?? pack.expectedAyahCount;
      final expectedBlocks =
          catalogPack?.expectedUniqueBlocks ?? expectedAyahs;
      final minCovered = (expectedAyahs * 0.70).round().clamp(500, 4500);
      final minBlocks = (expectedBlocks * 0.70).round().clamp(300, 4000);
      if (!QuranTafsirPackFetcher.verifyDecodedPackIntegrity(
        packData,
        minCoveredAyahs: minCovered,
        minUniqueBlocks: minBlocks,
      )) {
        throw const FormatException(
          'Downloaded Tafsir/Irab pack failed integrity verification.',
        );
      }

      final dir = await getApplicationDocumentsDirectory();
      final packsDir = Directory(p.join(dir.path, 'quran_packs'));
      if (!await packsDir.exists()) {
        await packsDir.create(recursive: true);
      }
      final finalPath = p.join(packsDir.path, 'tafsir_$packId.json.gz');
      tmpFile = File('$finalPath.tmp');
      _setProgress(packId, 0.92);
      final gzBytes = await compute(
        QuranTafsirPackFetcher.encodePackDataToGzip,
        packData,
      );
      await tmpFile.writeAsBytes(gzBytes, flush: true);
      await tmpFile.rename(finalPath);
      tmpFile = null;

      await registerLocalPackFile(
        packId: packId,
        filePath: finalPath,
        sizeBytes: gzBytes.length,
        preloadedData: packData,
        version: catalogPack?.version ?? pack.version,
      );
      _setProgress(packId, null);
      return true;
    } catch (e) {
      if (tmpFile != null && await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      debugPrint('Tafsir download failed ($packId): $e');
      _setProgress(packId, null);
      return false;
    } finally {
      client.close(force: true);
      _cancelRequested.remove(packId);
    }
  }

  /// Registers a verified local gzipped JSON pack file into SQLite & cache.
  Future<void> registerLocalPackFile({
    required String packId,
    required String filePath,
    required int sizeBytes,
    Map<String, String>? preloadedMap,
    DecodedTafsirPackData? preloadedData,
    String? version,
  }) async {
    await ensureSeeded();
    _corruptPackIds.remove(packId);
    if (preloadedData != null) {
      _loadedPacks[packId] = preloadedData;
    } else if (preloadedMap != null) {
      _loadedPacks[packId] = DecodedTafsirPackData(
        format: 'v1',
        legacyMap: preloadedMap,
      );
    } else {
      _loadedPacks.remove(packId);
    }
    final db = await _db();
    await db.update(
      'quran_tafsir_packs',
      {
        'is_installed': 1,
        'is_enabled': 1,
        'file_path': filePath,
        'size_bytes': sizeBytes,
        'version': ?version,
        'downloaded_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'pack_id = ?',
      whereArgs: [packId],
    );
    _notify();
  }

  Future<void> deletePack(String packId) async {
    await ensureSeeded();
    final all = await getAllPacks();
    final pack = all.where((e) => e.packId == packId).firstOrNull;
    if (pack == null || pack.isBundled) return;
    if (pack.filePath != null) {
      final f = File(pack.filePath!);
      if (await f.exists()) {
        await f.delete();
      }
    }
    _loadedPacks.remove(packId);
    _corruptPackIds.remove(packId);
    final db = await _db();
    await db.update(
      'quran_tafsir_packs',
      {
        'is_installed': 0,
        'is_enabled': 0,
        'file_path': null,
        'downloaded_at': null,
      },
      where: 'pack_id = ?',
      whereArgs: [packId],
    );
    if (activePackIdNotifier.value == packId) {
      await setSelectedPackId(null);
    }
    _notify();
  }

  /// Resolves Tafsir/I'rab entry including merged-ayah range & corrupt detection.
  Future<QuranTafsirEntry> getTafsirEntry(
    String packId,
    int surah,
    int ayah,
  ) async {
    if (packId == 'saadi') {
      await QuranTafsirService.ensureLoaded();
      final t = QuranTafsirService.getTafsirAlSaadi(surah, ayah).text;
      return t != null && t.isNotEmpty
          ? QuranTafsirEntry(status: TafsirEntryStatus.standalone, text: t)
          : const QuranTafsirEntry(status: TafsirEntryStatus.notCovered);
    }
    if (packId == 'muyassar') {
      final t = QuranTafsirService.getTafsirAlMuyassar(surah, ayah);
      return t != null && t.isNotEmpty
          ? QuranTafsirEntry(status: TafsirEntryStatus.standalone, text: t)
          : const QuranTafsirEntry(status: TafsirEntryStatus.notCovered);
    }
    final data = await _loadDownloadedPack(packId);
    if (data == null) {
      if (_corruptPackIds.contains(packId)) {
        return const QuranTafsirEntry(status: TafsirEntryStatus.corrupt);
      }
      return const QuranTafsirEntry(status: TafsirEntryStatus.notCovered);
    }
    final expectV2 = QuranTafsirPack.catalogMeta(packId)?.directDumpUrl != null;
    return data.lookup(surah, ayah, expectV2: expectV2);
  }

  /// Resolves Tafsir text for `(packId, surah, ayah)` completely offline.
  Future<String?> getTafsirText(String packId, int surah, int ayah) async {
    final entry = await getTafsirEntry(packId, surah, ayah);
    return entry.text;
  }

  Future<DecodedTafsirPackData?> _loadDownloadedPack(String packId) async {
    final cached = _loadedPacks[packId];
    if (cached != null) return cached;
    final all = await getAllPacks();
    final pack = all.where((e) => e.packId == packId).firstOrNull;
    if (pack == null || !pack.isInstalled || pack.filePath == null) return null;
    final file = File(pack.filePath!);
    if (!await file.exists()) {
      _corruptPackIds.add(packId);
      return null;
    }
    try {
      final bytes = await file.readAsBytes();
      final loaded = await compute(
        QuranTafsirPackFetcher.decodeGzippedPackData,
        bytes,
      );
      _corruptPackIds.remove(packId);
      _loadedPacks[packId] = loaded;
      return loaded;
    } catch (e) {
      debugPrint('Tafsir load failed ($packId): $e');
      _corruptPackIds.add(packId);
      return null;
    }
  }

  /// Offline full-text search across all enabled & installed Tafsir packs.
  Future<List<TafsirSearchHit>> searchInstalledTafsirs(
    String query, {
    int limit = 40,
  }) async {
    final enabled = await getEnabledInstalledPacks();
    return QuranTafsirSearchHelper.searchPacks(
      enabledPacks: enabled,
      loadPack: _loadDownloadedPack,
      query: query,
      limit: limit,
    );
  }

  /// Validates downloaded Tafsir/I'rab pack integrity before activating locally.
  static bool verifyPackMapIntegrity(
    Map<String, String> map, {
    int minEntries = 1000,
  }) {
    return QuranTafsirPackFetcher.verifyDecodedPackIntegrity(
      DecodedTafsirPackData(format: 'v1', legacyMap: map),
      minCoveredAyahs: minEntries,
      minUniqueBlocks: minEntries,
    );
  }
}
