import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/quran_qiraat_models.dart';
import '../models/quran_surah_metadata.dart';
import 'quran_audio_helpers.dart';
import 'quran_tafsir_pack_fetcher.dart';

/// Offline on-demand store for the Ten Qiraat (`القراءات العشر`) sourced from
/// `https://api.quranpedia.net/dumps/qiraat.json.gz` (3,455 ayahs, 5,783 spots,
/// 18,982 readings, 10 Qaris / 20 Rawis, and per-Rawi recitation audio URLs).
class QuranQiraatStore extends ChangeNotifier {
  QuranQiraatStore._();

  static final QuranQiraatStore instance = QuranQiraatStore._();

  static const String dumpUrl = 'https://api.quranpedia.net/dumps/qiraat.json.gz';
  static const String sourceName = 'الموسوعة القرآنية (Quranpedia — مركز أصول)';
  static const String licenseLabel = 'Quranpedia Data License (2026-12-16)';
  static const String _prefRawiKey = 'quran_qiraat_selected_rawi_id';
  static const String _prefHighlightKey = 'quran_qiraat_highlight_on_mushaf';

  final ValueNotifier<bool> installedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<double?> downloadProgressNotifier =
      ValueNotifier<double?>(null);

  Map<String, List<QiraatWordSpot>> _byAyah = const {};
  Map<int, String> _audioPrefixes = const {};
  bool _loaded = false;
  Future<void>? _loadFuture;
  bool _cancelRequested = false;

  int? _selectedRawiId; // null = جميع القراءات العشر
  bool _highlightOnMushaf = false;

  bool get isInstalled => installedNotifier.value;
  int? get selectedRawiId => _selectedRawiId;
  bool get highlightOnMushaf => _highlightOnMushaf;
  int get coveredAyahCount => _byAyah.length;
  Map<int, String> get audioPrefixes => _audioPrefixes;

  Future<File> _localFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final packsDir = Directory(p.join(dir.path, 'quran_packs'));
    if (!await packsDir.exists()) {
      await packsDir.create(recursive: true);
    }
    return File(p.join(packsDir.path, 'qiraat_quranpedia.json.gz'));
  }

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loadFuture ??= _loadFromDisk();
  }

  Future<void> _loadFromDisk() async {
    try {
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedRawi = prefs.getInt(_prefRawiKey);
        _selectedRawiId =
            (savedRawi != null && savedRawi >= 1 && savedRawi <= 20)
                ? savedRawi
                : null;
        _highlightOnMushaf = prefs.getBool(_prefHighlightKey) ?? false;
      } catch (_) {}

      final file = await _localFile();
      if (!await file.exists()) {
        installedNotifier.value = false;
        _loaded = true;
        return;
      }
      final bytes = await file.readAsBytes();
      final decoded = await compute(decodeCompactGzip, bytes);
      _audioPrefixes = decoded.prefixes;
      _byAyah = decoded.byAyah;
      installedNotifier.value = _byAyah.isNotEmpty;
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('QuranQiraatStore load failed: $e');
      installedNotifier.value = false;
      _loaded = true;
    } finally {
      _loadFuture = null;
    }
  }

  Future<void> setSelectedRawiId(int? rawiId) async {
    final next = (rawiId != null && rawiId >= 1 && rawiId <= 20) ? rawiId : null;
    if (_selectedRawiId == next) return;
    _selectedRawiId = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (next == null) {
        await prefs.remove(_prefRawiKey);
      } else {
        await prefs.setInt(_prefRawiKey, next);
      }
    } catch (_) {}
  }

  Future<void> setHighlightOnMushaf(bool enabled) async {
    if (_highlightOnMushaf == enabled) return;
    _highlightOnMushaf = enabled;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHighlightKey, enabled);
    } catch (_) {}
  }

  void cancelDownload() => _cancelRequested = true;

  /// Downloads `qiraat.json.gz` on-demand, compacts audio prefixes & preserves
  /// exact per-Rawi verse-counting filenames, validates, and saves offline.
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
      downloadProgressNotifier.value = 0.80;
      final compactGz = await compute(parseAndCompactDump, rawGz);
      final verified = await compute(decodeCompactGzip, compactGz);
      if (!verifyIntegrity(verified)) {
        throw const FormatException('Qiraat pack failed integrity check.');
      }

      final target = await _localFile();
      tmpFile = File('${target.path}.tmp');
      downloadProgressNotifier.value = 0.94;
      await tmpFile.writeAsBytes(compactGz, flush: true);
      await tmpFile.rename(target.path);
      tmpFile = null;

      _audioPrefixes = verified.prefixes;
      _byAyah = verified.byAyah;
      _loaded = true;
      installedNotifier.value = true;
      downloadProgressNotifier.value = null;
      await setHighlightOnMushaf(true);
      notifyListeners();
      return true;
    } catch (e) {
      if (tmpFile != null && await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      debugPrint('QuranQiraatStore download failed: $e');
      downloadProgressNotifier.value = null;
      return false;
    } finally {
      client.close(force: true);
      _cancelRequested = false;
    }
  }

  List<QiraatWordSpot> getAyahSpots(int surah, int ayah, {int? rawiId}) {
    final list = _byAyah['$surah:$ayah'];
    if (list == null || list.isEmpty) return const [];
    if (rawiId == null) return list;
    return list
        .map((s) => s.filteredByRawi(rawiId))
        .whereType<QiraatWordSpot>()
        .toList(growable: false);
  }

  static String _normWord(String s) => QuranSurahMetadata.normalizeArabicForSearch(
        s.replaceAll('\u0670', 'ا').replaceAll(RegExp(r'[\(\)\[\]﴿﴾]'), ''),
      );

  /// Matches a tapped Mushaf word against Qiraat divergence spots of `(surah, ayah)`.
  List<QiraatWordSpot> getWordSpots(
    int surah,
    int ayah,
    String displayWord, {
    int? rawiId,
  }) {
    final spots = getAyahSpots(surah, ayah, rawiId: rawiId);
    if (spots.isEmpty) return const [];
    final normTarget = _normWord(displayWord);
    if (normTarget.length < 2) return const [];
    final noAlif = normTarget.replaceAll('ا', '');
    return spots.where((s) {
      final normPhrase = _normWord(s.ayahWord);
      final tokens = normPhrase.split(' ').where((t) => t.isNotEmpty).toList();
      return normPhrase == normTarget ||
          tokens.contains(normTarget) ||
          (normTarget.length >= 3 && normPhrase.contains(normTarget)) ||
          (noAlif.length >= 3 &&
              tokens.any((t) => t.replaceAll('ا', '') == noAlif));
    }).toList(growable: false);
  }

  /// Generates word-level Mushaf highlights for all Qiraat spots on [pageNumber].
  List<WordHighlight> buildPageWordHighlights(
    int pageNumber, {
    required bool isDark,
    required bool isTajweed,
  }) {
    if (!isInstalled || !highlightOnMushaf) return const [];
    final color = const Color(0xFF7B2D8E)
        .withValues(alpha: isDark ? 0.34 : 0.22);
    final out = <WordHighlight>[];
    final seenIdx = <String>{};

    for (final range in getPageData(pageNumber)) {
      final int surah = range['surah'] as int;
      final int start = range['start'] as int;
      final int end = range['end'] as int;
      for (int ayah = start; ayah <= end; ayah++) {
        final spots = getAyahSpots(surah, ayah, rawiId: _selectedRawiId);
        if (spots.isEmpty) continue;
        final words = QuranWordTokenHelper.getReadableUthmaniWords(surah, ayah);
        for (int i = 0; i < words.length; i++) {
          final normW = _normWord(words[i]);
          if (normW.length < 2) continue;
          final noAlifW = normW.replaceAll('ا', '');
          final hit = spots.any((sp) {
            final tokens = _normWord(sp.ayahWord).split(' ');
            return tokens.contains(normW) ||
                (noAlifW.length >= 3 &&
                    tokens.any((t) => t.replaceAll('ا', '') == noAlifW));
          });
          if (!hit) continue;
          final renderedIdx =
              QuranWordTokenHelper.toRenderedWordIndexFromSpoken0Based(
            surah,
            ayah,
            i,
            isTajweed: isTajweed,
          );
          if (renderedIdx != null && seenIdx.add('$surah:$ayah:$renderedIdx')) {
            out.add(
              WordHighlight(
                surah: surah,
                verseNumber: ayah,
                wordIndex: renderedIdx,
                backgroundColor: color,
              ),
            );
          }
        }
      }
    }
    return out;
  }

  /// Returns all ayahs on [pageNumber] that have divergence spots.
  List<({int surah, int ayah, int spotCount})> getPageAyahSpotsSummary(
    int pageNumber, {
    int? rawiId,
  }) {
    final res = <({int surah, int ayah, int spotCount})>[];
    for (final range in getPageData(pageNumber)) {
      final int surah = range['surah'] as int;
      final int start = range['start'] as int;
      final int end = range['end'] as int;
      for (int ayah = start; ayah <= end; ayah++) {
        final spots = getAyahSpots(surah, ayah, rawiId: rawiId);
        if (spots.isNotEmpty) {
          res.add((surah: surah, ayah: ayah, spotCount: spots.length));
        }
      }
    }
    return res;
  }

  @visibleForTesting
  void loadForTest({
    required Map<String, List<QiraatWordSpot>> byAyah,
    Map<int, String> prefixes = const {},
    int? selectedRawiId,
    bool highlightOnMushaf = true,
  }) {
    _byAyah = byAyah;
    _audioPrefixes = prefixes;
    _selectedRawiId = selectedRawiId;
    _highlightOnMushaf = highlightOnMushaf;
    _loaded = true;
    installedNotifier.value = byAyah.isNotEmpty;
  }

  @visibleForTesting
  void resetForTest() {
    _byAyah = const {};
    _audioPrefixes = const {};
    _selectedRawiId = null;
    _highlightOnMushaf = false;
    _loaded = false;
    _loadFuture = null;
    installedNotifier.value = false;
    downloadProgressNotifier.value = null;
  }

  static bool verifyIntegrity(
    ({
      Map<int, String> prefixes,
      Map<String, List<QiraatWordSpot>> byAyah,
    }) data, {
    int minAyahs = 2500,
    int minSpots = 4000,
  }) {
    if (data.byAyah.length < minAyahs) return false;
    int spotCount = 0;
    for (final list in data.byAyah.values) {
      for (final sp in list) {
        if (sp.ayahWord.trim().isEmpty || sp.variants.isEmpty) return false;
        for (final v in sp.variants) {
          if (v.readingText.trim().isEmpty || v.rawiIds.isEmpty) return false;
        }
        spotCount++;
      }
    }
    return spotCount >= minSpots;
  }

  /// Parses `qiraat.json.gz`, deduplicates audio base URLs & preserves exact
  /// per-Rawi filenames (e.g. `001002.mp3` when differing from Hafs numbering).
  static List<int> parseAndCompactDump(List<int> rawGzBytes) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(rawGzBytes)));
    if (decoded is! Map || decoded['data'] is! List) {
      throw const FormatException('Invalid Quranpedia qiraat dump.');
    }
    final prefixes = <String, String>{};
    final compactAyahs = <String, List<Object>>{};

    for (final rec in decoded['data'] as List) {
      if (rec is! Map) continue;
      final s = (rec['surah'] as num?)?.toInt();
      final a = (rec['ayah'] as num?)?.toInt();
      if (s == null || a == null || s < 1 || s > 114 || a < 1) continue;
      final defaultFile =
          '${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}.mp3';
      final rawSpots = rec['qiraat'];
      if (rawSpots is! List) continue;
      final encodedSpots = <Object>[];

      for (final sp in rawSpots) {
        if (sp is! Map) continue;
        final word = QuranTafsirPackFetcher.cleanText('${sp['ayah_word'] ?? ''}');
        final rawVariants = sp['qiraat'];
        if (word.isEmpty || rawVariants is! List) continue;
        final encodedVariants = <Object>[];

        for (final q in rawVariants) {
          if (q is! Map) continue;
          final txt =
              QuranTafsirPackFetcher.cleanText('${q['qiraa_text'] ?? ''}');
          final rewayat = q['rewayat'];
          if (txt.isEmpty || rewayat is! List || rewayat.isEmpty) continue;
          final encodedRawis = <Object>[];

          for (final rw in rewayat) {
            if (rw is! Map) continue;
            final rawi = rw['rawi'];
            final rid = rawi is Map ? (rawi['id'] as num?)?.toInt() : null;
            if (rid == null || rid < 1 || rid > 20) continue;
            final audio = '${rw['audio'] ?? ''}'.trim();
            var suffix = '';
            if (audio.isNotEmpty) {
              final slash = audio.lastIndexOf('/');
              if (slash > 0) {
                final prefix = audio.substring(0, slash);
                final fn = audio.substring(slash + 1);
                prefixes.putIfAbsent('$rid', () => prefix);
                if (prefixes['$rid'] != prefix) {
                  suffix = audio;
                } else if (fn != defaultFile) {
                  suffix = fn;
                }
              } else {
                suffix = audio;
              }
            }
            encodedRawis.add(suffix.isEmpty ? [rid] : [rid, suffix]);
          }
          if (encodedRawis.isNotEmpty) encodedVariants.add([txt, encodedRawis]);
        }
        if (encodedVariants.isNotEmpty) {
          encodedSpots.add([word, encodedVariants]);
        }
      }
      if (encodedSpots.isNotEmpty) compactAyahs['$s:$a'] = encodedSpots;
    }

    return gzip.encode(
      utf8.encode(jsonEncode({'v': 1, 'p': prefixes, 'a': compactAyahs})),
    );
  }

  static ({
    Map<int, String> prefixes,
    Map<String, List<QiraatWordSpot>> byAyah,
  }) decodeCompactGzip(List<int> gzBytes) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(gzBytes)));
    if (decoded is! Map || decoded['p'] is! Map || decoded['a'] is! Map) {
      throw const FormatException('Corrupt local Qiraat pack.');
    }
    final prefixes = <int, String>{
      for (final e in (decoded['p'] as Map).entries)
        if (int.tryParse(e.key.toString()) != null)
          int.parse(e.key.toString()): e.value.toString(),
    };
    final byAyah = <String, List<QiraatWordSpot>>{};

    for (final kv in (decoded['a'] as Map).entries) {
      final parts = kv.key.toString().split(':');
      if (parts.length != 2 || kv.value is! List) continue;
      final s = int.tryParse(parts[0]);
      final a = int.tryParse(parts[1]);
      if (s == null || a == null) continue;
      final defaultFile =
          '${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}.mp3';
      final spots = <QiraatWordSpot>[];

      for (final spRow in kv.value as List) {
        if (spRow is! List || spRow.length < 2 || spRow[1] is! List) continue;
        final word = spRow[0].toString();
        final variants = <QiraatReadingVariant>[];

        for (final vRow in spRow[1] as List) {
          if (vRow is! List || vRow.length < 2 || vRow[1] is! List) continue;
          final txt = vRow[0].toString();
          final rawiIds = <int>[];
          final audioUrls = <int, String>{};

          for (final rRow in vRow[1] as List) {
            if (rRow is! List || rRow.isEmpty) continue;
            final rid = (rRow[0] as num?)?.toInt();
            if (rid == null) continue;
            rawiIds.add(rid);
            final suffix = rRow.length >= 2 ? rRow[1].toString() : '';
            final prefix = prefixes[rid];
            if (suffix.startsWith('http')) {
              audioUrls[rid] = suffix;
            } else if (prefix != null && prefix.isNotEmpty) {
              audioUrls[rid] =
                  '$prefix/${suffix.isNotEmpty ? suffix : defaultFile}';
            }
          }
          if (rawiIds.isNotEmpty) {
            variants.add(
              QiraatReadingVariant(
                readingText: txt,
                rawiIds: rawiIds,
                audioUrlsByRawi: audioUrls,
              ),
            );
          }
        }
        if (variants.isNotEmpty) {
          spots.add(
            QiraatWordSpot(surah: s, ayah: a, ayahWord: word, variants: variants),
          );
        }
      }
      if (spots.isNotEmpty) byAyah[kv.key.toString()] = spots;
    }
    return (prefixes: prefixes, byAyah: byAyah);
  }
}
