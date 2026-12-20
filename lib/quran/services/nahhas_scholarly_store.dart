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

  Map<String, String>? _e3rab;
  Map<String, String>? _moyasar;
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
