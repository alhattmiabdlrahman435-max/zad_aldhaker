import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show appDataRefreshNotifier;
import '../models/prayer_tracker_models.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import 'notification_service.dart';

class PrayerActionFeedback {
  final DailyPrayerRecord record;
  final PrayerAnalyticsSummary analytics;
  final int pointsDelta;
  final String? celebrationTitle;
  final String? celebrationMessage;
  final bool isPositiveMilestone;

  const PrayerActionFeedback({
    required this.record,
    required this.analytics,
    required this.pointsDelta,
    this.celebrationTitle,
    this.celebrationMessage,
    this.isPositiveMilestone = false,
  });
}

/// Manages persistent 5-prayer timeliness, 12 Sunan Rawatib, Duha/Witr,
/// late-prayer diagnostics, reward points/ranks/badges, and early prayer coaching alerts.
class PrayerTrackerService {
  const PrayerTrackerService._();

  static const String _datesIndexKey = 'prayer_logged_dates_v1';
  static const String _dayPrefix = 'prayer_day_';
  static const String _personalRewardKey = 'prayer_personal_reward_v1';
  static const String _earlyRemindersKey = 'prayer_early_reminders_v1';

  /// Notification IDs reserved strictly for Prayer Monitor (`2001..2010`)
  /// so they never collide with Adhkar (`1..103`) or Ramadan (`1001..1050`).
  static const List<int> _earlyNotificationIds = [2001, 2002, 2003, 2004, 2005];

  static String dateToIso(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Returns the Saturday that begins the Islamic/Arabic week containing [date].
  static DateTime saturdayOfWeek(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final daysSinceSaturday = (normalized.weekday + 1) % 7;
    return normalized.subtract(Duration(days: daysSinceSaturday));
  }

  static Future<String?> _readRaw(String key) async {
    try {
      final db = await RamadanDatabase.getInstance();
      final val = await db.getSettingValue(key);
      if (val != null) return val;
    } catch (_) {}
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
      return;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }

  static Future<List<String>> _getLoggedDates() async {
    final raw = await _readRaw(_datesIndexKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).cast<String>().toSet().toList()..sort();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _registerLoggedDate(String dateIso) async {
    final dates = await _getLoggedDates();
    if (!dates.contains(dateIso)) {
      dates.add(dateIso);
      dates.sort();
      await _writeRaw(_datesIndexKey, jsonEncode(dates));
    }
  }

  static Future<DailyPrayerRecord> getRecordForDate(DateTime date) =>
      getRecordForIso(dateToIso(date));

  static Future<DailyPrayerRecord> getRecordForIso(String dateIso) async {
    final raw = await _readRaw('$_dayPrefix$dateIso');
    return DailyPrayerRecord.fromJsonString(dateIso, raw);
  }

  static Future<String> getPersonalRewardGoal() async {
    return (await _readRaw(_personalRewardKey)) ?? '';
  }

  static Future<void> setPersonalRewardGoal(String text) async {
    await _writeRaw(_personalRewardKey, text.trim());
    appDataRefreshNotifier.value++;
  }

  static Future<bool> isEarlyRemindersEnabled() async {
    return (await _readRaw(_earlyRemindersKey)) == '1';
  }

  static Future<RamadanSettings> loadLocationSettings() async {
    try {
      final db = await RamadanDatabase.getInstance();
      return await db.getSettings();
    } catch (_) {
      return const RamadanSettings();
    }
  }

  /// Saves an updated [DailyPrayerRecord] and evaluates newly unlocked milestones/rewards.
  static Future<PrayerActionFeedback> saveRecordWithFeedback(
    DailyPrayerRecord updated, {
    DateTime? nowOverride,
    int analyticsWindowDays = 30,
  }) async {
    final beforeSummary = await getAnalytics(
      windowDays: analyticsWindowDays,
      nowOverride: nowOverride,
    );
    final beforeDay = await getRecordForIso(updated.dateIso);

    await _writeRaw('$_dayPrefix${updated.dateIso}', updated.toJsonString());
    await _registerLoggedDate(updated.dateIso);
    try {
      final db = await RamadanDatabase.getInstance();
      final settings = await db.getSettings();
      final dt = DateTime.tryParse(updated.dateIso) ?? DateTime.now();
      final ctx = PrayerCalculator.getRamadanContext(settings, now: dt);
      await db.syncExternalGoals(
        dateIso: updated.dateIso,
        completedCounts: {
          for (final p in PrayerId.values)
            p.key: (updated.statuses[p] == PrayerStatus.onTime ||
                    updated.statuses[p] == PrayerStatus.late)
                ? 1
                : 0,
          'witr': updated.witrDone ? 1 : 0,
        },
        ramadanYear: ctx.ramadanYear,
        dayNumber: ctx.ramadanDay,
      );
    } catch (_) {}
    ramadanDataChangedNotifier.value++;
    appDataRefreshNotifier.value++;

    final afterSummary = await getAnalytics(
      windowDays: analyticsWindowDays,
      nowOverride: nowOverride,
    );

    final ptsDelta = updated.dailyPoints - beforeDay.dailyPoints;
    String? title;
    String? msg;
    bool milestone = false;

    final unlockedBefore = {
      for (final b in beforeSummary.badges)
        if (b.unlocked) b.id,
    };
    final newlyUnlocked = afterSummary.badges
        .where((b) => b.unlocked && !unlockedBefore.contains(b.id))
        .toList();

    if (afterSummary.rank.level > beforeSummary.rank.level) {
      milestone = true;
      title = '🌟 ارتقيت إلى رتبة: ${afterSummary.rank.title}!';
      msg = afterSummary.rank.encouragement;
    } else if (newlyUnlocked.isNotEmpty) {
      final badge = newlyUnlocked.first;
      milestone = true;
      title = '🏅 وسام جديد: ${badge.title}';
      msg = '${badge.description}\n${badge.hadithRef}';
    } else if (!beforeDay.isBaitFilJannahComplete &&
        updated.isBaitFilJannahComplete) {
      milestone = true;
      title = '🏛️ بُني لك بيت في الجنة بإذن الله!';
      msg = 'أتممت ١٢ ركعة من السنن الرواتب اليوم (+٤٠ نقطة مكافأة).';
    } else if (!beforeDay.isAllFiveOnTime && updated.isAllFiveOnTime) {
      milestone = true;
      title = '✨ يوم مثالي: ٥ من ٥ في وقتها!';
      msg = 'بارك الله في وقتك، نلت +٣٠ نقطة مكافأة الانضباط الكامل.';
    } else if (ptsDelta > 0) {
      title = 'تُقبِّل طاعتك! (+$ptsDelta نقطة همّة)';
      msg = updated.lateCount > beforeDay.lateCount
          ? 'صليت الفريضة في ذمتك، ولنجتهد في التبكير للصلاة القادمة!'
          : 'أحسنت! استمر على الصلاة في وقتها والسنن الرواتب.';
    }

    return PrayerActionFeedback(
      record: updated,
      analytics: afterSummary,
      pointsDelta: ptsDelta,
      celebrationTitle: title,
      celebrationMessage: msg,
      isPositiveMilestone: milestone,
    );
  }

  /// Returns the Friday/weekday-aware time windows for all 5 prayers on [dateIso].
  static Map<PrayerId, PrayerTimeWindow> computeWindowsForDate(
    String dateIso,
    RamadanSettings settings,
  ) {
    final dt = DateTime.tryParse(dateIso) ?? DateTime.now();
    final dayOnly = DateTime(dt.year, dt.month, dt.day);
    final dayTimes = PrayerCalculator.calculateForDate(dayOnly, settings);
    final nextTimes = PrayerCalculator.calculateForDate(
      dayOnly.add(const Duration(days: 1)),
      settings,
    );
    final isFriday = PrayerId.isFridayIso(dateIso);
    return {
      for (final p in PrayerId.values)
        p: PrayerTimeWindow.calculate(
          prayer: p,
          dayTimes: dayTimes,
          nextDayTimes: nextTimes,
          isFriday: isFriday,
        ),
    };
  }

  /// Returns an effective record where any unlogged prayer whose Fiqh window has
  /// ended (`now >= window.end`) is reflected as [PrayerStatus.missed].
  static DailyPrayerRecord effectiveRecordForDate(
    DailyPrayerRecord raw,
    RamadanSettings settings, {
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final windows = computeWindowsForDate(raw.dateIso, settings);
    final nextStatuses = Map<PrayerId, PrayerStatus>.from(raw.statuses);
    bool changed = false;
    for (final p in PrayerId.values) {
      if (nextStatuses[p] == PrayerStatus.none &&
          windows[p]!.phaseAt(now) == PrayerWindowPhase.expired) {
        nextStatuses[p] = PrayerStatus.missed;
        changed = true;
      }
    }
    return changed ? raw.copyWith(statuses: nextStatuses) : raw;
  }

  /// Persists expired unlogged prayers of today as [PrayerStatus.missed] once
  /// the user has started tracking prayers (at least one logged day exists).
  static Future<DailyPrayerRecord> syncExpiredTodayIfTracking({
    required RamadanSettings settings,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final todayIso = dateToIso(now);
    final current = await getRecordForIso(todayIso);
    final loggedDates = await _getLoggedDates();
    if (loggedDates.isEmpty && current.loggedCount == 0) {
      return effectiveRecordForDate(current, settings, nowOverride: now);
    }

    final windows = computeWindowsForDate(todayIso, settings);
    final nextStatuses = Map<PrayerId, PrayerStatus>.from(current.statuses);
    bool changed = false;
    for (final p in PrayerId.values) {
      if (nextStatuses[p] == PrayerStatus.none &&
          windows[p]!.phaseAt(now) == PrayerWindowPhase.expired) {
        nextStatuses[p] = PrayerStatus.missed;
        changed = true;
      }
    }
    if (!changed) return current;
    final updated = current.copyWith(statuses: nextStatuses);
    await _writeRaw('$_dayPrefix$todayIso', updated.toJsonString());
    await _registerLoggedDate(todayIso);
    return updated;
  }

  /// Records a single time-aware tap for [prayer] on [dateIso]:
  /// - [PrayerWindowPhase.upcoming] -> ignored (locked until Adhan)
  /// - [PrayerWindowPhase.onTime]   -> [PrayerStatus.onTime]
  /// - [PrayerWindowPhase.late]     -> [PrayerStatus.late]
  /// - [PrayerWindowPhase.expired]  -> [PrayerStatus.missed]
  static Future<PrayerActionFeedback> tapSinglePrayerAction({
    required String dateIso,
    required PrayerId prayer,
    RamadanSettings? settings,
    DateTime? nowOverride,
    int analyticsWindowDays = 30,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final effectiveSettings = settings ?? await loadLocationSettings();
    final window = computeWindowsForDate(dateIso, effectiveSettings)[prayer]!;
    final phase = window.phaseAt(now);
    final current = await getRecordForIso(dateIso);

    if (phase == PrayerWindowPhase.upcoming) {
      final summary = await getAnalytics(
        windowDays: analyticsWindowDays,
        nowOverride: now,
      );
      return PrayerActionFeedback(
        record: current,
        analytics: summary,
        pointsDelta: 0,
      );
    }

    final targetStatus = switch (phase) {
      PrayerWindowPhase.onTime => PrayerStatus.onTime,
      PrayerWindowPhase.late => PrayerStatus.late,
      PrayerWindowPhase.expired => PrayerStatus.missed,
      PrayerWindowPhase.upcoming => PrayerStatus.none,
    };

    final nextStatuses = Map<PrayerId, PrayerStatus>.from(current.statuses);
    nextStatuses[prayer] = targetStatus;

    // Also lock in any earlier expired unlogged prayers of this day as missed.
    final windows = computeWindowsForDate(dateIso, effectiveSettings);
    for (final other in PrayerId.values) {
      if (nextStatuses[other] == PrayerStatus.none &&
          windows[other]!.phaseAt(now) == PrayerWindowPhase.expired) {
        nextStatuses[other] = PrayerStatus.missed;
      }
    }

    return saveRecordWithFeedback(
      current.copyWith(statuses: nextStatuses),
      nowOverride: now,
      analyticsWindowDays: analyticsWindowDays,
    );
  }

  /// Claims today's Dopamine Bonus Vault (+25 pts) once [DailyPrayerRecord.isVaultEligible].
  static Future<PrayerActionFeedback> claimDailyVault({
    required String dateIso,
    DateTime? nowOverride,
    int analyticsWindowDays = 30,
  }) async {
    final current = await getRecordForIso(dateIso);
    if (!current.isVaultEligible || current.vaultClaimed) {
      final summary = await getAnalytics(
        windowDays: analyticsWindowDays,
        nowOverride: nowOverride,
      );
      return PrayerActionFeedback(
        record: current,
        analytics: summary,
        pointsDelta: 0,
      );
    }
    final updated = current.copyWith(vaultClaimed: true);
    final fb = await saveRecordWithFeedback(
      updated,
      nowOverride: nowOverride,
      analyticsWindowDays: analyticsWindowDays,
    );
    return PrayerActionFeedback(
      record: fb.record,
      analytics: fb.analytics,
      pointsDelta: 25,
      celebrationTitle: '🎁 فُتح صندوق المكافأة اليومية! (+٢٥ نقطة)',
      celebrationMessage:
          'بشارة: «مَنْ غَدَا إِلَى الْمَسْجِدِ أَوْ رَاحَ أَعَدَّ اللَّهُ لَهُ نُزُلًا فِي الْجَنَّةِ كُلَّمَا غَدَا أَوْ رَاحَ» [متفق عليه]',
      isPositiveMilestone: true,
    );
  }

  /// Quick helper to set a prayer's timeliness status for [dateIso].
  static Future<PrayerActionFeedback> setPrayerStatus({
    required String dateIso,
    required PrayerId prayer,
    required PrayerStatus status,
    DateTime? nowOverride,
    int analyticsWindowDays = 30,
  }) async {
    final current = await getRecordForIso(dateIso);
    final nextStatuses = Map<PrayerId, PrayerStatus>.from(current.statuses);
    nextStatuses[prayer] =
        nextStatuses[prayer] == status ? PrayerStatus.none : status;
    return saveRecordWithFeedback(
      current.copyWith(statuses: nextStatuses),
      nowOverride: nowOverride,
      analyticsWindowDays: analyticsWindowDays,
    );
  }

  /// Toggles before/after Sunnah for a specific prayer on [dateIso].
  static Future<PrayerActionFeedback> togglePrayerSunnah({
    required String dateIso,
    required PrayerId prayer,
    required bool isBefore,
    DateTime? nowOverride,
    int analyticsWindowDays = 30,
  }) async {
    final current = await getRecordForIso(dateIso);
    if (isBefore) {
      final map = Map<PrayerId, bool>.from(current.sunnahBeforeDone);
      map[prayer] = !(map[prayer] ?? false);
      return saveRecordWithFeedback(
        current.copyWith(sunnahBeforeDone: map),
        nowOverride: nowOverride,
        analyticsWindowDays: analyticsWindowDays,
      );
    } else {
      final map = Map<PrayerId, bool>.from(current.sunnahAfterDone);
      map[prayer] = !(map[prayer] ?? false);
      return saveRecordWithFeedback(
        current.copyWith(sunnahAfterDone: map),
        nowOverride: nowOverride,
        analyticsWindowDays: analyticsWindowDays,
      );
    }
  }

  /// Toggles daily Duha or Witr voluntary prayer.
  static Future<PrayerActionFeedback> toggleExtraNafila({
    required String dateIso,
    bool? duha,
    bool? witr,
    DateTime? nowOverride,
    int analyticsWindowDays = 30,
  }) async {
    final current = await getRecordForIso(dateIso);
    return saveRecordWithFeedback(
      current.copyWith(
        duhaDone: duha ?? current.duhaDone,
        witrDone: witr ?? current.witrDone,
      ),
      nowOverride: nowOverride,
      analyticsWindowDays: analyticsWindowDays,
    );
  }

  /// Computes lifetime points/ranks/badges plus detailed analytics over the past [windowDays].
  static Future<PrayerAnalyticsSummary> getAnalytics({
    int windowDays = 30,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final allDates = await _getLoggedDates();
    final Map<String, DailyPrayerRecord> byIso = {};
    for (final iso in allDates) {
      final rec = await getRecordForIso(iso);
      if (rec.loggedCount > 0 ||
          rec.rawatibRakaatDone > 0 ||
          rec.duhaDone ||
          rec.witrDone ||
          (rec.sunnahBeforeDone[PrayerId.asr] ?? false)) {
        byIso[iso] = rec;
      }
    }

    // Lifetime totals across all logged days
    int totalPoints = 0;
    int totalFajrOnTime = 0;
    int totalPerfectDays = 0;
    int totalRawatibFullDays = 0;
    int totalDuhaOrWitrDays = 0;

    for (final rec in byIso.values) {
      totalPoints += rec.dailyPoints;
      if (rec.statuses[PrayerId.fajr] == PrayerStatus.onTime) {
        totalFajrOnTime++;
      }
      if (rec.isAllFiveOnTime) totalPerfectDays++;
      if (rec.isBaitFilJannahComplete) totalRawatibFullDays++;
      if (rec.duhaDone && rec.witrDone) totalDuhaOrWitrDays++;
    }

    // Calculate current and best consecutive 5/5 On-Time streak across calendar days
    int currentStreak = 0;
    for (int offset = 0; offset < 365; offset++) {
      final iso = dateToIso(today.subtract(Duration(days: offset)));
      final rec = byIso[iso];
      if (rec != null && rec.isAllFiveOnTime) {
        currentStreak++;
      } else if (offset == 0) {
        // Allow today to still be in progress without breaking yesterday's active streak.
        continue;
      } else {
        break;
      }
    }

    int bestStreak = 0;
    int run = 0;
    final sortedIsos = byIso.keys.toList()..sort();
    DateTime? prevPerfectDate;
    for (final iso in sortedIsos) {
      final rec = byIso[iso]!;
      if (rec.isAllFiveOnTime) {
        final d = DateTime.tryParse(iso);
        if (d != null &&
            prevPerfectDate != null &&
            d.difference(prevPerfectDate).inDays == 1) {
          run++;
        } else {
          run = 1;
        }
        prevPerfectDate = d;
        if (run > bestStreak) bestStreak = run;
      }
    }
    if (currentStreak > bestStreak) bestStreak = currentStreak;

    // Window analytics (last N days ending today)
    final Map<PrayerId, int> onTimeMap = {for (final p in PrayerId.values) p: 0};
    final Map<PrayerId, int> lateMap = {for (final p in PrayerId.values) p: 0};
    final Map<PrayerId, int> missedMap = {for (final p in PrayerId.values) p: 0};
    final Map<PrayerId, int> sunnahMap = {for (final p in PrayerId.values) p: 0};

    int windowOnTime = 0;
    int windowLate = 0;
    int windowMissed = 0;
    int windowPerfectDays = 0;
    int windowRawatibFullDays = 0;
    int windowRawatibRakaatTotal = 0;
    int windowDuhaDays = 0;
    int windowWitrDays = 0;
    int windowAsrNafilaDays = 0;
    int daysWithLateOrMissed = 0;
    final List<LatePrayerDaySummary> lateDays = [];
    final weekStartSaturday = saturdayOfWeek(today);
    final List<DailyPrayerRecord> currentWeekRecords = List.generate(7, (i) {
      final iso = dateToIso(weekStartSaturday.add(Duration(days: i)));
      return byIso[iso] ?? DailyPrayerRecord.empty(iso);
    });

    for (int offset = 0; offset < windowDays; offset++) {
      final iso = dateToIso(today.subtract(Duration(days: offset)));
      if (!byIso.containsKey(iso)) continue;
      final rec = byIso[iso]!;

      if (rec.isAllFiveOnTime) windowPerfectDays++;
      if (rec.isBaitFilJannahComplete) windowRawatibFullDays++;
      windowRawatibRakaatTotal += rec.rawatibRakaatDone;
      if (rec.duhaDone) windowDuhaDays++;
      if (rec.witrDone) windowWitrDays++;
      if (rec.sunnahBeforeDone[PrayerId.asr] ?? false) windowAsrNafilaDays++;

      final List<PrayerId> lateForDay = [];
      final List<PrayerId> missedForDay = [];

      for (final p in PrayerId.values) {
        final st = rec.statuses[p]!;
        if (st == PrayerStatus.onTime) {
          onTimeMap[p] = onTimeMap[p]! + 1;
          windowOnTime++;
        } else if (st == PrayerStatus.late) {
          lateMap[p] = lateMap[p]! + 1;
          windowLate++;
          lateForDay.add(p);
        } else if (st == PrayerStatus.missed) {
          missedMap[p] = missedMap[p]! + 1;
          windowMissed++;
          missedForDay.add(p);
        }
        if ((rec.sunnahBeforeDone[p] ?? false) ||
            (rec.sunnahAfterDone[p] ?? false)) {
          sunnahMap[p] = sunnahMap[p]! + 1;
        }
      }

      if (lateForDay.isNotEmpty || missedForDay.isNotEmpty) {
        daysWithLateOrMissed++;
        lateDays.add(
          LatePrayerDaySummary(
            dateIso: iso,
            latePrayers: lateForDay,
            missedPrayers: missedForDay,
          ),
        );
      }
    }

    final Map<PrayerId, PrayerPerTypeStat> perPrayer = {
      for (final p in PrayerId.values)
        p: PrayerPerTypeStat(
          prayer: p,
          onTimeCount: onTimeMap[p]!,
          lateCount: lateMap[p]!,
          missedCount: missedMap[p]!,
          sunnahCompletedSessions: sunnahMap[p]!,
        ),
    };

    PrayerId? mostDelayed;
    int highestBurden = 0;
    for (final p in PrayerId.values) {
      final stat = perPrayer[p]!;
      if (stat.delayBurden > highestBurden) {
        highestBurden = stat.delayBurden;
        mostDelayed = p;
      }
    }

    final badges = [
      PrayerRewardBadge(
        id: 'on_time_day',
        title: 'منضبط الوقت',
        description: 'إتمام الصلوات الخمس في وقتها خلال يوم واحد',
        hadithRef: '«أحب الأعمال إلى الله الصلاة على وقتها» [متفق عليه]',
        unlocked: totalPerfectDays >= 1,
        currentProgress: totalPerfectDays.clamp(0, 1),
        targetProgress: 1,
      ),
      PrayerRewardBadge(
        id: 'bait_fil_jannah',
        title: 'باني بيت في الجنة',
        description: 'إتمام ١٢ ركعة من السنن الرواتب في يوم واحد',
        hadithRef: '«من صلى اثنتي عشرة ركعة بني له بهن بيت في الجنة» [مسلم]',
        unlocked: totalRawatibFullDays >= 1,
        currentProgress: totalRawatibFullDays.clamp(0, 1),
        targetProgress: 1,
      ),
      PrayerRewardBadge(
        id: 'fajr_guardian',
        title: 'حارس الفجر',
        description: 'صلاة الفجر في وقتها ٧ أيام',
        hadithRef: '«من صلى البردين دخل الجنة» [متفق عليه]',
        unlocked: totalFajrOnTime >= 7,
        currentProgress: totalFajrOnTime.clamp(0, 7),
        targetProgress: 7,
      ),
      PrayerRewardBadge(
        id: 'golden_week',
        title: 'عهد الأسبوع الذهبي',
        description: '٧ أيام متتالية دون تأخير أي صلاة',
        hadithRef: '«أحب الأعمال إلى الله أدومها وإن قل» [متفق عليه]',
        unlocked: bestStreak >= 7,
        currentProgress: bestStreak.clamp(0, 7),
        targetProgress: 7,
      ),
      PrayerRewardBadge(
        id: 'nawafil_lover',
        title: 'أوّاب الضحى والوتر',
        description: 'الجمع بين الضحى والوتر في ٥ أيام',
        hadithRef: 'صلاة الأوّابين وختام الليل بالوتر [صحيح مسلم]',
        unlocked: totalDuhaOrWitrDays >= 5,
        currentProgress: totalDuhaOrWitrDays.clamp(0, 5),
        targetProgress: 5,
      ),
      PrayerRewardBadge(
        id: 'first_row',
        title: 'وسام الصف الأول',
        description: 'تحقيق ١٠٠٠ نقطة همّة من المحافظة والرواتب',
        hadithRef: 'ثمرة المداومة على الفرائض والنوافل',
        unlocked: totalPoints >= 1000,
        currentProgress: totalPoints.clamp(0, 1000),
        targetProgress: 1000,
      ),
    ];

    // Weekly progression buckets from oldest week to current week (Sat -> Fri)
    final int weekBucketsCount = ((windowDays + 6) ~/ 7).clamp(1, 13);
    final List<WeeklyTrendBucket> weeklyTrendBuckets = [];
    for (int w = weekBucketsCount - 1; w >= 0; w--) {
      final start = weekStartSaturday.subtract(Duration(days: w * 7));
      final end = start.add(const Duration(days: 6));
      int wOn = 0;
      int wLate = 0;
      int wMiss = 0;
      int wRawatibFull = 0;
      int wRawatibRakaat = 0;
      for (int d = 0; d < 7; d++) {
        final dt = start.add(Duration(days: d));
        if (dt.isAfter(today)) continue;
        final rec = byIso[dateToIso(dt)];
        if (rec == null) continue;
        wOn += rec.onTimeCount;
        wLate += rec.lateCount;
        wMiss += rec.missedCount;
        if (rec.isBaitFilJannahComplete) wRawatibFull++;
        wRawatibRakaat += rec.rawatibRakaatDone;
      }
      final startShort = '${start.day}/${start.month}';
      final endShort = '${end.day}/${end.month}';
      final weekIndex = weekBucketsCount - w;
      weeklyTrendBuckets.add(
        WeeklyTrendBucket(
          label: w == 0 ? 'الأسبوع الحالي' : 'أسبوع $weekIndex',
          rangeLabel: '$startShort - $endShort',
          onTimeCount: wOn,
          lateCount: wLate,
          missedCount: wMiss,
          rawatibFullDays: wRawatibFull,
          totalRawatibRakaat: wRawatibRakaat,
        ),
      );
    }

    return PrayerAnalyticsSummary(
      windowDays: windowDays,
      totalPoints: totalPoints,
      rank: PrayerRankTier.forPoints(totalPoints),
      currentOnTimeStreak: currentStreak,
      bestOnTimeStreak: bestStreak,
      perfectDaysCount: totalPerfectDays,
      rawatibFullDaysCount: totalRawatibFullDays,
      windowPerfectDaysCount: windowPerfectDays,
      windowRawatibFullDaysCount: windowRawatibFullDays,
      windowRawatibRakaatTotal: windowRawatibRakaatTotal,
      windowDuhaDays: windowDuhaDays,
      windowWitrDays: windowWitrDays,
      windowAsrNafilaDays: windowAsrNafilaDays,
      totalOnTime: windowOnTime,
      totalLate: windowLate,
      totalMissed: windowMissed,
      daysWithLateOrMissed: daysWithLateOrMissed,
      perPrayer: perPrayer,
      mostDelayedPrayer: mostDelayed,
      lateDays: lateDays,
      recentRecords: currentWeekRecords, // Saturday -> Friday
      weeklyTrendBuckets: weeklyTrendBuckets,
      badges: badges,
    );
  }

  /// Enables or disables 10-minute pre-Adhan preparation alerts for all 5 prayers.
  static Future<void> setEarlyRemindersEnabled(bool enabled) async {
    await _writeRaw(_earlyRemindersKey, enabled ? '1' : '0');
    final notif = await NotificationService.getInstance();
    if (!enabled) {
      for (final id in _earlyNotificationIds) {
        await notif.cancelNotification(id);
      }
      return;
    }

    await notif.requestPermissions();
    final settings = await loadLocationSettings();
    final times = PrayerCalculator.calculateForDate(DateTime.now(), settings);
    final entries = <(int id, PrayerId prayer, DateTime adhan)>[
      (_earlyNotificationIds[0], PrayerId.fajr, times.fajr),
      (_earlyNotificationIds[1], PrayerId.dhuhr, times.dhuhr),
      (_earlyNotificationIds[2], PrayerId.asr, times.asr),
      (_earlyNotificationIds[3], PrayerId.maghrib, times.maghrib),
      (_earlyNotificationIds[4], PrayerId.isha, times.isha),
    ];

    for (final e in entries) {
      final prep = e.$3.subtract(const Duration(minutes: 10));
      final sunnahHint = e.$2.beforeLabel ?? e.$2.afterLabel ?? e.$2.virtueHint;
      await notif.scheduleDailyNotification(
        id: e.$1,
        title: 'استعد لصلاة ${e.$2.nameAr} خلال ١٠ دقائق',
        body: 'توضأ وتهيأ للصلاة في أول وقتها • $sunnahHint (${settings.cityName})',
        hour: prep.hour,
        minute: prep.minute,
        payload: 'prayer_monitor_${e.$2.key}',
        channelId: 'prayer_monitor_v1',
        channelName: 'منبه التبكير للصلاة',
        channelDesc: 'تذكير قبل الأذان بـ ١٠ دقائق للمحافظة على الصلاة في وقتها والسنن الرواتب',
      );
    }
  }
}
