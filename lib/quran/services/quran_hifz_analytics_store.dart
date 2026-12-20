import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber;
import 'package:sqflite/sqflite.dart';
import '../../ramadan/services/ramadan_database.dart';
import '../models/quran_hifz_analytics_models.dart';
import 'quran_review_controller.dart';

export '../models/quran_hifz_analytics_models.dart';

/// Persistent SQLite store for historical Hifz mistakes, SRS cards, and analytics.
class QuranHifzAnalyticsStore {
  QuranHifzAnalyticsStore._();
  static final QuranHifzAnalyticsStore instance = QuranHifzAnalyticsStore._();

  final Map<String, DateTime> _recentLocationCooldown = <String, DateTime>{};
  static const Duration _dedupWindow = Duration(seconds: 8);

  Future<Database> _db() async => (await RamadanDatabase.getInstance()).rawDatabase;

  @visibleForTesting
  void clearCooldownCache() => _recentLocationCooldown.clear();

  static String classifyErrorType(QuranRecitationMistake mistake) {
    final title = (mistake.errorTitle ?? '').trim();
    if (mistake.isAyahStartError) return 'ayah_start';
    if (title.contains('تشكيل') || title.contains('حركة')) return 'harakat';
    if (title.contains('مد')) return 'madd';
    if (title.contains('تجويد') ||
        title.contains('غنة') ||
        title.contains('قلقلة')) {
      return 'tajweed';
    }
    if (title.contains('تخطي') || title.contains('ناقص')) return 'skipped';
    if (mistake.isPronunciationError) return 'tajweed';
    return 'wrong_word';
  }

  static String _cardKey(
    String cardType,
    int pageNumber,
    int surah,
    int ayah,
    int riwayahId,
  ) {
    final prefix = riwayahId == 0 ? '' : 'r$riwayahId:';
    return cardType == 'page'
        ? '${prefix}page:$pageNumber'
        : '${prefix}ayah:$surah:$ayah';
  }

  /// Persists a verified recitation mistake and ensures an ayah SRS card exists.
  /// Returns `true` if inserted, or `false` if filtered (low confidence/duplicate).
  Future<bool> recordMistake(
    QuranRecitationMistake mistake, {
    double confidence = 1.0,
    int riwayahId = 0,
    int? pageNumberOverride,
    DateTime? now,
  }) async {
    if (confidence < 0.45 || mistake.expectedText.trim().isEmpty) {
      return false;
    }
    final ts = now ?? mistake.createdAt;
    final locKey = '${mistake.surah}:${mistake.ayah}:${mistake.wordIndex}';
    final cooldownKey = '$riwayahId:$locKey';
    final prev = _recentLocationCooldown[cooldownKey];
    if (prev != null && ts.difference(prev).abs() < _dedupWindow) {
      return false;
    }
    _recentLocationCooldown[cooldownKey] = ts;

    final db = await _db();
    final page = (pageNumberOverride ??
            getPageNumber(mistake.surah, mistake.ayah))
        .clamp(1, 604);
    final errorType = classifyErrorType(mistake);

    await db.insert('quran_mistake_history', {
      'riwayah_id': riwayahId,
      'surah': mistake.surah,
      'ayah': mistake.ayah,
      'word_index': mistake.wordIndex,
      'page_number': page,
      'location_key': locKey,
      'error_type': errorType,
      'expected_text': mistake.expectedText,
      'spoken_text': mistake.spokenText,
      'error_title': mistake.errorTitle ?? '',
      'confidence': confidence,
      'timestamp_ms': ts.millisecondsSinceEpoch,
    });

    await _flagAyahCardWeak(
      db: db,
      riwayahId: riwayahId,
      surah: mistake.surah,
      ayah: mistake.ayah,
      pageNumber: page,
      now: ts,
    );
    return true;
  }

  Future<void> _flagAyahCardWeak({
    required Database db,
    required int riwayahId,
    required int surah,
    required int ayah,
    required int pageNumber,
    required DateTime now,
  }) async {
    final key = _cardKey('ayah', pageNumber, surah, ayah, riwayahId);
    final rows = await db.query(
      'quran_srs_cards',
      where: 'card_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) {
      await _upsertCard(
        db,
        QuranSrsCard(
          cardKey: key,
          riwayahId: riwayahId,
          cardType: 'ayah',
          pageNumber: pageNumber,
          surah: surah,
          ayah: ayah,
          repetition: 0,
          intervalDays: 1,
          easeFactor: 2.3,
          lapseCount: 1,
          lastAccuracyPct: 60,
          mistakesCount: 1,
          dueAt: now,
          lastReviewedAt: now,
        ),
      );
    } else {
      final existing = QuranSrsCard.fromRow(rows.first);
      await _upsertCard(
        db,
        QuranSrsCard(
          cardKey: existing.cardKey,
          riwayahId: riwayahId,
          cardType: existing.cardType,
          pageNumber: existing.pageNumber,
          surah: existing.surah,
          ayah: existing.ayah,
          repetition: existing.repetition,
          intervalDays: 1,
          easeFactor: math.max(1.3, existing.easeFactor - 0.1),
          lapseCount: existing.lapseCount + 1,
          lastAccuracyPct: existing.lastAccuracyPct,
          mistakesCount: existing.mistakesCount + 1,
          dueAt: now,
          lastReviewedAt: now,
        ),
      );
    }
  }

  Future<void> _upsertCard(Database db, QuranSrsCard card) async {
    await db.insert(
      'quran_srs_cards',
      {
        'card_key': card.cardKey,
        'riwayah_id': card.riwayahId,
        'card_type': card.cardType,
        'page_number': card.pageNumber,
        'surah': card.surah,
        'ayah': card.ayah,
        'repetition': card.repetition,
        'interval_days': card.intervalDays,
        'ease_factor': card.easeFactor,
        'lapse_count': card.lapseCount,
        'last_accuracy_pct': card.lastAccuracyPct,
        'mistakes_count': card.mistakesCount,
        'due_at_ms': card.dueAt.millisecondsSinceEpoch,
        'last_reviewed_at_ms': card.lastReviewedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<QuranSrsCard> recordReviewOutcome({
    required String cardType,
    required int pageNumber,
    required int surah,
    required int ayah,
    required int accuracyPct,
    required int mistakesCount,
    int riwayahId = 0,
    int? explicitQuality,
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final db = await _db();
    final key = _cardKey(cardType, pageNumber, surah, ayah, riwayahId);
    final rows = await db.query(
      'quran_srs_cards',
      where: 'card_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    final base = rows.isEmpty
        ? QuranSrsCard(
            cardKey: key,
            riwayahId: riwayahId,
            cardType: cardType,
            pageNumber: pageNumber,
            surah: surah,
            ayah: ayah,
            repetition: 0,
            intervalDays: 1,
            easeFactor: 2.5,
            lapseCount: 0,
            lastAccuracyPct: accuracyPct,
            mistakesCount: 0,
            dueAt: ts,
            lastReviewedAt: ts,
          )
        : QuranSrsCard.fromRow(rows.first);

    final quality = explicitQuality ??
        HifzSm2Scheduler.qualityFromAccuracy(
          accuracyPct: accuracyPct,
          mistakesCount: mistakesCount,
        );
    final scheduled = HifzSm2Scheduler.scheduleNext(
      current: base,
      quality: quality,
      accuracyPct: accuracyPct,
      sessionMistakes: mistakesCount,
      now: ts,
    );
    final updated = QuranSrsCard(
      cardKey: scheduled.cardKey,
      riwayahId: riwayahId,
      cardType: scheduled.cardType,
      pageNumber: scheduled.pageNumber,
      surah: scheduled.surah,
      ayah: scheduled.ayah,
      repetition: scheduled.repetition,
      intervalDays: scheduled.intervalDays,
      easeFactor: scheduled.easeFactor,
      lapseCount: scheduled.lapseCount,
      lastAccuracyPct: scheduled.lastAccuracyPct,
      mistakesCount: scheduled.mistakesCount,
      dueAt: scheduled.dueAt,
      lastReviewedAt: scheduled.lastReviewedAt,
    );
    await _upsertCard(db, updated);
    return updated;
  }

  Future<List<QuranMistakeRecord>> loadRecentMistakes({
    int riwayahId = 0,
    int limit = 100,
  }) async {
    final db = await _db();
    final rows = await db.query(
      'quran_mistake_history',
      where: 'riwayah_id = ?',
      whereArgs: [riwayahId],
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows.map(QuranMistakeRecord.fromRow).toList();
  }

  Future<List<AggregatedMistakeLocation>> loadAggregatedMistakes({
    int riwayahId = 0,
    int limit = 80,
  }) async {
    final db = await _db();
    final rows = await db.rawQuery('''
      SELECT
        m.location_key,
        m.surah,
        m.ayah,
        m.word_index,
        m.page_number,
        COUNT(*) AS repeat_count,
        MAX(m.timestamp_ms) AS last_ts,
        (
          SELECT error_type FROM quran_mistake_history m2
          WHERE m2.location_key = m.location_key AND m2.riwayah_id = m.riwayah_id
          ORDER BY m2.timestamp_ms DESC LIMIT 1
        ) AS latest_error_type,
        (
          SELECT expected_text FROM quran_mistake_history m2
          WHERE m2.location_key = m.location_key AND m2.riwayah_id = m.riwayah_id
          ORDER BY m2.timestamp_ms DESC LIMIT 1
        ) AS expected_text,
        (
          SELECT spoken_text FROM quran_mistake_history m2
          WHERE m2.location_key = m.location_key AND m2.riwayah_id = m.riwayah_id
          ORDER BY m2.timestamp_ms DESC LIMIT 1
        ) AS latest_spoken_text,
        (
          SELECT error_title FROM quran_mistake_history m2
          WHERE m2.location_key = m.location_key AND m2.riwayah_id = m.riwayah_id
          ORDER BY m2.timestamp_ms DESC LIMIT 1
        ) AS latest_error_title
      FROM quran_mistake_history m
      WHERE m.riwayah_id = ?
      GROUP BY m.location_key
      ORDER BY repeat_count DESC, last_ts DESC
      LIMIT ?
    ''', [riwayahId, limit]);

    return rows.map((r) {
      return AggregatedMistakeLocation(
        locationKey: r['location_key'] as String,
        surah: (r['surah'] as num).toInt(),
        ayah: (r['ayah'] as num).toInt(),
        wordIndex: (r['word_index'] as num).toInt(),
        pageNumber: (r['page_number'] as num).toInt(),
        repeatCount: (r['repeat_count'] as num).toInt(),
        latestErrorType: (r['latest_error_type'] as String?) ?? 'wrong_word',
        expectedText: (r['expected_text'] as String?) ?? '',
        latestSpokenText: (r['latest_spoken_text'] as String?) ?? '',
        latestErrorTitle: (r['latest_error_title'] as String?) ?? '',
        lastTimestamp: DateTime.fromMillisecondsSinceEpoch(
          (r['last_ts'] as num).toInt(),
        ),
      );
    }).toList();
  }

  Future<List<QuranSrsCard>> loadDueReviews({
    int riwayahId = 0,
    DateTime? now,
    int limit = 40,
  }) async {
    final ts = now ?? DateTime.now();
    final db = await _db();
    final rows = await db.query(
      'quran_srs_cards',
      where: 'riwayah_id = ? AND due_at_ms <= ?',
      whereArgs: [riwayahId, ts.millisecondsSinceEpoch],
      limit: limit * 2,
    );
    final cards = rows.map(QuranSrsCard.fromRow).toList()
      ..sort((a, b) => b.priorityScore(ts).compareTo(a.priorityScore(ts)));
    return cards.take(limit).toList();
  }

  Future<HifzMasteryOverview> loadOverview({
    int riwayahId = 0,
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final db = await _db();
    final allCardRows = await db.query(
      'quran_srs_cards',
      where: 'riwayah_id = ?',
      whereArgs: [riwayahId],
    );
    final allCards = allCardRows.map(QuranSrsCard.fromRow).toList();

    final dueToday = allCards.where((c) => c.isDueAt(ts)).toList()
      ..sort((a, b) => b.priorityScore(ts).compareTo(a.priorityScore(ts)));
    final weakCards = allCards
        .where((c) => c.lastAccuracyPct < 80 || c.lapseCount > 0)
        .toList()
      ..sort((a, b) => b.priorityScore(ts).compareTo(a.priorityScore(ts)));
    final masteredCards = allCards
        .where((c) => c.lastAccuracyPct >= 85 && c.repetition >= 2)
        .toList()
      ..sort((a, b) => b.lastAccuracyPct.compareTo(a.lastAccuracyPct));

    final topMistakes = await loadAggregatedMistakes(
      riwayahId: riwayahId,
      limit: 12,
    );
    final totalCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM quran_mistake_history WHERE riwayah_id = ?',
            [riwayahId],
          ),
        ) ??
        0;
    final distinctCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(DISTINCT location_key) FROM quran_mistake_history WHERE riwayah_id = ?',
            [riwayahId],
          ),
        ) ??
        0;

    return HifzMasteryOverview(
      dueToday: dueToday,
      weakCards: weakCards,
      masteredCards: masteredCards,
      topMistakes: topMistakes,
      totalRecordedMistakes: totalCount,
      distinctMistakeLocations: distinctCount,
    );
  }
}
