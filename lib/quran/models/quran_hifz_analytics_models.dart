import 'dart:math' as math;

/// Persisted word-level or ayah-start recitation mistake in SQLite.
class QuranMistakeRecord {
  final int? id;
  final int riwayahId;
  final int surah;
  final int ayah;
  final int wordIndex;
  final int pageNumber;
  final String locationKey;
  final String errorType;
  final String expectedText;
  final String spokenText;
  final String errorTitle;
  final double confidence;
  final DateTime timestamp;

  const QuranMistakeRecord({
    this.id,
    this.riwayahId = 0,
    required this.surah,
    required this.ayah,
    required this.wordIndex,
    required this.pageNumber,
    required this.locationKey,
    required this.errorType,
    required this.expectedText,
    required this.spokenText,
    required this.errorTitle,
    required this.confidence,
    required this.timestamp,
  });

  factory QuranMistakeRecord.fromRow(Map<String, Object?> row) =>
      QuranMistakeRecord(
        id: (row['id'] as num?)?.toInt(),
        riwayahId: (row['riwayah_id'] as num?)?.toInt() ?? 0,
        surah: (row['surah'] as num).toInt(),
        ayah: (row['ayah'] as num).toInt(),
        wordIndex: (row['word_index'] as num).toInt(),
        pageNumber: (row['page_number'] as num).toInt(),
        locationKey: row['location_key'] as String,
        errorType: row['error_type'] as String,
        expectedText: (row['expected_text'] as String?) ?? '',
        spokenText: (row['spoken_text'] as String?) ?? '',
        errorTitle: (row['error_title'] as String?) ?? '',
        confidence: ((row['confidence'] as num?) ?? 1.0).toDouble(),
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          (row['timestamp_ms'] as num).toInt(),
        ),
      );
}

/// Aggregated error summary grouped by `surah:ayah:wordIndex`.
class AggregatedMistakeLocation {
  final String locationKey;
  final int surah;
  final int ayah;
  final int wordIndex;
  final int pageNumber;
  final int repeatCount;
  final String latestErrorType;
  final String expectedText;
  final String latestSpokenText;
  final String latestErrorTitle;
  final DateTime lastTimestamp;

  const AggregatedMistakeLocation({
    required this.locationKey,
    required this.surah,
    required this.ayah,
    required this.wordIndex,
    required this.pageNumber,
    required this.repeatCount,
    required this.latestErrorType,
    required this.expectedText,
    required this.latestSpokenText,
    required this.latestErrorTitle,
    required this.lastTimestamp,
  });
}

/// Spaced Repetition card for a Mushaf page (`page:<p>`) or ayah (`ayah:<s>:<a>`).
class QuranSrsCard {
  final String cardKey;
  final int riwayahId;
  final String cardType;
  final int pageNumber;
  final int surah;
  final int ayah;
  final int repetition;
  final int intervalDays;
  final double easeFactor;
  final int lapseCount;
  final int lastAccuracyPct;
  final int mistakesCount;
  final DateTime dueAt;
  final DateTime lastReviewedAt;

  const QuranSrsCard({
    required this.cardKey,
    this.riwayahId = 0,
    required this.cardType,
    required this.pageNumber,
    required this.surah,
    required this.ayah,
    required this.repetition,
    required this.intervalDays,
    required this.easeFactor,
    required this.lapseCount,
    required this.lastAccuracyPct,
    required this.mistakesCount,
    required this.dueAt,
    required this.lastReviewedAt,
  });

  bool isDueAt(DateTime now) => !dueAt.isAfter(now);

  double priorityScore(DateTime now) {
    final daysOverdue = math.max(
      0.0,
      now.difference(dueAt).inHours / 24.0,
    );
    return (daysOverdue * 2.0) +
        (lapseCount * 4.0) +
        (mistakesCount * 3.0) +
        ((2.8 - easeFactor) * 5.0);
  }

  factory QuranSrsCard.fromRow(Map<String, Object?> row) => QuranSrsCard(
        cardKey: row['card_key'] as String,
        riwayahId: (row['riwayah_id'] as num?)?.toInt() ?? 0,
        cardType: row['card_type'] as String,
        pageNumber: (row['page_number'] as num).toInt(),
        surah: (row['surah'] as num).toInt(),
        ayah: (row['ayah'] as num).toInt(),
        repetition: (row['repetition'] as num).toInt(),
        intervalDays: (row['interval_days'] as num).toInt(),
        easeFactor: (row['ease_factor'] as num).toDouble(),
        lapseCount: (row['lapse_count'] as num).toInt(),
        lastAccuracyPct: (row['last_accuracy_pct'] as num).toInt(),
        mistakesCount: (row['mistakes_count'] as num).toInt(),
        dueAt: DateTime.fromMillisecondsSinceEpoch(
          (row['due_at_ms'] as num).toInt(),
        ),
        lastReviewedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['last_reviewed_at_ms'] as num).toInt(),
        ),
      );
}

/// Summary snapshot used by `mushaf_mastery_and_results_sheet.dart`.
class HifzMasteryOverview {
  final List<QuranSrsCard> dueToday;
  final List<QuranSrsCard> weakCards;
  final List<QuranSrsCard> masteredCards;
  final List<AggregatedMistakeLocation> topMistakes;
  final int totalRecordedMistakes;
  final int distinctMistakeLocations;

  const HifzMasteryOverview({
    required this.dueToday,
    required this.weakCards,
    required this.masteredCards,
    required this.topMistakes,
    required this.totalRecordedMistakes,
    required this.distinctMistakeLocations,
  });
}

/// Quran-adapted SM-2 scheduler (`Hifz-SM2`) calibrated for long-passage stability.
class HifzSm2Scheduler {
  static int qualityFromAccuracy({
    required int accuracyPct,
    required int mistakesCount,
  }) {
    if (accuracyPct >= 95 && mistakesCount == 0) return 5;
    if (accuracyPct >= 80 && mistakesCount <= 2) return 4;
    if (accuracyPct >= 60) return 3;
    return 0;
  }

  static QuranSrsCard scheduleNext({
    required QuranSrsCard current,
    required int quality,
    required int accuracyPct,
    required int sessionMistakes,
    required DateTime now,
  }) {
    final q = quality.clamp(0, 5);
    int rep = current.repetition;
    int interval = current.intervalDays;
    double ef = current.easeFactor;
    int lapses = current.lapseCount;
    final totalMistakes = current.mistakesCount + sessionMistakes;

    if (q < 3) {
      rep = 0;
      interval = 1;
      lapses += 1;
      ef = math.max(1.3, ef - 0.20);
    } else {
      if (q == 3) {
        rep = math.max(1, rep);
        interval = rep <= 1 ? 1 : math.max(1, (interval * 1.2).round());
        ef = math.max(1.3, ef - 0.14);
      } else if (q == 4) {
        if (rep == 0) {
          interval = 1;
        } else if (rep == 1) {
          interval = 3;
        } else {
          interval = math.max(1, (interval * ef).round());
        }
        rep += 1;
      } else {
        if (rep == 0) {
          interval = 2;
        } else if (rep == 1) {
          interval = 5;
        } else {
          interval = math.max(1, (interval * ef * 1.25).round());
        }
        rep += 1;
        ef = math.min(2.8, ef + 0.10);
      }
      if (totalMistakes >= 3 && q < 5) {
        interval = math.min(interval, 14);
      }
    }

    interval = interval.clamp(1, 180);
    return QuranSrsCard(
      cardKey: current.cardKey,
      cardType: current.cardType,
      pageNumber: current.pageNumber,
      surah: current.surah,
      ayah: current.ayah,
      repetition: rep,
      intervalDays: interval,
      easeFactor: double.parse(ef.toStringAsFixed(2)),
      lapseCount: lapses,
      lastAccuracyPct: accuracyPct.clamp(0, 100),
      mistakesCount: totalMistakes,
      dueAt: now.add(Duration(days: interval)),
      lastReviewedAt: now,
    );
  }
}
