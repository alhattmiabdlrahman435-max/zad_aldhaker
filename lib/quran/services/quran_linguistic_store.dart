import 'dart:convert';
import 'dart:io' show File, gzip;
import 'package:flutter/services.dart' show rootBundle;
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber;
import '../models/quran_linguistic_models.dart';
import 'quran_audio_helpers.dart';
import 'quran_linguistic_parser.dart';

/// Offline Quranic Morphology & I'rab store backed by the bundled compressed
/// `assets/quran/quran_morphology.tsv.gz` dataset (77,429 words across all 114
/// Surahs) with instant `< 5 ms` word lookup and root-based occurrence search.
class QuranLinguisticStore {
  QuranLinguisticStore._();

  static final QuranLinguisticStore instance = QuranLinguisticStore._();

  static const String _assetPath = 'assets/quran/quran_morphology.tsv.gz';

  Future<void>? _loadFuture;
  bool _isLoaded = false;

  /// `'surah:ayah:wordPos'` (1-based) -> raw segment string.
  final Map<String, String> _rawByWordKey = {};

  /// `'root'` -> list of `'surah:ayah:wordPos'` keys.
  final Map<String, List<String>> _keysByRoot = {};

  /// `'surah:ayah'` -> number of words in dataset.
  final Map<String, int> _wordCountByAyah = {};

  bool get isLoaded => _isLoaded;
  int get totalIndexedWords => _rawByWordKey.length;
  int get totalIndexedRoots => _keysByRoot.length;

  Future<void> ensureLoaded() {
    if (_isLoaded) return Future.value();
    return _loadFuture ??= _loadAsset();
  }

  Future<void> _loadAsset() async {
    try {
      List<int> compressed;
      try {
        final bd = await rootBundle.load(_assetPath);
        compressed = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
      } catch (_) {
        // Fallback for pure Dart unit tests where asset bundle isn't mounted
        final localFile = File(_assetPath);
        if (!await localFile.exists()) return;
        compressed = await localFile.readAsBytes();
      }
      final rawText = utf8.decode(gzip.decode(compressed));
      final lines = const LineSplitter().convert(rawText);
      for (final line in lines) {
        final tabIdx = line.indexOf('\t');
        if (tabIdx <= 0) continue;
        final key = line.substring(0, tabIdx);
        final payload = line.substring(tabIdx + 1);
        _rawByWordKey[key] = payload;

        final parts = key.split(':');
        if (parts.length == 3) {
          final ayahKey = '${parts[0]}:${parts[1]}';
          final wPos = int.tryParse(parts[2]) ?? 0;
          final prev = _wordCountByAyah[ayahKey] ?? 0;
          if (wPos > prev) _wordCountByAyah[ayahKey] = wPos;
        }

        final rootIdx = payload.indexOf('ROOT:');
        if (rootIdx >= 0) {
          final start = rootIdx + 5;
          var end = start;
          while (end < payload.length &&
              payload[end] != '|' &&
              payload[end] != '\x1e' &&
              payload[end] != '\x1f') {
            end++;
          }
          if (end > start) {
            final root = payload.substring(start, end);
            (_keysByRoot[root] ??= <String>[]).add(key);
          }
        }
      }
      _isLoaded = _rawByWordKey.isNotEmpty;
    } catch (_) {
      _loadFuture = null;
    }
  }

  static String _normalizeSkeleton(String s) {
    return s
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640۞]'), '')
        .replaceAll('ٱ', 'ا')
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .trim();
  }

  static String _rawWordText(String rawPayload) =>
      rawPayload.split('\x1e').map((seg) => seg.split('\x1f').first).join();

  /// Deterministically maps a 0-based Mushaf word index `(surah, ayah, wordIndex0)`
  /// to a verified 1-based corpus `wordPos`. Never uses silent `±1` fallback;
  /// unverified records are isolated and return `null`.
  Future<WordLinguisticAnalysis?> getWordAnalysis({
    required int surah,
    required int ayah,
    required int wordIndex0,
    bool isTajweed = true,
    String? displayWord,
  }) async {
    await ensureLoaded();
    final uthmani = QuranWordTokenHelper.getReadableUthmaniWords(surah, ayah);
    int alignedIdx0 = wordIndex0;
    if (!isTajweed && displayWord != null && displayWord.trim().isNotEmpty) {
      final matchIdx = uthmani.indexOf(displayWord);
      if (matchIdx >= 0) alignedIdx0 = matchIdx;
    }

    final expectedText = (alignedIdx0 >= 0 && alignedIdx0 < uthmani.length)
        ? uthmani[alignedIdx0]
        : (displayWord ?? '');
    final expectedNorm = _normalizeSkeleton(expectedText);

    // 1. Direct canonical coordinate check (1-based)
    final directPos = alignedIdx0 + 1;
    final directRaw = _rawByWordKey['$surah:$ayah:$directPos'];
    if (directRaw != null) {
      final corpusNorm = _normalizeSkeleton(_rawWordText(directRaw));
      if (expectedNorm.isEmpty ||
          corpusNorm == expectedNorm ||
          corpusNorm.contains(expectedNorm) ||
          expectedNorm.contains(corpusNorm)) {
        return QuranLinguisticParser.parseWord(
          surah: surah,
          ayah: ayah,
          wordPos: directPos,
          rawSegments: directRaw,
        );
      }
    }

    // 2. Explicit token-verified mapping when Rasm Uthmani splits compound words
    //    (e.g. `يَـٰٓأَيُّهَا` counted as 1 token in QCF vs 2 in corpus).
    //    Only accepts a unique, text-verified skeleton match in the same ayah.
    if (expectedNorm.isNotEmpty) {
      final count = _wordCountByAyah['$surah:$ayah'] ?? 0;
      int? matchedPos;
      for (int pos = 1; pos <= count; pos++) {
        final raw = _rawByWordKey['$surah:$ayah:$pos'];
        if (raw == null) continue;
        if (_normalizeSkeleton(_rawWordText(raw)) == expectedNorm) {
          if (matchedPos != null) {
            // Ambiguous duplicate word in same ayah -> isolate (do not guess)
            return null;
          }
          matchedPos = pos;
        }
      }
      if (matchedPos != null) {
        return QuranLinguisticParser.parseWord(
          surah: surah,
          ayah: ayah,
          wordPos: matchedPos,
          rawSegments: _rawByWordKey['$surah:$ayah:$matchedPos']!,
        );
      }
    }

    // Unverified record isolated — never silently return an unverified word.
    return null;
  }

  /// Returns the number of corpus words indexed for `(surah, ayah)`.
  int corpusWordCountForAyah(int surah, int ayah) =>
      _wordCountByAyah['$surah:$ayah'] ?? 0;

  /// Returns all word linguistic analyses for an entire ayah.
  Future<List<WordLinguisticAnalysis>> getAyahAnalyses(
    int surah,
    int ayah,
  ) async {
    await ensureLoaded();
    final count = _wordCountByAyah['$surah:$ayah'] ?? 0;
    final out = <WordLinguisticAnalysis>[];
    for (int w = 1; w <= count; w++) {
      final raw = _rawByWordKey['$surah:$ayah:$w'];
      if (raw == null) continue;
      out.add(
        QuranLinguisticParser.parseWord(
          surah: surah,
          ayah: ayah,
          wordPos: w,
          rawSegments: raw,
        ),
      );
    }
    return out;
  }

  /// Instant offline search for all Quranic occurrences sharing [root].
  Future<List<RootOccurrence>> findByRoot(
    String root, {
    int limit = 100,
  }) async {
    await ensureLoaded();
    final keys = _keysByRoot[root.trim()];
    if (keys == null || keys.isEmpty) return const [];
    final out = <RootOccurrence>[];
    for (final key in keys) {
      if (out.length >= limit) break;
      final parts = key.split(':');
      if (parts.length != 3) continue;
      final s = int.tryParse(parts[0]);
      final a = int.tryParse(parts[1]);
      final w = int.tryParse(parts[2]);
      if (s == null || a == null || w == null) continue;
      final raw = _rawByWordKey[key] ?? '';
      final text = raw
          .split('\x1e')
          .map((seg) => seg.split('\x1f').first)
          .join();
      out.add(
        RootOccurrence(
          surah: s,
          ayah: a,
          wordPos: w,
          pageNumber: getPageNumber(s, a).clamp(1, 604),
          wordText: text,
        ),
      );
    }
    return out;
  }

  int totalOccurrencesForRoot(String root) =>
      _keysByRoot[root.trim()]?.length ?? 0;
}
