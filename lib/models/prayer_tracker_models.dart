import 'dart:convert';
import '../ramadan/models/ramadan_models.dart';

/// Live time-window state for a single prayer on a given date.
enum PrayerWindowPhase {
  upcoming, // Before Adhan (locked until start)
  onTime,   // Within preferred / choice window (records as onTime)
  late,     // Inside valid time but delayed past preferred cutoff (records as late)
  expired,  // After prayer end time (auto-counts as missed)
}

/// Canonical Fiqh time window for one of the 5 obligatory prayers.
class PrayerTimeWindow {
  final PrayerId prayer;
  final DateTime start;
  final DateTime onTimeEnd;
  final DateTime end;

  const PrayerTimeWindow({
    required this.prayer,
    required this.start,
    required this.onTimeEnd,
    required this.end,
  });

  PrayerWindowPhase phaseAt(DateTime now) {
    if (now.isBefore(start)) return PrayerWindowPhase.upcoming;
    if (!now.isAfter(onTimeEnd)) return PrayerWindowPhase.onTime;
    if (now.isBefore(end)) return PrayerWindowPhase.late;
    return PrayerWindowPhase.expired;
  }

  /// Computes exact Sunni Fiqh boundaries for [prayer] using today's & next day's times:
  /// - Fajr: start = fajr, end = sunrise (Muslim 612), onTime = first 55% (~40-45m).
  /// - Dhuhr / Jumu'ah: start = dhuhr, end = asr, onTime = first 75m (Friday) or 65% (rest of week).
  /// - Asr: start = asr, end = maghrib, onTime = first 65% (before sun yellowing).
  /// - Maghrib: start = maghrib, end = isha, onTime = first 55% (~40m).
  /// - Isha: start = isha, end = Islamic midnight (halfway maghrib -> nextFajr, Muslim 612),
  ///   onTime = first 70% up to 40m before Islamic midnight.
  factory PrayerTimeWindow.calculate({
    required PrayerId prayer,
    required PrayerTimesDay dayTimes,
    required PrayerTimesDay nextDayTimes,
    required bool isFriday,
  }) {
    late final DateTime start;
    late final DateTime end;
    late final DateTime onTimeEnd;

    switch (prayer) {
      case PrayerId.fajr:
        start = dayTimes.fajr;
        end = dayTimes.sunrise;
        final totalMin = end.difference(start).inMinutes.clamp(30, 180);
        final primeMin = (totalMin * 0.55).round().clamp(25, 48);
        onTimeEnd = start.add(Duration(minutes: primeMin));
        break;
      case PrayerId.dhuhr:
        start = dayTimes.dhuhr;
        end = dayTimes.asr;
        final totalMin = end.difference(start).inMinutes.clamp(60, 360);
        final int primeMin = isFriday
            ? 75.clamp(40, (totalMin * 0.65).round())
            : (totalMin * 0.65).round().clamp(45, 160);
        onTimeEnd = start.add(Duration(minutes: primeMin));
        break;
      case PrayerId.asr:
        start = dayTimes.asr;
        end = dayTimes.maghrib;
        final totalMin = end.difference(start).inMinutes.clamp(45, 300);
        final primeMin = (totalMin * 0.65).round().clamp(30, totalMin - 20);
        onTimeEnd = start.add(Duration(minutes: primeMin));
        break;
      case PrayerId.maghrib:
        start = dayTimes.maghrib;
        end = dayTimes.isha;
        final totalMin = end.difference(start).inMinutes.clamp(30, 150);
        final primeMin = (totalMin * 0.55).round().clamp(25, 50);
        onTimeEnd = start.add(Duration(minutes: primeMin));
        break;
      case PrayerId.isha:
        start = dayTimes.isha;
        final nightMin =
            nextDayTimes.fajr.difference(dayTimes.maghrib).inMinutes;
        final halfNight = dayTimes.maghrib.add(
          Duration(minutes: (nightMin > 120 ? nightMin ~/ 2 : 300)),
        );
        end = halfNight.isAfter(start.add(const Duration(minutes: 60)))
            ? halfNight
            : start.add(const Duration(minutes: 180));
        final totalMin = end.difference(start).inMinutes.clamp(60, 360);
        final primeMin = (totalMin * 0.72).round().clamp(45, totalMin - 25);
        onTimeEnd = start.add(Duration(minutes: primeMin));
        break;
    }

    return PrayerTimeWindow(
      prayer: prayer,
      start: start,
      onTimeEnd: onTimeEnd,
      end: end,
    );
  }
}

/// The five obligatory daily prayers in canonical chronological order.
enum PrayerId {
  fajr(
    key: 'fajr',
    nameAr: 'الفجر',
    fardRakaat: 2,
    rawatibBefore: 2,
    rawatibAfter: 0,
    beforeLabel: 'سنة قبلية (ركعتان)',
    afterLabel: null,
    virtueHint: '«رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا» [رواه مسلم]',
  ),
  dhuhr(
    key: 'dhuhr',
    nameAr: 'الظهر',
    fardRakaat: 4,
    rawatibBefore: 4,
    rawatibAfter: 2,
    beforeLabel: 'سنة قبلية (٤ ركعات)',
    afterLabel: 'سنة بعدية (ركعتان)',
    virtueHint: 'أربع قبل الظهر بتسليمتين، وركعتان بعدها من السنن الرواتب [رواه الترمذي]',
  ),
  asr(
    key: 'asr',
    nameAr: 'العصر',
    fardRakaat: 4,
    rawatibBefore: 0,
    rawatibAfter: 0,
    beforeLabel: 'نافلة مستحبة قبلها (٤ ركعات)',
    afterLabel: null,
    virtueHint: '«رَحِمَ اللَّهُ امْرَأً صَلَّى قَبْلَ الْعَصْرِ أَرْبَعًا» [أبو داود والترمذي]',
  ),
  maghrib(
    key: 'maghrib',
    nameAr: 'المغرب',
    fardRakaat: 3,
    rawatibBefore: 0,
    rawatibAfter: 2,
    beforeLabel: null,
    afterLabel: 'سنة بعدية (ركعتان)',
    virtueHint: 'ركعتان بعد المغرب من السنن الرواتب المؤكدة [متفق عليه]',
  ),
  isha(
    key: 'isha',
    nameAr: 'العشاء',
    fardRakaat: 4,
    rawatibBefore: 0,
    rawatibAfter: 2,
    beforeLabel: null,
    afterLabel: 'سنة بعدية (ركعتان)',
    virtueHint: 'ركعتان بعد العشاء ثم الوتر ختاماً لليوم [متفق عليه]',
  );

  final String key;
  final String nameAr;
  final int fardRakaat;
  final int rawatibBefore;
  final int rawatibAfter;
  final String? beforeLabel;
  final String? afterLabel;
  final String virtueHint;

  const PrayerId({
    required this.key,
    required this.nameAr,
    required this.fardRakaat,
    required this.rawatibBefore,
    required this.rawatibAfter,
    required this.beforeLabel,
    required this.afterLabel,
    required this.virtueHint,
  });

  bool get hasOptionalBeforeNafila => this == PrayerId.asr;
  bool get hasSunnahBefore => rawatibBefore > 0 || hasOptionalBeforeNafila;
  bool get hasSunnahAfter => rawatibAfter > 0;
  int get totalRawatibRakaat => rawatibBefore + rawatibAfter;

  static PrayerId? fromKey(String raw) {
    for (final p in PrayerId.values) {
      if (p.key == raw) return p;
    }
    return null;
  }

  /// Returns `true` when [dateIso] falls on a Friday (يوم الجمعة).
  static bool isFridayIso(String dateIso) {
    final dt = DateTime.tryParse(dateIso);
    return dt != null && dt.weekday == DateTime.friday;
  }

  /// Returns `'صلاة الجمعة'` for [dhuhr] on Fridays, otherwise [nameAr].
  String displayNameForDate(String dateIso) {
    if (this == PrayerId.dhuhr && isFridayIso(dateIso)) {
      return 'صلاة الجمعة';
    }
    return nameAr;
  }

  /// Returns obligatory rakaat count (`2` for Jumu'ah on Friday, else [fardRakaat]).
  int fardRakaatForDate(String dateIso) {
    if (this == PrayerId.dhuhr && isFridayIso(dateIso)) return 2;
    return fardRakaat;
  }

  String? beforeLabelForDate(String dateIso) {
    if (this == PrayerId.dhuhr && isFridayIso(dateIso)) {
      return 'التبكير وتحية المسجد قبل الخطيب';
    }
    return beforeLabel;
  }

  String? afterLabelForDate(String dateIso) {
    if (this == PrayerId.dhuhr && isFridayIso(dateIso)) {
      return 'سنة الجمعة البعدية (٤ ركعات)';
    }
    return afterLabel;
  }

  /// On Friday, Jumu'ah has no fixed pre-Sunnah; post-Jumu'ah Rawatib is 4 rakaat
  /// (Muslim 881), making daily Rawatib target 10 rakaat (2 + 4 + 2 + 2).
  int rawatibBeforeForDate(String dateIso) {
    if (this == PrayerId.dhuhr && isFridayIso(dateIso)) return 0;
    return rawatibBefore;
  }

  int rawatibAfterForDate(String dateIso) {
    if (this == PrayerId.dhuhr && isFridayIso(dateIso)) return 4;
    return rawatibAfter;
  }
}

/// Timeliness status of an obligatory prayer for a single day.
enum PrayerStatus {
  none(key: 'none', labelAr: 'لم تُسجَّل'),
  onTime(key: 'on_time', labelAr: 'في وقتها'),
  late(key: 'late', labelAr: 'متأخرة'),
  missed(key: 'missed', labelAr: 'فاتتني');

  final String key;
  final String labelAr;

  const PrayerStatus({required this.key, required this.labelAr});

  static PrayerStatus fromKey(String? raw) {
    for (final s in PrayerStatus.values) {
      if (s.key == raw) return s;
    }
    return PrayerStatus.none;
  }
}

/// Persisted daily tracking record for the 5 Fard prayers, 12 Rawatib, and Nawafil.
class DailyPrayerRecord {
  final String dateIso;
  final Map<PrayerId, PrayerStatus> statuses;
  final Map<PrayerId, bool> sunnahBeforeDone;
  final Map<PrayerId, bool> sunnahAfterDone;
  final bool duhaDone;
  final bool witrDone;
  final bool vaultClaimed;
  final String updatedAt;

  DailyPrayerRecord({
    required this.dateIso,
    Map<PrayerId, PrayerStatus>? statuses,
    Map<PrayerId, bool>? sunnahBeforeDone,
    Map<PrayerId, bool>? sunnahAfterDone,
    this.duhaDone = false,
    this.witrDone = false,
    this.vaultClaimed = false,
    String? updatedAt,
  })  : statuses = {
          for (final p in PrayerId.values)
            p: statuses?[p] ?? PrayerStatus.none,
        },
        sunnahBeforeDone = {
          for (final p in PrayerId.values) p: sunnahBeforeDone?[p] ?? false,
        },
        sunnahAfterDone = {
          for (final p in PrayerId.values) p: sunnahAfterDone?[p] ?? false,
        },
        updatedAt = updatedAt ?? DateTime.now().toIso8601String();

  factory DailyPrayerRecord.empty(String dateIso) => DailyPrayerRecord(dateIso: dateIso);

  factory DailyPrayerRecord.fromJsonString(String dateIso, String? raw) {
    if (raw == null || raw.isEmpty) return DailyPrayerRecord.empty(dateIso);
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final stRaw = (map['statuses'] as Map?) ?? const {};
      final sbRaw = (map['sunnahBefore'] as Map?) ?? const {};
      final saRaw = (map['sunnahAfter'] as Map?) ?? const {};
      return DailyPrayerRecord(
        dateIso: dateIso,
        statuses: {
          for (final p in PrayerId.values)
            p: PrayerStatus.fromKey(stRaw[p.key]?.toString()),
        },
        sunnahBeforeDone: {
          for (final p in PrayerId.values) p: sbRaw[p.key] == true,
        },
        sunnahAfterDone: {
          for (final p in PrayerId.values) p: saRaw[p.key] == true,
        },
        duhaDone: map['duhaDone'] == true,
        witrDone: map['witrDone'] == true,
        vaultClaimed: map['vaultClaimed'] == true,
        updatedAt: map['updatedAt']?.toString(),
      );
    } catch (_) {
      return DailyPrayerRecord.empty(dateIso);
    }
  }

  String toJsonString() {
    return jsonEncode({
      'dateIso': dateIso,
      'statuses': {for (final p in PrayerId.values) p.key: statuses[p]!.key},
      'sunnahBefore': {
        for (final p in PrayerId.values) p.key: sunnahBeforeDone[p] ?? false,
      },
      'sunnahAfter': {
        for (final p in PrayerId.values) p.key: sunnahAfterDone[p] ?? false,
      },
      'duhaDone': duhaDone,
      'witrDone': witrDone,
      'vaultClaimed': vaultClaimed,
      'updatedAt': updatedAt,
    });
  }

  DailyPrayerRecord copyWith({
    Map<PrayerId, PrayerStatus>? statuses,
    Map<PrayerId, bool>? sunnahBeforeDone,
    Map<PrayerId, bool>? sunnahAfterDone,
    bool? duhaDone,
    bool? witrDone,
    bool? vaultClaimed,
  }) {
    return DailyPrayerRecord(
      dateIso: dateIso,
      statuses: statuses ?? Map<PrayerId, PrayerStatus>.from(this.statuses),
      sunnahBeforeDone:
          sunnahBeforeDone ?? Map<PrayerId, bool>.from(this.sunnahBeforeDone),
      sunnahAfterDone:
          sunnahAfterDone ?? Map<PrayerId, bool>.from(this.sunnahAfterDone),
      duhaDone: duhaDone ?? this.duhaDone,
      witrDone: witrDone ?? this.witrDone,
      vaultClaimed: vaultClaimed ?? this.vaultClaimed,
      updatedAt: DateTime.now().toIso8601String(),
    );
  }

  int get onTimeCount =>
      statuses.values.where((s) => s == PrayerStatus.onTime).length;

  int get lateCount =>
      statuses.values.where((s) => s == PrayerStatus.late).length;

  int get missedCount =>
      statuses.values.where((s) => s == PrayerStatus.missed).length;

  int get loggedCount =>
      statuses.values.where((s) => s != PrayerStatus.none).length;

  bool get isAllFiveOnTime => onTimeCount == 5;

  bool get isFriday => PrayerId.isFridayIso(dateIso);

  int get rawatibTargetRakaat => isFriday ? 10 : 12;

  List<PrayerId> get latePrayers => [
        for (final p in PrayerId.values)
          if (statuses[p] == PrayerStatus.late) p,
      ];

  /// Completed confirmed Sunan Rawatib rakaat:
  /// - Regular days (12): Fajr before (2) + Dhuhr before (4) + Dhuhr after (2) + Maghrib after (2) + Isha after (2).
  /// - Friday (10): Fajr before (2) + Jumu'ah after (4, Muslim 881) + Maghrib after (2) + Isha after (2).
  int get rawatibRakaatDone {
    int total = 0;
    for (final p in PrayerId.values) {
      final beforeCount = p.rawatibBeforeForDate(dateIso);
      final afterCount = p.rawatibAfterForDate(dateIso);
      if (beforeCount > 0 && (sunnahBeforeDone[p] ?? false)) {
        total += beforeCount;
      }
      if (afterCount > 0 && (sunnahAfterDone[p] ?? false)) {
        total += afterCount;
      }
    }
    return total;
  }

  /// "من صلى اثنتي عشرة ركعة في يوم وليلة بني له بهن بيت في الجنة" (رواه مسلم).
  bool get isBaitFilJannahComplete =>
      rawatibRakaatDone >= rawatibTargetRakaat;

  /// Reward points ("نقاط الهمّة") earned for this day.
  int get dailyPoints {
    int pts = 0;
    for (final p in PrayerId.values) {
      final st = statuses[p]!;
      if (st == PrayerStatus.onTime) {
        pts += (p == PrayerId.fajr ? 30 : 25);
      } else if (st == PrayerStatus.late) {
        pts += 5;
      }
      final beforeCount = p.rawatibBeforeForDate(dateIso);
      final afterCount = p.rawatibAfterForDate(dateIso);
      if (beforeCount > 0 && (sunnahBeforeDone[p] ?? false)) {
        pts += 10;
      } else if (isFriday &&
          p == PrayerId.dhuhr &&
          (sunnahBeforeDone[p] ?? false)) {
        pts += 10; // Jumu'ah early attendance & Tahiyyat al-Masjid
      }
      if (p.hasOptionalBeforeNafila && (sunnahBeforeDone[p] ?? false)) {
        pts += 8;
      }
      if (afterCount > 0 && (sunnahAfterDone[p] ?? false)) {
        pts += 10;
      }
    }
    if (duhaDone) pts += 15;
    if (witrDone) pts += 15;
    if (isAllFiveOnTime) pts += 30;
    if (isBaitFilJannahComplete) pts += 40;
    if (vaultClaimed) pts += 25;
    return pts;
  }

  /// Eligible to open today's Dopamine Bonus Vault after logging >= 3 on-time
  /// prayers or completing full Rawatib.
  bool get isVaultEligible => onTimeCount >= 3 || isBaitFilJannahComplete;
}

class PrayerPerTypeStat {
  final PrayerId prayer;
  final int onTimeCount;
  final int lateCount;
  final int missedCount;
  final int sunnahCompletedSessions;

  const PrayerPerTypeStat({
    required this.prayer,
    required this.onTimeCount,
    required this.lateCount,
    required this.missedCount,
    required this.sunnahCompletedSessions,
  });

  int get totalLogged => onTimeCount + lateCount + missedCount;

  /// Combined delay burden used to diagnose which prayer needs most focus.
  int get delayBurden => lateCount + (missedCount * 2);

  double get onTimePercent =>
      totalLogged == 0 ? 0.0 : (onTimeCount / totalLogged) * 100.0;
}

class LatePrayerDaySummary {
  final String dateIso;
  final List<PrayerId> latePrayers;
  final List<PrayerId> missedPrayers;

  const LatePrayerDaySummary({
    required this.dateIso,
    required this.latePrayers,
    required this.missedPrayers,
  });
}

class PrayerRewardBadge {
  final String id;
  final String title;
  final String description;
  final String hadithRef;
  final bool unlocked;
  final int currentProgress;
  final int targetProgress;

  const PrayerRewardBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.hadithRef,
    required this.unlocked,
    required this.currentProgress,
    required this.targetProgress,
  });

  double get progressFraction => targetProgress <= 0
      ? 0.0
      : (currentProgress / targetProgress).clamp(0.0, 1.0);
}

class WeeklyTrendBucket {
  final String label;
  final String rangeLabel;
  final int onTimeCount;
  final int lateCount;
  final int missedCount;
  final int rawatibFullDays;
  final int totalRawatibRakaat;

  const WeeklyTrendBucket({
    required this.label,
    required this.rangeLabel,
    required this.onTimeCount,
    required this.lateCount,
    required this.missedCount,
    required this.rawatibFullDays,
    required this.totalRawatibRakaat,
  });

  int get totalLogged => onTimeCount + lateCount + missedCount;
  double get onTimePercent =>
      totalLogged == 0 ? 0.0 : (onTimeCount / totalLogged) * 100.0;
}

class PrayerRankTier {
  final int level;
  final String title;
  final String encouragement;
  final int minPoints;
  final int? nextMinPoints;
  final String? nextTitle;

  const PrayerRankTier({
    required this.level,
    required this.title,
    required this.encouragement,
    required this.minPoints,
    required this.nextMinPoints,
    required this.nextTitle,
  });

  static const List<PrayerRankTier> tiers = [
    PrayerRankTier(
      level: 1,
      title: 'مُبادر للصلاة',
      encouragement: 'بداية مباركة! احرص على إجابة المؤذن فوراً.',
      minPoints: 0,
      nextMinPoints: 200,
      nextTitle: 'طالب الخشوع',
    ),
    PrayerRankTier(
      level: 2,
      title: 'طالب الخشوع',
      encouragement: 'خطوات ثابتة نحو المواظبة على الفرائض في وقتها.',
      minPoints: 200,
      nextMinPoints: 600,
      nextTitle: 'مُحافظ على الوقت',
    ),
    PrayerRankTier(
      level: 3,
      title: 'مُحافظ على الوقت',
      encouragement: 'أصبحت الصلاة على وقتها عادة راسخة في يومك.',
      minPoints: 600,
      nextMinPoints: 1400,
      nextTitle: 'عاشق الرواتب والنوافل',
    ),
    PrayerRankTier(
      level: 4,
      title: 'عاشق الرواتب والنوافل',
      encouragement: 'تُحيي السنن الرواتب والنوافل إلى جانب الفرائض!',
      minPoints: 1400,
      nextMinPoints: 3000,
      nextTitle: 'إمام الهمّة',
    ),
    PrayerRankTier(
      level: 5,
      title: 'إمام الهمّة',
      encouragement: 'مرتبة رفيعة في الانضباط والمداومة — ثبّتك الله!',
      minPoints: 3000,
      nextMinPoints: null,
      nextTitle: null,
    ),
  ];

  static PrayerRankTier forPoints(int points) {
    PrayerRankTier current = tiers.first;
    for (final tier in tiers) {
      if (points >= tier.minPoints) {
        current = tier;
      }
    }
    return current;
  }
}

class PrayerAnalyticsSummary {
  final int windowDays;
  final int totalPoints;
  final PrayerRankTier rank;
  final int currentOnTimeStreak;
  final int bestOnTimeStreak;
  final int perfectDaysCount;
  final int rawatibFullDaysCount;
  final int windowPerfectDaysCount;
  final int windowRawatibFullDaysCount;
  final int windowRawatibRakaatTotal;
  final int windowDuhaDays;
  final int windowWitrDays;
  final int windowAsrNafilaDays;
  final int totalOnTime;
  final int totalLate;
  final int totalMissed;
  final int daysWithLateOrMissed;
  final Map<PrayerId, PrayerPerTypeStat> perPrayer;
  final PrayerId? mostDelayedPrayer;
  final List<LatePrayerDaySummary> lateDays;
  final List<DailyPrayerRecord> recentRecords;
  final List<WeeklyTrendBucket> weeklyTrendBuckets;
  final List<PrayerRewardBadge> badges;

  const PrayerAnalyticsSummary({
    required this.windowDays,
    required this.totalPoints,
    required this.rank,
    required this.currentOnTimeStreak,
    required this.bestOnTimeStreak,
    required this.perfectDaysCount,
    required this.rawatibFullDaysCount,
    required this.windowPerfectDaysCount,
    required this.windowRawatibFullDaysCount,
    required this.windowRawatibRakaatTotal,
    required this.windowDuhaDays,
    required this.windowWitrDays,
    required this.windowAsrNafilaDays,
    required this.totalOnTime,
    required this.totalLate,
    required this.totalMissed,
    required this.daysWithLateOrMissed,
    required this.perPrayer,
    required this.mostDelayedPrayer,
    required this.lateDays,
    required this.recentRecords,
    required this.weeklyTrendBuckets,
    required this.badges,
  });

  int get totalLogged => totalOnTime + totalLate + totalMissed;

  double get onTimeOverallPercent =>
      totalLogged == 0 ? 0.0 : (totalOnTime / totalLogged) * 100.0;

  String get periodTitleAr => switch (windowDays) {
        7 => 'التقرير الأسبوعي (٧ أيام)',
        30 => 'التقرير الشهري (٣٠ يوماً)',
        90 => 'التقرير الربع سنوي (٣ أشهر)',
        _ => 'تقرير آخر $windowDays يوماً',
      };

  /// Letter & title evaluation combining on-time prayer %, Rawatib, and Nawafil.
  ({String code, String title, String advice}) get masteryEvaluation {
    if (totalLogged == 0) {
      return (
        code: '—',
        title: 'بداية الانطلاق',
        advice: 'ابدأ بتسجيل صلوات اليوم والسنن الرواتب لتبني أول سلسلة التزام.',
      );
    }
    final pct = onTimeOverallPercent;
    if (pct >= 92 && windowRawatibFullDaysCount >= (windowDays / 3).floor()) {
      return (
        code: 'A+',
        title: 'قدوة في المحافظة والسنن',
        advice: 'ثبات مبارك في الفرائض والنوافل! حافظ على قيام الليل وورد القرآن.',
      );
    }
    if (pct >= 85) {
      return (
        code: 'A',
        title: 'محافظ متميّز على الوقت',
        advice: 'أداؤك عالٍ في الفرائض، اجعل هدفك القادم إتمام الـ ١٢ ركعة راتبة يومياً.',
      );
    }
    if (pct >= 70) {
      return (
        code: 'B+',
        title: 'في طريق الثبات',
        advice: 'استعِن بمنبّه التبكير قبل الأذان بـ ١٠ دقائق لرفع نسبتك فوق ٨٥٪.',
      );
    }
    if (pct >= 50) {
      return (
        code: 'B',
        title: 'مجتهد متدرّج',
        advice: 'عالج الصلاة الأكثر تأخيراً أولاً ولا تُفرّط بسنة الفجر وركعتي الضحى.',
      );
    }
    return (
      code: 'C',
      title: 'عزيمة متجددة',
      advice: 'أصلح صلاتك يصلح يومك كلّه؛ ابدأ اليوم بعهد عدم تأخير صلاة واحدة.',
    );
  }
}
