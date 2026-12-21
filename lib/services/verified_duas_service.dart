import 'dart:convert';
import 'dart:io' show gzip;
import 'package:flutter/services.dart' show rootBundle;
import '../models/verified_duas_models.dart';
import '../utils/arabic_utils.dart';

class VerifiedDuasService {
  static const _assetPath = 'assets/duas/verified_duas_dorar.json.gz';
  static const favPrefKey = 'verified_duas_favs_v1';
  static VerifiedDuasData? _cache;

  static Future<VerifiedDuasData> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final bytes = (await rootBundle.load(_assetPath)).buffer.asUint8List();
    final map =
        jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
    final sources = (map['sources'] as Map<String, dynamic>?) ?? const {};
    final data = VerifiedDuasData(
      duasSource: (sources['duas'] ?? '') as String,
      morningEveningSource: (sources['morning_evening'] ?? '') as String,
      duas: [
        for (final x in (map['duas'] as List? ?? const []))
          VerifiedDuaItem.fromJson(x as Map<String, dynamic>),
      ],
      morningEvening: [
        for (final x in (map['morning_evening'] as List? ?? const []))
          VerifiedMorningEveningItem.fromJson(x as Map<String, dynamic>),
      ],
      auditNotes: [
        for (final x in (map['audit_notes'] as List? ?? const []))
          VerifiedAuditNote.fromJson(x as Map<String, dynamic>),
      ],
    );
    return _cache = data;
  }

  static List<VerifiedDuaItem> filterDuas(
    List<VerifiedDuaItem> items, {
    required String query,
    required String filter, // all | quran | hadith | fav
    Set<String> favs = const {},
  }) {
    final q = normalizeArabic(query.trim());
    return items.where((d) {
      if (filter == 'quran' && !d.isQuran) return false;
      if (filter == 'hadith' && d.isQuran) return false;
      if (filter == 'fav' && !favs.contains(d.favKey)) return false;
      if (q.isEmpty) return true;
      return normalizeArabic(d.text).contains(q) ||
          normalizeArabic(d.source).contains(q) ||
          normalizeArabic(d.rawi).contains(q) ||
          normalizeArabic(d.book).contains(q) ||
          normalizeArabic(d.takhrij).contains(q);
    }).toList();
  }

  static List<VerifiedMorningEveningItem> filterMorningEvening(
    List<VerifiedMorningEveningItem> items, {
    required String query,
    required int periodFilter, // -1=all, 1=morning, 2=evening
  }) {
    final q = normalizeArabic(query.trim());
    return items.where((m) {
      if (periodFilter == 1 && m.period == 2) return false;
      if (periodFilter == 2 && m.period == 1) return false;
      if (q.isEmpty) return true;
      return normalizeArabic(m.text).contains(q) ||
          normalizeArabic(m.fadl).contains(q) ||
          normalizeArabic(m.source).contains(q);
    }).toList();
  }
}
