import 'dart:convert';
import 'dart:io' show gzip;
import 'package:flutter/services.dart' show rootBundle;
import '../models/asma_husna_models.dart';
import '../utils/arabic_utils.dart';

/// Loads the bundled, offline Names of Allah dataset once and serves search.
class AsmaHusnaService {
  static const _assetPath = 'assets/names/asma_husna.json.gz';
  static AsmaHusnaData? _cache;

  static Future<AsmaHusnaData> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final bytes = (await rootBundle.load(_assetPath)).buffer.asUint8List();
    final json = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
    final data = AsmaHusnaData(
      source: json['source'] as String,
      dataset: json['dataset'] as String,
      names: [
        for (final n in json['names'] as List)
          AsmaHusnaName.fromJson(n as Map<String, dynamic>),
      ],
    );
    return _cache = data;
  }

  /// Matches the name, meaning, or its number (Arabic or Latin digits).
  static List<AsmaHusnaName> search(List<AsmaHusnaName> all, String query) {
    final q = normalizeArabic(query.trim());
    if (q.isEmpty) return all;
    final number = int.tryParse(_latinDigits(q));
    return all.where((n) {
      if (number != null && n.number == number) return true;
      return normalizeArabic(n.plain).contains(q) ||
          normalizeArabic(n.meaning).contains(q);
    }).toList();
  }

  static String _latinDigits(String s) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = ar.indexOf(c);
      b.write(i >= 0 ? '$i' : c);
    }
    return b.toString();
  }

  /// Deterministic "name of the day" (cycles through all 99).
  static AsmaHusnaName nameOfDay(List<AsmaHusnaName> all, DateTime now) {
    final day = DateTime(now.year, now.month, now.day)
        .difference(DateTime(2024, 1, 1))
        .inDays;
    return all[day % all.length];
  }
}
