import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class NahhasWordMeaning {
  const NahhasWordMeaning({required this.word, required this.meaning});
  final String word;
  final String meaning;
}

/// Independent Section 3 scholarly data store (I'rab, Tafsir Al-Muyassar, and
/// Words Meaning) loaded lazily from `assets/quran/nahhas_scholarly/*.json.gz`.
/// Strictly isolated from Sections 1 & 2.
class NahhasScholarlyStore {
  NahhasScholarlyStore._();
  static final NahhasScholarlyStore instance = NahhasScholarlyStore._();

  static const String _e3rabAsset =
      'assets/quran/nahhas_scholarly/nahhas_e3rab.json.gz';
  static const String _moyasarAsset =
      'assets/quran/nahhas_scholarly/nahhas_moyasar.json.gz';
  static const String _wordsAsset =
      'assets/quran/nahhas_scholarly/nahhas_words_meaning.json.gz';
  static const String _saadyAsset =
      'assets/quran/nahhas_scholarly/nahhas_saady.json.gz';
  static const String _mokhtasarAsset =
      'assets/quran/nahhas_scholarly/nahhas_mokhtasar.json.gz';
  static const String _jalalaynAsset =
      'assets/quran/nahhas_scholarly/nahhas_jalalayn.json.gz';
  static const String _katherAsset =
      'assets/quran/nahhas_scholarly/nahhas_kather.json.gz';
  static const String _tabaryAsset =
      'assets/quran/nahhas_scholarly/nahhas_tabary.json.gz';
  static const String _englishAsset =
      'assets/quran/nahhas_scholarly/nahhas_english.json.gz';
  static const String _asbabAsset =
      'assets/quran/nahhas_scholarly/nahhas_asbab.json.gz';
  static const String _mutashabihatAsset =
      'assets/quran/nahhas_scholarly/nahhas_mutashabihat.json.gz';

  Map<String, String>? _e3rab;
  Map<String, String>? _moyasar;
  Map<String, String>? _saady;
  Map<String, String>? _mokhtasar;
  Map<String, String>? _jalalayn;
  Map<String, String>? _kather;
  Map<String, String>? _tabary;
  Map<String, String>? _english;
  Map<String, String>? _asbab;
  Map<String, List<String>>? _mutashabihat;
  Map<String, List<NahhasWordMeaning>>? _words;

  Future<Map<String, dynamic>> _loadGzMap(String assetPath) async {
    final bd = await rootBundle.load(assetPath);
    final raw = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    final decoded = utf8.decode(gzip.decode(raw));
    return jsonDecode(decoded) as Map<String, dynamic>;
  }

  Future<String?> irabForAyah(int surah, int ayahKufi) async {
    _e3rab ??= (await _loadGzMap(_e3rabAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _e3rab!['$surah:$ayahKufi'];
  }

  Future<String?> tafsirForAyah(int surah, int ayahKufi) async {
    _moyasar ??= (await _loadGzMap(_moyasarAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _moyasar!['$surah:$ayahKufi'];
  }

  Future<String?> saadyForAyah(int surah, int ayahKufi) async {
    _saady ??= (await _loadGzMap(_saadyAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _saady!['$surah:$ayahKufi'];
  }

  Future<String?> mokhtasarForAyah(int surah, int ayahKufi) async {
    _mokhtasar ??= (await _loadGzMap(_mokhtasarAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _mokhtasar!['$surah:$ayahKufi'];
  }

  Future<String?> jalalaynForAyah(int surah, int ayahKufi) async {
    _jalalayn ??= (await _loadGzMap(_jalalaynAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _jalalayn!['$surah:$ayahKufi'];
  }

  Future<String?> katherForAyah(int surah, int ayahKufi) async {
    _kather ??= (await _loadGzMap(_katherAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _kather!['$surah:$ayahKufi'];
  }

  Future<String?> tabaryForAyah(int surah, int ayahKufi) async {
    _tabary ??= (await _loadGzMap(_tabaryAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _tabary!['$surah:$ayahKufi'];
  }

  Future<String?> englishForAyah(int surah, int ayahKufi) async {
    _english ??= (await _loadGzMap(_englishAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _english!['$surah:$ayahKufi'];
  }

  Future<String?> asbabForAyah(int surah, int ayahKufi) async {
    _asbab ??= (await _loadGzMap(_asbabAsset))
        .map((k, v) => MapEntry(k, v.toString()));
    return _asbab!['$surah:$ayahKufi'];
  }

  Future<List<String>> mutashabihatForAyah(int surah, int ayahKufi) async {
    if (_mutashabihat == null) {
      final raw = await _loadGzMap(_mutashabihatAsset);
      final map = <String, List<String>>{};
      raw.forEach((k, v) {
        if (v is List) {
          map[k] = v.map((e) => e.toString()).toList(growable: false);
        }
      });
      _mutashabihat = map;
    }
    return _mutashabihat!['$surah:$ayahKufi'] ?? const [];
  }

  Future<List<NahhasWordMeaning>> wordsMeaningForAyah(
    int surah,
    int ayahKufi,
  ) async {
    if (_words == null) {
      final raw = await _loadGzMap(_wordsAsset);
      final map = <String, List<NahhasWordMeaning>>{};
      raw.forEach((k, v) {
        if (v is List) {
          map[k] = [
            for (final item in v)
              if (item is List && item.length >= 2)
                NahhasWordMeaning(
                  word: item[0].toString(),
                  meaning: item[1].toString(),
                ),
          ];
        }
      });
      _words = map;
    }
    return _words!['$surah:$ayahKufi'] ?? const [];
  }

  /// Classifies whether a Qira'at reading affects grammar/morphology/meaning
  /// (خلاف نحوي/صرفي/فرشي) vs purely phonetic Usool (أصل صوتي وأدائي).
  static bool isGrammaticalOrFarsh(String tawjeeh) {
    final t = tawjeeh.trim();
    const phoneticOnly = [
      'بصلة ميم الجمع',
      'بضم ميم الجمع',
      'إسكان ميم الجمع',
      'بالإمالة',
      'بالتقليل',
      'بالفتح',
      'بتسهيل',
      'بالنقل',
      'بالسكت',
      'بترك السكت',
      'بالإدغام',
      'بإدغام',
      'بإظهار',
      'بالتوسط',
      'بالقصر',
      'بالإشباع',
      'بالمد',
      'بترقيق',
      'بتغليظ',
      'بتفخيم',
      'بالوصل',
      'بإبدال الهمز',
      'بإبدال الثانية',
    ];
    const grammaticalSignals = [
      'بضم ',
      'بفتح ',
      'بكسر ',
      'بنصب',
      'برفع',
      'بجر',
      'بتشديد',
      'بتخفيف',
      'بحذف الألف',
      'بإثبات الألف',
      'بياء الغيب',
      'بتاء الخطاب',
      'بنون',
      'بالتذكير',
      'بالتأنيث',
      'بالجمع',
      'بالإفراد',
      'بالتوحيد',
      'مبني للمجهول',
      'مبني للمعلوم',
      'بالبناء للمفعول',
      'بإسكان ال',
    ];
    if (grammaticalSignals.any(t.contains)) return true;
    if (phoneticOnly.any(t.contains)) return false;
    return true;
  }
}
