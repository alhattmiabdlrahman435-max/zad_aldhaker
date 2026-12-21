import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// A single reading variant within a v3 `qira2at.json` entry.
class NahhasQiraatReading {
  const NahhasQiraatReading({
    required this.tawjeeh,
    required this.bitmask,
    required this.rawiNames,
  });

  final String tawjeeh;
  final int bitmask;
  final List<String> rawiNames;

  /// Rawi index 1 (`r[1]`) is `قالون عن نافع`.
  bool get includesQaloon => (bitmask & (1 << 1)) != 0;

  /// All 20 Rawis (`(1 << 20) - 1 == 1048575`).
  bool get isAllRawis => bitmask == 1048575;
}

/// A word/phrase with Qira'at differences for a specific `(surah, ayah)`.
class NahhasQiraatPhraseDiff {
  const NahhasQiraatPhraseDiff({
    required this.phrase,
    required this.readings,
  });

  final String phrase;
  final List<NahhasQiraatReading> readings;
}

/// Independent v3 Ten Qira'at decoder strictly for Section 3 (`Nahhas` sheet).
/// Decodes `assets/quran/nahhas_qira2at_ten.json.gz` lazily and caches in memory.
class NahhasQiraatDecoder {
  NahhasQiraatDecoder._();
  static final NahhasQiraatDecoder instance = NahhasQiraatDecoder._();

  static const String assetPath = 'assets/quran/nahhas_qira2at_ten.json.gz';

  List<String>? _rawis;
  List<String>? _phrases;
  List<String>? _tawjeehat;
  final Map<String, List<dynamic>> _ayahIndex = {};
  Future<void>? _loadFuture;

  bool get isLoaded => _rawis != null;

  List<String> get rawiNames => _rawis ?? const [];

  /// Returns the set of rawi indices (1..19) that differ from Hafs (`r[0]`)
  /// on any phrase in `(surah, ayah)` along with a brief summary per rawi.
  Map<int, String> rawiDiffsVsHafs(int surah, int ayah) {
    final diffs = diffsForAyah(surah, ayah);
    final out = <int, List<String>>{};
    for (final d in diffs) {
      int hafsMask = 0;
      for (final r in d.readings) {
        if ((r.bitmask & 1) != 0) {
          hafsMask = r.bitmask;
          break;
        }
      }
      for (final r in d.readings) {
        if (r.bitmask == hafsMask || r.isAllRawis) continue;
        for (var i = 1; i < 20; i++) {
          if ((r.bitmask & (1 << i)) != 0) {
            out.putIfAbsent(i, () => []).add('${d.phrase}: ${r.tawjeeh}');
          }
        }
      }
    }
    return out.map((k, v) => MapEntry(k, v.take(2).join(' • ')));
  }

  Future<void> ensureLoaded() {
    if (_rawis != null) return Future.value();
    return _loadFuture ??= _load().whenComplete(() => _loadFuture = null);
  }

  Future<void> _load() async {
    try {
      final bd = await rootBundle.load(assetPath);
      final rawBytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
      final decoded =
          jsonDecode(utf8.decode(gzip.decode(rawBytes))) as Map<String, dynamic>;
      _rawis = ((decoded['r'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false);
      _phrases = ((decoded['P'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false);
      _tawjeehat = ((decoded['T'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false);

      final uList = (decoded['u'] as List?) ?? const [];
      for (final surahEntry in uList) {
        if (surahEntry is! List || surahEntry.length < 2) continue;
        final sNum = (surahEntry[0] as num).toInt();
        final ayahs = surahEntry[1] as List? ?? const [];
        for (final ayahEntry in ayahs) {
          if (ayahEntry is! List || ayahEntry.length < 2) continue;
          final aNum = (ayahEntry[0] as num).toInt();
          final diffs = ayahEntry[1] as List? ?? const [];
          _ayahIndex['$sNum:$aNum'] = diffs;
        }
      }
    } catch (_) {
      _rawis = const [];
      _phrases = const [];
      _tawjeehat = const [];
    }
  }

  List<NahhasQiraatPhraseDiff> diffsForAyah(int surah, int ayahKufi) {
    final rawis = _rawis;
    final phrases = _phrases;
    final tawjeehat = _tawjeehat;
    if (rawis == null || phrases == null || tawjeehat == null) return const [];
    final rawDiffs = _ayahIndex['$surah:$ayahKufi'];
    if (rawDiffs == null || rawDiffs.isEmpty) return const [];

    final out = <NahhasQiraatPhraseDiff>[];
    for (final item in rawDiffs) {
      if (item is! List || item.length < 2) continue;
      final pIdx = (item[0] as num).toInt();
      final phrase = (pIdx >= 0 && pIdx < phrases.length) ? phrases[pIdx] : '';
      final rawReadings = item[1] as List? ?? const [];
      final readings = <NahhasQiraatReading>[];
      for (final rItem in rawReadings) {
        if (rItem is! List || rItem.length < 2) continue;
        final mask = (rItem[0] as num).toInt();
        final tIdx = (rItem[1] as num).toInt();
        final taw = (tIdx >= 0 && tIdx < tawjeehat.length) ? tawjeehat[tIdx] : '';
        final names = <String>[];
        for (var i = 0; i < rawis.length; i++) {
          if ((mask & (1 << i)) != 0) names.add(rawis[i]);
        }
        readings.add(
          NahhasQiraatReading(tawjeeh: taw, bitmask: mask, rawiNames: names),
        );
      }
      if (readings.isNotEmpty) {
        out.add(NahhasQiraatPhraseDiff(phrase: phrase, readings: readings));
      }
    }
    return out;
  }

  void clearForTest() {
    _rawis = null;
    _phrases = null;
    _tawjeehat = null;
    _ayahIndex.clear();
  }

  static final RegExp _diacRe = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u06DF-\u06E8\u06EA-\u06ED\u08D3-\u08FF]',
  );
  static final RegExp _nonArRe = RegExp(r'[^\u0621-\u064A\s]');

  static String _norm(String s, {bool dropAlef = false}) {
    var out = s
        .replaceAll(_diacRe, '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ء', '')
        .replaceAll(_nonArRe, '');
    if (dropAlef) out = out.replaceAll('ا', '');
    return out.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Restores 100% exact Uthmani tashkeel for a bare Qira'at phrase (`أأنذرتهم`,
  /// `مالك`, `فيكم رسولا`, etc.) by matching against the fully-voweled ayah text.
  static String vocalizePhraseFromAyah(String barePhrase, String voweledAyah) {
    final trimmed = barePhrase.trim();
    if (trimmed.isEmpty || voweledAyah.trim().isEmpty) return trimmed;
    if (_diacRe.hasMatch(trimmed)) return trimmed;

    final ayahWords = voweledAyah.trim().split(RegExp(r'\s+'));
    final pWords = _norm(trimmed).split(' ').where((w) => w.isNotEmpty).toList();
    if (pWords.isEmpty || ayahWords.isEmpty) return trimmed;
    final k = pWords.length;
    final n = ayahWords.length;

    // 1. Exact normalized word-window match
    final aNorm = ayahWords.map(_norm).toList(growable: false);
    if (k <= n) {
      for (var i = 0; i <= n - k; i++) {
        var ok = true;
        for (var j = 0; j < k; j++) {
          if (aNorm[i + j] != pWords[j]) {
            ok = false;
            break;
          }
        }
        if (ok) return ayahWords.sublist(i, i + k).join(' ');
      }
    }

    // 2. Alef-agnostic Uthmani match (e.g. أأنذرتهم <-> ءَأَنذَرْتَهُمْ, الكتاب <-> ٱلْكِتَٰبَ)
    final pNoA = trimmed
        .split(RegExp(r'\s+'))
        .map((w) => _norm(w, dropAlef: true))
        .where((w) => w.isNotEmpty)
        .toList();
    final aNoA =
        ayahWords.map((w) => _norm(w, dropAlef: true)).toList(growable: false);
    if (pNoA.length == k && k <= n) {
      for (var i = 0; i <= n - k; i++) {
        var ok = true;
        for (var j = 0; j < k; j++) {
          if (aNoA[i + j] != pNoA[j]) {
            ok = false;
            break;
          }
        }
        if (ok) return ayahWords.sublist(i, i + k).join(' ');
      }
    }

    // 3. Joined skeleton match (e.g. يا أيها <-> يَٰٓأَيُّهَا)
    final pJoin = pNoA.join();
    if (pJoin.isNotEmpty) {
      final minWin = (k - 1).clamp(1, n);
      final maxWin = (k + 2).clamp(1, n);
      for (var win = minWin; win <= maxWin; win++) {
        for (var i = 0; i <= n - win; i++) {
          if (aNoA.sublist(i, i + win).join() == pJoin) {
            return ayahWords.sublist(i, i + win).join(' ');
          }
        }
      }
    }

    // 4. Single-word substring fallback
    if (pNoA.length == 1 && pNoA.first.length >= 2) {
      final t = pNoA.first;
      for (var i = 0; i < n; i++) {
        if (aNoA[i].contains(t) || t.contains(aNoA[i])) {
          return ayahWords[i];
        }
      }
    }
    return trimmed;
  }
}
