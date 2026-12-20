import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getCurrentJuzNumberForPage, getPageData;
import 'package:shared_preferences/shared_preferences.dart';
import '../../ramadan/models/ramadan_models.dart';
import '../../ramadan/services/ramadan_database.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';

/// Persists Mushaf reader preferences, last-read position, bookmarks, and Khatma sync.
/// Stores in `RamadanDatabase` (`ramadan_settings` table) so data travels with JSON
/// backups, with automatic `SharedPreferences` fallback for isolated contexts.
class QuranStorageService {
  static const String _settingsKey = 'quran_reader_settings_v1';
  static const String _bookmarksKey = 'quran_bookmarks_v1';
  static const String _masteryKey = 'quran_page_mastery_v1';
  static const String _onboardingKey = 'quran_onboarding_seen_v1';

  static final ValueNotifier<int> quranDataChangedNotifier = ValueNotifier<int>(0);

  static Future<String?> _readRaw(String key) async {
    try {
      final db = await RamadanDatabase.getInstance();
      final val = await db.getSettingValue(key);
      if (val != null) return val;
    } catch (_) {
      // Fallback to SharedPreferences below
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeRaw(String key, String value) async {
    try {
      final db = await RamadanDatabase.getInstance();
      await db.setSettingValue(key, value);
    } catch (_) {
      // Fallback to SharedPreferences below
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
    quranDataChangedNotifier.value++;
  }

  static Future<QuranReaderSettings> loadSettings() async {
    final raw = await _readRaw(_settingsKey);
    if (raw == null || raw.isEmpty) return const QuranReaderSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return QuranReaderSettings.fromJson(map);
    } catch (_) {
      return const QuranReaderSettings();
    }
  }

  static Future<void> saveSettings(QuranReaderSettings settings) async {
    await _writeRaw(_settingsKey, jsonEncode(settings.toJson()));
  }

  static Future<void> updateLastRead({
    required int pageNumber,
    int? surahNumber,
    int? ayahNumber,
  }) async {
    final current = await loadSettings();
    int resolvedSurah = surahNumber ?? current.lastSurah;
    int resolvedAyah = ayahNumber ?? 1;
    if (surahNumber == null) {
      try {
        final pageData = getPageData(pageNumber.clamp(1, 604));
        if (pageData.isNotEmpty) {
          resolvedSurah = pageData.first['surah'] as int;
          resolvedAyah = pageData.first['start'] as int;
        }
      } catch (_) {}
    }
    await saveSettings(
      current.copyWith(
        lastPage: pageNumber,
        lastSurah: resolvedSurah,
        lastAyah: resolvedAyah,
      ),
    );
  }

  static Future<List<QuranBookmark>> loadBookmarks() async {
    final raw = await _readRaw(_bookmarksKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => QuranBookmark.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (_) {
      return const [];
    }
  }

  static Future<List<QuranBookmark>> toggleBookmark(QuranBookmark bookmark) async {
    final list = List<QuranBookmark>.from(await loadBookmarks());
    final idx = list.indexWhere((b) => b.key == bookmark.key);
    if (idx >= 0) {
      list.removeAt(idx);
    } else {
      list.insert(0, bookmark);
    }
    await _writeRaw(
      _bookmarksKey,
      jsonEncode(list.map((b) => b.toJson()).toList()),
    );
    return list;
  }

  static Future<List<QuranBookmark>> removeBookmark(String key) async {
    final list = List<QuranBookmark>.from(await loadBookmarks())
      ..removeWhere((b) => b.key == key);
    await _writeRaw(
      _bookmarksKey,
      jsonEncode(list.map((b) => b.toJson()).toList()),
    );
    return list;
  }

  /// Returns the currently active Khatma plan if one exists.
  static Future<KhatmaPlan?> getActiveKhatma() async {
    try {
      final db = await RamadanDatabase.getInstance();
      final plans = await db.getKhatmaPlans();
      return plans.where((k) => k.status == KhatmaStatus.active).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  /// Updates the active Khatma plan progress to [pageNumber].
  /// Returns a status message describing what was updated (or null if no active plan).
  static Future<String?> syncPageToActiveKhatma(int pageNumber) async {
    try {
      final db = await RamadanDatabase.getInstance();
      final plans = await db.getKhatmaPlans();
      final active =
          plans.where((k) => k.status == KhatmaStatus.active).firstOrNull;
      if (active == null || active.id == null) return null;

      final clampedPage = pageNumber.clamp(1, 604);
      final delta = (clampedPage - active.completedPages).clamp(0, 604);
      final juz = getCurrentJuzNumberForPage(clampedPage);
      final pData = getPageData(clampedPage);
      final surahNum =
          pData.isNotEmpty ? (pData.first['surah'] as int) : 1;
      final surahName = 'سورة ${QuranSurahMetadata.nameAr(surahNum)}';

      final now = DateTime.now();
      final dateIso =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      await db.logKhatmaReading(
        planId: active.id!,
        dateIso: dateIso,
        pagesRead: delta,
        newTotalPages: clampedPage,
        currentJuz: juz,
        lastSurah: surahName,
      );
      return 'تم تحديث «${active.title}» إلى صفحة $clampedPage ($surahName)';
    } catch (_) {
      return null;
    }
  }

  static String _masteryKeyFor(int riwayahId) =>
      riwayahId == 0 ? _masteryKey : 'quran_page_mastery_r${riwayahId}_v1';

  /// Loads per-page review mastery records keyed by page number (`1..604`).
  static Future<Map<int, QuranPageMastery>> loadPageMasteryMap({
    int riwayahId = 0,
  }) async {
    final raw = await _readRaw(_masteryKeyFor(riwayahId));
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final out = <int, QuranPageMastery>{};
      for (final entry in decoded.entries) {
        final page = int.tryParse(entry.key);
        if (page != null && entry.value is Map) {
          out[page] = QuranPageMastery.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// Computes and stores a completed or exited review session's page mastery.
  static Future<QuranPageMastery> recordPageMasterySession({
    required int pageNumber,
    required int revealedAyahs,
    required int totalAyahs,
    required int mistakesCount,
    int riwayahId = 0,
  }) async {
    final clampedPage = pageNumber.clamp(1, 604);
    final safeTotal = totalAyahs <= 0 ? 1 : totalAyahs;
    final coveragePct = ((revealedAyahs / safeTotal) * 100).clamp(0, 100).round();
    final penalty = mistakesCount * 7;
    final accuracyPct = (coveragePct - penalty).clamp(0, 100);

    final map = Map<int, QuranPageMastery>.from(
      await loadPageMasteryMap(riwayahId: riwayahId),
    );
    final prev = map[clampedPage];
    final next = QuranPageMastery(
      pageNumber: clampedPage,
      bestAccuracyPct:
          prev == null ? accuracyPct : (accuracyPct > prev.bestAccuracyPct ? accuracyPct : prev.bestAccuracyPct),
      lastAccuracyPct: accuracyPct,
      attemptsCount: (prev?.attemptsCount ?? 0) + 1,
      lastMistakesCount: mistakesCount,
      lastPracticedAt: DateTime.now(),
    );
    map[clampedPage] = next;

    await _writeRaw(
      _masteryKeyFor(riwayahId),
      jsonEncode({
        for (final e in map.entries) '${e.key}': e.value.toJson(),
      }),
    );
    return next;
  }

  static Future<int?> loadRiwayahLastPage(int mushafId) async {
    final raw = await _readRaw('quran_riwayah_last_page_$mushafId');
    return raw == null ? null : int.tryParse(raw);
  }

  static Future<void> saveRiwayahLastPage(int mushafId, int page) async {
    await _writeRaw('quran_riwayah_last_page_$mushafId', '$page');
  }

  static Future<bool> hasSeenOnboarding() async {
    final raw = await _readRaw(_onboardingKey);
    return raw == '1';
  }

  static Future<void> markOnboardingSeen() async {
    await _writeRaw(_onboardingKey, '1');
  }
}
