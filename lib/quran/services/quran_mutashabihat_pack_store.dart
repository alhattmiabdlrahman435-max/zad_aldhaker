import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'quran_tafsir_pack_fetcher.dart';

/// A single scholarly Mutashabihat rule (`ضابط متشابهات`) linking an explanatory
/// note to all corresponding Quranic ayahs (`surah:ayah`).
class MutashabihatRuleGroup {
  final String note;
  final List<({int surah, int ayah})> ayahs;

  const MutashabihatRuleGroup({
    required this.note,
    required this.ayahs,
  });
}

/// On-demand offline store for verified Quranic Mutashabihat rules sourced from
/// `https://api.quranpedia.net/dumps/similar.json.gz` (4,307 rules across 2,102
/// ayahs; compacted locally to ~450 KB without media/font bloat).
class QuranMutashabihatPackStore {
  QuranMutashabihatPackStore._();

  static final QuranMutashabihatPackStore instance =
      QuranMutashabihatPackStore._();

  static const String dumpUrl =
      'https://api.quranpedia.net/dumps/similar.json.gz';
  static const String sourceName = 'الموسوعة القرآنية (Quranpedia — مركز أصول)';
  static const String licenseLabel = 'Quranpedia Data License (2026-12-16)';

  final ValueNotifier<bool> installedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<double?> downloadProgressNotifier =
      ValueNotifier<double?>(null);

  List<MutashabihatRuleGroup> _rules = const [];
  Map<String, List<int>> _ayahToRuleIndices = const {};
  bool _loaded = false;
  Future<void>? _loadFuture;
  bool _cancelRequested = false;

  bool get isInstalled => installedNotifier.value;
  int get coveredAyahCount => _ayahToRuleIndices.length;
  int get ruleCount => _rules.length;

  Future<File> _localFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final packsDir = Directory(p.join(dir.path, 'quran_packs'));
    if (!await packsDir.exists()) {
      await packsDir.create(recursive: true);
    }
    return File(p.join(packsDir.path, 'mutashabihat_quranpedia.json.gz'));
  }

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loadFuture ??= _loadFromDisk();
  }

  Future<void> _loadFromDisk() async {
    try {
      final file = await _localFile();
      if (!await file.exists()) {
        installedNotifier.value = false;
        _loaded = true;
        return;
      }
      final bytes = await file.readAsBytes();
      final decoded = await compute(decodeCompactGzip, bytes);
      _rules = decoded.rules;
      _ayahToRuleIndices = decoded.ayahRefs;
      installedNotifier.value = _rules.isNotEmpty;
      _loaded = true;
    } catch (e) {
      debugPrint('QuranMutashabihatPackStore load failed: $e');
      installedNotifier.value = false;
      _loaded = true;
    } finally {
      _loadFuture = null;
    }
  }

  void cancelDownload() => _cancelRequested = true;

  /// Downloads `similar.json.gz` on-demand, compacts & deduplicates rules,
  /// verifies integrity, and saves atomically for 100% offline use.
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
        throw const FormatException(
          'Mutashabihat pack failed integrity check.',
        );
      }

      final target = await _localFile();
      tmpFile = File('${target.path}.tmp');
      downloadProgressNotifier.value = 0.94;
      await tmpFile.writeAsBytes(compactGz, flush: true);
      await tmpFile.rename(target.path);
      tmpFile = null;

      _rules = verified.rules;
      _ayahToRuleIndices = verified.ayahRefs;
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
      debugPrint('QuranMutashabihatPackStore download failed: $e');
      downloadProgressNotifier.value = null;
      return false;
    } finally {
      client.close(force: true);
      _cancelRequested = false;
    }
  }

  List<MutashabihatRuleGroup> getAyahRules(int surah, int ayah) {
    final indices = _ayahToRuleIndices['$surah:$ayah'];
    if (indices == null || indices.isEmpty) return const [];
    return [
      for (final idx in indices)
        if (idx >= 0 && idx < _rules.length) _rules[idx],
    ];
  }

  @visibleForTesting
  void loadForTest({
    required List<MutashabihatRuleGroup> rules,
    required Map<String, List<int>> ayahRefs,
  }) {
    _rules = rules;
    _ayahToRuleIndices = ayahRefs;
    _loaded = true;
    installedNotifier.value = rules.isNotEmpty;
  }

  @visibleForTesting
  void resetForTest() {
    _rules = const [];
    _ayahToRuleIndices = const {};
    _loaded = false;
    _loadFuture = null;
    installedNotifier.value = false;
    downloadProgressNotifier.value = null;
  }

  static bool verifyIntegrity(
    ({
      List<MutashabihatRuleGroup> rules,
      Map<String, List<int>> ayahRefs,
    }) data, {
    int minAyahs = 1200,
    int minRules = 1000,
  }) {
    if (data.ayahRefs.length < minAyahs) return false;
    if (data.rules.length < minRules) return false;
    return data.rules.every((r) => r.note.trim().isNotEmpty && r.ayahs.isNotEmpty);
  }

  /// Parses official `similar.json.gz`, stripping media/font metadata and
  /// deduplicating rule groups into compact offline gzipped JSON.
  static List<int> parseAndCompactDump(List<int> rawGzBytes) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(rawGzBytes)));
    if (decoded is! Map || decoded['data'] is! List) {
      throw const FormatException('Invalid Quranpedia similar dump.');
    }
    final rules = <List<Object>>[];
    final ruleIdxByKey = <String, int>{};
    final ayahRefs = <String, List<int>>{};

    for (final rec in decoded['data'] as List) {
      if (rec is! Map) continue;
      final s = (rec['surah'] as num?)?.toInt();
      final a = (rec['ayah'] as num?)?.toInt();
      if (s == null || a == null || s < 1 || s > 114 || a < 1) continue;
      final similar = rec['similar'];
      if (similar is! List) continue;
      final key = '$s:$a';
      final refs = <int>[];

      for (final item in similar) {
        if (item is! Map) continue;
        final note = QuranTafsirPackFetcher.cleanText('${item['notes'] ?? ''}');
        if (note.isEmpty) continue;
        final ayahsRaw = item['ayahs'];
        final pairs = <String>[];
        final seen = <String>{};
        if (ayahsRaw is List) {
          for (final aItem in ayahsRaw) {
            if (aItem is! Map) continue;
            final info = aItem['info'];
            if (info is! Map) continue;
            final ss = (info['surah_id'] as num?)?.toInt();
            final aa = (info['number'] as num?)?.toInt();
            if (ss != null && aa != null && ss >= 1 && ss <= 114 && aa >= 1) {
              final pk = '$ss:$aa';
              if (seen.add(pk)) pairs.add(pk);
            }
          }
        }
        if (pairs.isEmpty) pairs.add(key);
        final dedupeKey = '$note|${pairs.join(',')}';
        final idx = ruleIdxByKey.putIfAbsent(dedupeKey, () {
          rules.add([note, pairs]);
          return rules.length - 1;
        });
        if (!refs.contains(idx)) refs.add(idx);
      }
      if (refs.isNotEmpty) ayahRefs[key] = refs;
    }
    return gzip.encode(
      utf8.encode(jsonEncode({'v': 1, 'r': rules, 'a': ayahRefs})),
    );
  }

  static ({
    List<MutashabihatRuleGroup> rules,
    Map<String, List<int>> ayahRefs,
  }) decodeCompactGzip(List<int> gzBytes) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(gzBytes)));
    if (decoded is! Map || decoded['r'] is! List || decoded['a'] is! Map) {
      throw const FormatException('Corrupt local Mutashabihat pack.');
    }
    final rules = <MutashabihatRuleGroup>[];
    for (final row in decoded['r'] as List) {
      if (row is! List || row.length < 2) continue;
      final note = row[0].toString();
      final pairs = <({int surah, int ayah})>[];
      if (row[1] is List) {
        for (final pk in row[1] as List) {
          final parts = pk.toString().split(':');
          if (parts.length == 2) {
            final s = int.tryParse(parts[0]);
            final a = int.tryParse(parts[1]);
            if (s != null && a != null) pairs.add((surah: s, ayah: a));
          }
        }
      }
      rules.add(MutashabihatRuleGroup(note: note, ayahs: pairs));
    }
    final ayahRefs = <String, List<int>>{};
    for (final kv in (decoded['a'] as Map).entries) {
      if (kv.value is List) {
        ayahRefs[kv.key.toString()] = (kv.value as List)
            .whereType<num>()
            .map((n) => n.toInt())
            .toList(growable: false);
      }
    }
    return (rules: rules, ayahRefs: ayahRefs);
  }
}
