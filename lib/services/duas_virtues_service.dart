import 'dart:convert';
import 'dart:io' show gzip;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/duas_virtues_models.dart';
import '../utils/arabic_utils.dart';

/// Offline loader, search, and favorites manager for Hisn al-Muslim (MIT)
/// and Authenticated Virtues & Hadiths (Sahihayn + Nawawi + Qudsi, Unlicense).
class DuasVirtuesService {
  static const _hisnAsset = 'assets/duas/hisn_almuslim.json.gz';
  static const _virtuesAsset = 'assets/duas/virtues_hadiths.json.gz';

  static const hisnFavPrefKey = 'hisn_duas_favs_v1';
  static const virtuesFavPrefKey = 'virtues_hadiths_favs_v1';
  static const asmaFavPrefKey = 'asma_husna_favs_v1';

  static HisnData? _hisnCache;
  static VirtuesData? _virtuesCache;

  static const Map<String, String> hisnCategoryLabels = {
    'all': 'الكل',
    'fav': 'المفضلة',
    'daily': 'اليوم والليلة',
    'prayer': 'الصلاة والمسجد',
    'distress': 'الكرب والمرض',
    'home_life': 'البيت والحياة',
    'travel_nature': 'السفر والطبيعة',
    'hajj': 'الحج والعمرة',
    'dhikr_general': 'ذكر ودعاء عام',
  };

  static Future<HisnData> loadHisn() async {
    final cached = _hisnCache;
    if (cached != null) return cached;
    final bytes = (await rootBundle.load(_hisnAsset)).buffer.asUint8List();
    final map =
        jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
    final data = HisnData(
      source: (map['source'] ?? '') as String,
      dataset: (map['dataset'] ?? '') as String,
      chapters: [
        for (final c in (map['chapters'] as List? ?? const []))
          HisnChapter.fromJson(c as Map<String, dynamic>),
      ],
    );
    return _hisnCache = data;
  }

  static Future<VirtuesData> loadVirtues() async {
    final cached = _virtuesCache;
    if (cached != null) return cached;
    final bytes = (await rootBundle.load(_virtuesAsset)).buffer.asUint8List();
    final map =
        jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
    final data = VirtuesData(
      dataset: (map['dataset'] ?? '') as String,
      collections: [
        for (final c in (map['collections'] as List? ?? const []))
          VirtueCollection.fromJson(c as Map<String, dynamic>),
      ],
    );
    return _virtuesCache = data;
  }

  static List<({HisnChapter chapter, HisnDuaItem item})> searchHisnItems(
    List<HisnChapter> chapters,
    String query, {
    String category = 'all',
    Set<String> favKeys = const {},
  }) {
    final q = normalizeArabic(query.trim());
    final out = <({HisnChapter chapter, HisnDuaItem item})>[];
    for (final ch in chapters) {
      if (category != 'all' && category != 'fav' && ch.category != category) {
        continue;
      }
      final titleMatches = q.isNotEmpty && normalizeArabic(ch.title).contains(q);
      for (final item in ch.items) {
        if (category == 'fav' && !favKeys.contains(item.favKey(ch.id))) {
          continue;
        }
        if (q.isEmpty ||
            titleMatches ||
            normalizeArabic(item.text).contains(q) ||
            normalizeArabic(item.reference).contains(q)) {
          out.add((chapter: ch, item: item));
        }
      }
    }
    return out;
  }

  static List<({VirtueCollection collection, VirtueHadithItem item})>
      searchVirtues(
    List<VirtueCollection> collections,
    String query, {
    String? collectionId,
    bool onlyFavorites = false,
    Set<String> favKeys = const {},
  }) {
    final q = normalizeArabic(_latinDigits(query.trim()));
    final out = <({VirtueCollection collection, VirtueHadithItem item})>[];
    for (final col in collections) {
      if (collectionId != null && col.id != collectionId) continue;
      for (final item in col.items) {
        if (onlyFavorites && !favKeys.contains(item.favKey(col.id))) continue;
        if (q.isEmpty ||
            item.number == q ||
            normalizeArabic(item.text).contains(q) ||
            normalizeArabic(item.source).contains(q)) {
          out.add((collection: col, item: item));
        }
      }
    }
    return out;
  }

  static Future<Set<String>> loadFavorites(String prefKey) async {
    try {
      final p = await SharedPreferences.getInstance();
      return (p.getStringList(prefKey) ?? const <String>[]).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<Set<String>> toggleFavorite(
    String prefKey,
    Set<String> current,
    String itemKey,
  ) async {
    final next = Set<String>.from(current);
    if (!next.remove(itemKey)) {
      next.add(itemKey);
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(prefKey, next.toList());
    } catch (_) {}
    return next;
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
}
