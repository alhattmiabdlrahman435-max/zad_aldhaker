import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One of the 5 customizable colored bookmark categories in Section 3.
class NahhasBookmarkCategory {
  const NahhasBookmarkCategory({
    required this.id,
    required this.nameAr,
    required this.colorValue,
  });

  final String id;
  final String nameAr;
  final int colorValue;

  Color get color => Color(colorValue);

  NahhasBookmarkCategory copyWith({String? nameAr}) => NahhasBookmarkCategory(
        id: id,
        nameAr: nameAr ?? this.nameAr,
        colorValue: colorValue,
      );

  static const List<NahhasBookmarkCategory> defaults = [
    NahhasBookmarkCategory(id: 'hifz', nameAr: 'الحفظ', colorValue: 0xFF10B981),
    NahhasBookmarkCategory(id: 'reading', nameAr: 'القراءة الحالية', colorValue: 0xFF3B82F6),
    NahhasBookmarkCategory(id: 'revision', nameAr: 'المراجعة', colorValue: 0xFFF59E0B),
    NahhasBookmarkCategory(id: 'study', nameAr: 'الدراسة', colorValue: 0xFF8B5CF6),
    NahhasBookmarkCategory(id: 'reflection', nameAr: 'التأمل', colorValue: 0xFFEC4899),
  ];
}

/// A colored verse bookmark for Section 3 (Ali Al-Nahhas Mushafs).
class NahhasColoredBookmark {
  const NahhasColoredBookmark({
    required this.surah,
    required this.ayahKufi,
    required this.ayahMadani,
    required this.pageNumber,
    required this.categoryId,
    required this.mushafId,
    required this.verseText,
    required this.createdAtMs,
  });

  final int surah;
  final int ayahKufi;
  final int ayahMadani;
  final int pageNumber;
  final String categoryId;
  final String mushafId;
  final String verseText;
  final int createdAtMs;

  String get kufiKey => '$surah:$ayahKufi';

  Map<String, dynamic> toJson() => {
        's': surah,
        'ak': ayahKufi,
        'am': ayahMadani,
        'p': pageNumber,
        'c': categoryId,
        'm': mushafId,
        't': verseText,
        'ts': createdAtMs,
      };

  static NahhasColoredBookmark fromJson(Map<String, dynamic> j) =>
      NahhasColoredBookmark(
        surah: (j['s'] as num).toInt(),
        ayahKufi: (j['ak'] as num).toInt(),
        ayahMadani: (j['am'] as num?)?.toInt() ?? (j['ak'] as num).toInt(),
        pageNumber: (j['p'] as num).toInt(),
        categoryId: j['c']?.toString() ?? 'reading',
        mushafId: j['m']?.toString() ?? '',
        verseText: j['t']?.toString() ?? '',
        createdAtMs: (j['ts'] as num?)?.toInt() ?? 0,
      );
}

/// Persistent store for `[2.1]` Colored Bookmarks (with per-Mushaf separation).
class NahhasBookmarksStore extends ChangeNotifier {
  NahhasBookmarksStore._();
  static final NahhasBookmarksStore instance = NahhasBookmarksStore._();

  static const _kBookmarksKey = 'nahhas_colored_bookmarks_v1';
  static const _kCatNamesKey = 'nahhas_bookmark_cat_names_v1';
  static const _kSeparateKey = 'nahhas_bookmarks_separate_mushaf_v1';

  bool _loaded = false;
  bool _separatePerMushaf = true;
  List<NahhasBookmarkCategory> _categories = List.of(NahhasBookmarkCategory.defaults);
  List<NahhasColoredBookmark> _items = [];

  bool get separatePerMushaf => _separatePerMushaf;
  List<NahhasBookmarkCategory> get categories => List.unmodifiable(_categories);

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _separatePerMushaf = prefs.getBool(_kSeparateKey) ?? true;
      final namesRaw = prefs.getString(_kCatNamesKey);
      if (namesRaw != null) {
        final map = jsonDecode(namesRaw) as Map<String, dynamic>;
        _categories = NahhasBookmarkCategory.defaults
            .map((c) => map[c.id] is String && (map[c.id] as String).trim().isNotEmpty
                ? c.copyWith(nameAr: (map[c.id] as String).trim())
                : c)
            .toList(growable: false);
      }
      final raw = prefs.getString(_kBookmarksKey);
      if (raw != null) {
        final list = jsonDecode(raw) as List<dynamic>;
        _items = list
            .whereType<Map<String, dynamic>>()
            .map(NahhasColoredBookmark.fromJson)
            .toList();
      }
      notifyListeners();
    } catch (_) {}
  }

  NahhasBookmarkCategory categoryById(String id) =>
      _categories.firstWhere((c) => c.id == id, orElse: () => _categories.first);

  List<NahhasColoredBookmark> itemsForMushaf(String mushafId, {String? categoryId}) {
    return _items.where((b) {
      if (_separatePerMushaf && b.mushafId != mushafId) return false;
      if (categoryId != null && b.categoryId != categoryId) return false;
      return true;
    }).toList(growable: false)
      ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
  }

  NahhasColoredBookmark? findBookmark({
    required int surah,
    required int ayahKufi,
    required String mushafId,
  }) {
    for (final b in _items) {
      if (b.surah == surah && b.ayahKufi == ayahKufi) {
        if (!_separatePerMushaf || b.mushafId == mushafId) return b;
      }
    }
    return null;
  }

  /// Returns `{'surah:ayahKufi': Color}` for permanent page highlighting.
  Map<String, Color> colorMapForPage(int pageNumber, String mushafId) {
    final map = <String, Color>{};
    for (final b in _items) {
      if (b.pageNumber != pageNumber) continue;
      if (_separatePerMushaf && b.mushafId != mushafId) continue;
      map[b.kufiKey] = categoryById(b.categoryId).color;
    }
    return map;
  }

  Future<void> setBookmark(NahhasColoredBookmark bookmark) async {
    await ensureLoaded();
    _items.removeWhere((b) =>
        b.surah == bookmark.surah &&
        b.ayahKufi == bookmark.ayahKufi &&
        (!_separatePerMushaf || b.mushafId == bookmark.mushafId));
    _items.add(bookmark);
    notifyListeners();
    await _persistItems();
  }

  Future<void> removeBookmark({
    required int surah,
    required int ayahKufi,
    required String mushafId,
  }) async {
    await ensureLoaded();
    _items.removeWhere((b) =>
        b.surah == surah &&
        b.ayahKufi == ayahKufi &&
        (!_separatePerMushaf || b.mushafId == mushafId));
    notifyListeners();
    await _persistItems();
  }

  Future<void> setSeparatePerMushaf(bool value) async {
    await ensureLoaded();
    if (_separatePerMushaf == value) return;
    _separatePerMushaf = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kSeparateKey, value);
    } catch (_) {}
  }

  Future<void> renameCategory(String categoryId, String newName) async {
    await ensureLoaded();
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    _categories = _categories
        .map((c) => c.id == categoryId ? c.copyWith(nameAr: trimmed) : c)
        .toList(growable: false);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = {for (final c in _categories) c.id: c.nameAr};
      await prefs.setString(_kCatNamesKey, jsonEncode(map));
    } catch (_) {}
  }

  Future<void> _persistItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kBookmarksKey,
        jsonEncode(_items.map((e) => e.toJson()).toList(growable: false)),
      );
    } catch (_) {}
  }
}
