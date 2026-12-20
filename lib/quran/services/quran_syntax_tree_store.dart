import 'dart:convert';
import 'dart:io' show File, gzip;
import 'package:flutter/services.dart' show rootBundle;
import '../models/quran_syntax_tree_models.dart';
import 'quran_linguistic_store.dart';

/// Offline Quranic Syntactic Dependency Treebank store backed by the
/// MIT-licensed `assets/quran/quran_syntax_tree.tsv.gz` asset (76,653 words,
/// 106,781 verified dependency edges across all 114 Surahs / 6,236 Ayahs,
/// derived from NoorBayan Extended Quranic Treebank — EQTB).
class QuranSyntaxTreeStore {
  QuranSyntaxTreeStore._();

  static final QuranSyntaxTreeStore instance = QuranSyntaxTreeStore._();

  static const String _assetPath = 'assets/quran/quran_syntax_tree.tsv.gz';
  static const String sourceAttribution =
      'NoorBayan Extended Quranic Treebank (EQTB) • MIT License';

  Future<void>? _loadFuture;
  bool _isLoaded = false;

  /// `'surah:ayah:wordPos'` (1-based) -> compact raw edge payload.
  final Map<String, String> _rawByWordKey = {};

  /// `'surah:ayah'` -> sorted 1-based word positions indexed in the syntax asset
  /// (enables standalone tree construction even without morphology enrichment).
  final Map<String, List<int>> _wordPositionsByAyah = {};

  bool get isLoaded => _isLoaded;
  int get totalIndexedWords => _rawByWordKey.length;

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
        final localFile = File(_assetPath);
        if (!await localFile.exists()) return;
        compressed = await localFile.readAsBytes();
      }
      final rawText = utf8.decode(gzip.decode(compressed));
      for (final line in const LineSplitter().convert(rawText)) {
        final tabIdx = line.indexOf('\t');
        if (tabIdx <= 0) continue;
        final key = line.substring(0, tabIdx);
        _rawByWordKey[key] = line.substring(tabIdx + 1);
        final parts = key.split(':');
        if (parts.length == 3) {
          final wPos = int.tryParse(parts[2]);
          if (wPos != null) {
            (_wordPositionsByAyah['${parts[0]}:${parts[1]}'] ??= <int>[])
                .add(wPos);
          }
        }
      }
      for (final list in _wordPositionsByAyah.values) {
        list.sort();
      }
      _isLoaded = _rawByWordKey.isNotEmpty;
    } catch (_) {
      _loadFuture = null;
    }
  }

  /// Returns verified syntactic dependency edges for `(surah, ayah, wordPos)`.
  Future<List<WordSyntaxEdge>> getWordEdges(
    int surah,
    int ayah,
    int wordPos,
  ) async {
    await ensureLoaded();
    return _parseEdges(_rawByWordKey['$surah:$ayah:$wordPos']);
  }

  /// Synchronous lookup if already loaded.
  List<WordSyntaxEdge> getWordEdgesIfLoaded(
    int surah,
    int ayah,
    int wordPos,
  ) =>
      _parseEdges(_rawByWordKey['$surah:$ayah:$wordPos']);

  static List<WordSyntaxEdge> _parseEdges(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final out = <WordSyntaxEdge>[];
    for (final entry in raw.split('\x1e')) {
      final p = entry.split('\x1f');
      if (p.length < 7) continue;
      out.add(
        WordSyntaxEdge(
          segmentType: p[0],
          segmentText: p[1],
          relationAr: p[2],
          relationPhraseAr: p[3],
          headWordPos: int.tryParse(p[4]) ?? 0,
          headText: p[5],
          headPosAr: p[6],
        ),
      );
    }
    return out;
  }

  /// Builds the full interactive syntactic dependency tree for an entire ayah,
  /// linking every word to its verified Head Word and Dependent words.
  ///
  /// Morphology enrichment from [QuranLinguisticStore] is optional: if
  /// [includeMorphologyEnrichment] is `false` or morphology data is unavailable,
  /// the tree still renders all verified EQTB words, edges, heads, and
  /// dependents without failing.
  Future<List<AyahSyntaxTreeNode>> getAyahSyntaxNodes(
    int surah,
    int ayah, {
    bool includeMorphologyEnrichment = true,
  }) async {
    await ensureLoaded();

    final analysisByPos = <int, dynamic>{};
    if (includeMorphologyEnrichment) {
      try {
        await QuranLinguisticStore.instance.ensureLoaded();
        final analyses = await QuranLinguisticStore.instance.getAyahAnalyses(
          surah,
          ayah,
        );
        for (final a in analyses) {
          analysisByPos[a.wordPos] = a;
        }
      } catch (_) {
        // Gracefully continue with standalone syntax tree if morphology fails
      }
    }

    final positions = analysisByPos.isNotEmpty
        ? (analysisByPos.keys.toList()..sort())
        : List<int>.from(_wordPositionsByAyah['$surah:$ayah'] ?? const <int>[]);
    if (positions.isEmpty) return const [];

    final edgesByPos = <int, List<WordSyntaxEdge>>{};
    final dependentsByHead = <int, List<int>>{};

    for (final pos in positions) {
      final edges = _parseEdges(_rawByWordKey['$surah:$ayah:$pos']);
      edgesByPos[pos] = edges;
      for (final e in edges) {
        if (e.headWordPos > 0 && e.headWordPos != pos) {
          final list = dependentsByHead[e.headWordPos] ??= <int>[];
          if (!list.contains(pos)) list.add(pos);
        }
      }
    }

    return positions.map((pos) {
      final edges = edgesByPos[pos] ?? const <WordSyntaxEdge>[];
      final morph = analysisByPos[pos];
      final wordText = morph != null
          ? morph.wordText as String
          : _fallbackWordTextFromEdges(edges);
      final posAr = morph != null
          ? morph.posAr as String
          : (edges.isNotEmpty ? edges.first.displayRelationAr : 'كلمة');
      final caseAr = morph?.grammaticalCaseAr as String?;
      return AyahSyntaxTreeNode(
        surah: surah,
        ayah: ayah,
        wordPos: pos,
        wordText: wordText,
        posAr: posAr,
        root: morph?.root as String?,
        grammaticalCaseAr: caseAr,
        caseSignAr: inferVisibleCaseSignAr(wordText, caseAr),
        morphSummaryAr: morph != null
            ? morph.irabSummaryAr as String
            : (edges.isNotEmpty ? edges.first.explanationAr : ''),
        edges: edges,
        dependentWordPositions: dependentsByHead[pos] ?? const <int>[],
      );
    }).toList(growable: false);
  }

  static String _fallbackWordTextFromEdges(List<WordSyntaxEdge> edges) {
    if (edges.isEmpty) return '';
    final prefixes = edges
        .where((e) => e.segmentType == 'P')
        .map((e) => e.segmentText)
        .join();
    final stems = edges
        .where((e) => e.segmentType == 'S')
        .map((e) => e.segmentText)
        .join();
    final suffixes = edges
        .where((e) => e.segmentType == 'U')
        .map((e) => e.segmentText)
        .join();
    final combined = '$prefixes$stems$suffixes'.trim();
    return combined.isNotEmpty ? combined : edges.first.segmentText;
  }

  /// Deterministically identifies the visible Arabic case sign (علامة الإعراب)
  /// strictly from the Uthmani final diacritic when [caseAr] is verified;
  /// returns `null` rather than guessing when the sign is not overtly visible.
  static String? inferVisibleCaseSignAr(String wordText, String? caseAr) {
    if (caseAr == null || wordText.isEmpty) return null;
    final trimmed = wordText.trim();
    if (trimmed.isEmpty) return null;
    final last = trimmed.codeUnitAt(trimmed.length - 1);
    // Damma (0x064F) / Dammatan (0x064C)
    if (caseAr == 'مرفوع' && (last == 0x064F || last == 0x064C)) {
      return 'الضمة الظاهرة';
    }
    // Fatha (0x064E) / Fathatan (0x064B)
    if (caseAr == 'منصوب' && (last == 0x064E || last == 0x064B)) {
      return 'الفتحة الظاهرة';
    }
    // Kasra (0x0650) / Kasratan (0x064D)
    if (caseAr == 'مجرور' && (last == 0x0650 || last == 0x064D)) {
      return 'الكسرة الظاهرة';
    }
    // Sukun (0x0652) / Quranic small high headless kha (0x06E1)
    if (caseAr == 'مجزوم' && (last == 0x0652 || last == 0x06E1)) {
      return 'السكون الظاهر';
    }
    return null;
  }
}
