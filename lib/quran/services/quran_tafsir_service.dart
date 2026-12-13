import 'dart:convert';
import 'dart:io' show gzip;
import 'package:flutter/services.dart' show rootBundle;
import 'package:quran_with_tafsir/quran_with_tafsir.dart' as qwt;

/// Structured reflection, directives, practical actions, and vocabulary
/// from the authentic scholarly project *Al-Quran Tadabbur wa 'Amal*.
class TadabburEntry {
  final List<String> stops;
  final List<String> directives;
  final List<String> actions;
  final List<String> wordMeanings;

  const TadabburEntry({
    this.stops = const [],
    this.directives = const [],
    this.actions = const [],
    this.wordMeanings = const [],
  });

  bool get isEmpty =>
      stops.isEmpty &&
      directives.isEmpty &&
      actions.isEmpty &&
      wordMeanings.isEmpty;
}

/// Verified Prophetic Hadith linked to an ayah with explicit source attribution.
class AyahHadithItem {
  final String text;
  final String source;

  const AyahHadithItem({
    required this.text,
    required this.source,
  });
}

/// Complete offline scholarly package for a single Quranic ayah.
class AyahScholarlyBundle {
  final String? tafsirSaadi;
  final String? saadiGroupedNote;
  final String? tafsirMuyassar;
  final String? englishTranslation;
  final List<String> asbabAlNuzul;
  final List<AyahHadithItem> hadiths;
  final TadabburEntry? tadabbur;

  const AyahScholarlyBundle({
    this.tafsirSaadi,
    this.saadiGroupedNote,
    this.tafsirMuyassar,
    this.englishTranslation,
    this.asbabAlNuzul = const [],
    this.hadiths = const [],
    this.tadabbur,
  });
}

/// Offline scholarly Quran service providing:
/// 1. Tafsir Al-Sa'di (تيسير الكريم الرحمن)
/// 2. Al-Quran Tadabbur wa 'Amal (الوقفات التدبرية، التوجيهات، العمل بالآيات، معاني الكلمات)
/// 3. Authentic Asbab al-Nuzul (صحيح أسباب النزول)
/// 4. Verified Prophetic Hadiths linked to ayahs (تفسير ابن كثير ومجموعة QH)
/// 5. Tafsir Al-Muyassar, Saheeh International translation, and Sajda metadata
class QuranTafsirService {
  static final qwt.QuranService _service = qwt.QuranService.instance;

  static Future<void>? _loadFuture;
  static bool _isLoaded = false;

  static List<String> _saadiTexts = const [];
  static Map<String, int> _saadiMap = const {};

  static List<TadabburEntry> _tadabburUnits = const [];
  static Map<String, int> _tadabburMap = const {};

  static Map<String, List<String>> _asbabMap = const {};
  static Map<String, List<AyahHadithItem>> _hadithMap = const {};

  static bool get isLoaded => _isLoaded;

  /// Loads and caches all compressed offline scholarly datasets into memory once.
  static Future<void> ensureLoaded() {
    if (_isLoaded) return Future.value();
    return _loadFuture ??= _loadAllAssets();
  }

  static Future<Map<String, dynamic>?> _decodeGzipJsonAsset(String path) async {
    try {
      final byteData = await rootBundle.load(path);
      final compressed = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      final rawBytes = gzip.decode(compressed);
      final decoded = jsonDecode(utf8.decode(rawBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Safely degrade if an individual asset fails to load
    }
    return null;
  }

  static Future<void> _loadAllAssets() async {
    try {
      final results = await Future.wait([
        _decodeGzipJsonAsset('assets/quran/tafsir_saadi.json.gz'),
        _decodeGzipJsonAsset('assets/quran/tadabbur_wa_amal.json.gz'),
        _decodeGzipJsonAsset('assets/quran/asbab_al_nuzul.json.gz'),
        _decodeGzipJsonAsset('assets/quran/hadith_per_ayah.json.gz'),
      ]);

      final saadiJson = results[0];
      if (saadiJson != null) {
        _saadiTexts = (saadiJson['texts'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false);
        final rawMap = saadiJson['map'] as Map? ?? const {};
        _saadiMap = {
          for (final e in rawMap.entries)
            e.key.toString(): (e.value as num).toInt(),
        };
      }

      final tadJson = results[1];
      if (tadJson != null) {
        _tadabburUnits = (tadJson['units'] as List? ?? const []).map((u) {
          final map = Map<String, dynamic>.from(u as Map);
          List<String> strList(String k) => (map[k] as List? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList(growable: false);
          return TadabburEntry(
            stops: strList('w'),
            directives: strList('t'),
            actions: strList('a'),
            wordMeanings: strList('m'),
          );
        }).toList(growable: false);
        final rawMap = tadJson['map'] as Map? ?? const {};
        _tadabburMap = {
          for (final e in rawMap.entries)
            e.key.toString(): (e.value as num).toInt(),
        };
      }

      final asbabJson = results[2];
      if (asbabJson != null) {
        final rawMap = asbabJson['map'] as Map? ?? const {};
        _asbabMap = {
          for (final e in rawMap.entries)
            e.key.toString(): (e.value as List)
                .map((item) => item.toString())
                .toList(growable: false),
        };
      }

      final hadithJson = results[3];
      if (hadithJson != null) {
        final rawMap = hadithJson['map'] as Map? ?? const {};
        _hadithMap = {
          for (final e in rawMap.entries)
            e.key.toString(): (e.value as List).map((item) {
              final m = Map<String, dynamic>.from(item as Map);
              return AyahHadithItem(
                text: (m['t'] ?? '').toString(),
                source: (m['src'] ?? '').toString(),
              );
            }).toList(growable: false),
        };
      }

      _isLoaded = true;
    } catch (_) {
      _loadFuture = null;
    }
  }

  /// Synchronous lookup for Tafsir Al-Sa'di once [ensureLoaded] completes.
  /// Falls back to the nearest preceding grouped ayah in the same surah if Al-Sa'di
  /// commented on consecutive short verses as one unit.
  static ({String? text, String? note}) getTafsirAlSaadi(
    int surahNumber,
    int ayahNumber,
  ) {
    final key = '$surahNumber:$ayahNumber';
    final exactIdx = _saadiMap[key];
    if (exactIdx != null && exactIdx >= 0 && exactIdx < _saadiTexts.length) {
      return (text: _saadiTexts[exactIdx], note: null);
    }
    for (int prev = ayahNumber - 1; prev >= 1 && ayahNumber - prev <= 15; prev--) {
      final pIdx = _saadiMap['$surahNumber:$prev'];
      if (pIdx != null && pIdx >= 0 && pIdx < _saadiTexts.length) {
        return (
          text: _saadiTexts[pIdx],
          note: 'ورد تفسير هذه الآية متصلاً ضمن الآية $prev في تفسير السعدي',
        );
      }
    }
    return (text: null, note: null);
  }

  /// Synchronous lookup for *Al-Quran Tadabbur wa 'Amal* for this ayah's page unit.
  static TadabburEntry? getTadabbur(int surahNumber, int ayahNumber) {
    final idx = _tadabburMap['$surahNumber:$ayahNumber'];
    if (idx == null || idx < 0 || idx >= _tadabburUnits.length) return null;
    final entry = _tadabburUnits[idx];
    return entry.isEmpty ? null : entry;
  }

  /// Authentic Asbab al-Nuzul for [surahNumber]:[ayahNumber] if established.
  static List<String> getAsbabAlNuzul(int surahNumber, int ayahNumber) {
    return _asbabMap['$surahNumber:$ayahNumber'] ?? const [];
  }

  /// Verified Prophetic Hadiths related to [surahNumber]:[ayahNumber].
  static List<AyahHadithItem> getHadiths(int surahNumber, int ayahNumber) {
    return _hadithMap['$surahNumber:$ayahNumber'] ?? const [];
  }

  /// Returns a bundle synchronously if [ensureLoaded] has already finished, or `null`.
  static AyahScholarlyBundle? getCachedBundleIfLoaded(
    int surahNumber,
    int ayahNumber,
  ) {
    if (!_isLoaded) return null;
    final saadi = getTafsirAlSaadi(surahNumber, ayahNumber);
    return AyahScholarlyBundle(
      tafsirSaadi: saadi.text,
      saadiGroupedNote: saadi.note,
      tafsirMuyassar: getTafsirAlMuyassar(surahNumber, ayahNumber),
      englishTranslation: getEnglishTranslation(surahNumber, ayahNumber),
      asbabAlNuzul: getAsbabAlNuzul(surahNumber, ayahNumber),
      hadiths: getHadiths(surahNumber, ayahNumber),
      tadabbur: getTadabbur(surahNumber, ayahNumber),
    );
  }

  /// Loads datasets if needed and returns the full scholarly bundle for [surahNumber]:[ayahNumber].
  static Future<AyahScholarlyBundle> getScholarlyBundle(
    int surahNumber,
    int ayahNumber,
  ) async {
    await ensureLoaded();
    return getCachedBundleIfLoaded(surahNumber, ayahNumber)!;
  }

  /// Returns Arabic Tafsir Al-Muyassar (التفسير الميسر) for [surahNumber]:[ayahNumber].
  static String? getTafsirAlMuyassar(int surahNumber, int ayahNumber) {
    try {
      final tafsirMap = _service.getTafsir(surahNumber);
      final text = tafsirMap[ayahNumber]?.trim();
      if (text == null || text.isEmpty) return null;
      return text;
    } catch (_) {
      return null;
    }
  }

  /// Returns English Saheeh International translation for [surahNumber]:[ayahNumber].
  static String? getEnglishTranslation(int surahNumber, int ayahNumber) {
    try {
      final ayah = _service.getAyah(
        surahNumber,
        ayahNumber,
        language: qwt.QuranLanguage.english,
      );
      final text = ayah.text.trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// Returns clean Arabic text for [surahNumber]:[ayahNumber] (fallback/share helper).
  static String? getArabicAyahText(int surahNumber, int ayahNumber) {
    try {
      final ayah = _service.getAyah(surahNumber, ayahNumber);
      final text = ayah.text.trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// Whether [surahNumber]:[ayahNumber] contains a Tilawah Sajda.
  static bool isSajda(int surahNumber, int ayahNumber) {
    try {
      return _service.isSajda(surahNumber, ayahNumber);
    } catch (_) {
      return false;
    }
  }
}
