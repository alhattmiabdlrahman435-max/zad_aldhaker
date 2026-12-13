// Data models for the offline-first seasonal & daily worship modules.

enum RamadanModePreference { auto, manualOn, manualOff }

enum AppSeasonMode { auto, ramadan, dhulHijjah, yearRound }

enum ActiveSeason { ramadan, dhulHijjah, yearRound }

enum FastingStatus { unselected, fasting, notFasting, qada }

enum KhatmaStatus { active, paused, completed }

enum CharityCategory { sadaqah, zakatFitr, zakatMal }

class CityPreset {
  final String id;
  final String nameAr;
  final String countryAr;
  final double latitude;
  final double longitude;
  final double timezoneOffset;
  final String defaultMethod;

  const CityPreset({
    required this.id,
    required this.nameAr,
    required this.countryAr,
    required this.latitude,
    required this.longitude,
    required this.timezoneOffset,
    this.defaultMethod = 'umm_al_qura',
  });
}

class RamadanSettings {
  final RamadanModePreference modePreference;
  final AppSeasonMode? seasonMode;
  final String cityId;
  final String cityName;
  final double latitude;
  final double longitude;
  final double timezoneOffset;
  final String calculationMethod; // umm_al_qura, mwl, egypt, karachi, isna, gulf
  final int asrMadhhab; // 1 = Jumhur/Shafi'i, 2 = Hanafi
  final int imsakOffsetMinutes; // default 10 min before Fajr
  final int hijriOffsetDays; // -2..+2 for local moon sighting
  final String dashboardStyle; // classic, compact
  final bool showFastingCard;
  final bool showKhatmaCard;
  final bool showWorshipCard;
  final bool showNightPrayerCard;
  final bool showMealsCard;
  final bool showCharityCard;
  final bool showChallengesCard;
  final List<String> sectionOrder;
  final Map<String, int> prayerAdjustments; // fajr, sunrise, dhuhr, asr, maghrib, isha

  const RamadanSettings({
    this.modePreference = RamadanModePreference.auto,
    this.seasonMode,
    this.cityId = 'sanaa',
    this.cityName = 'صنعاء',
    this.latitude = 15.3694,
    this.longitude = 44.1910,
    this.timezoneOffset = 3.0,
    this.calculationMethod = 'umm_al_qura',
    this.asrMadhhab = 1,
    this.imsakOffsetMinutes = 10,
    this.hijriOffsetDays = 0,
    this.dashboardStyle = 'classic',
    this.showFastingCard = true,
    this.showKhatmaCard = true,
    this.showWorshipCard = true,
    this.showNightPrayerCard = true,
    this.showMealsCard = true,
    this.showCharityCard = true,
    this.showChallengesCard = true,
    this.sectionOrder = const [
      'fasting',
      'khatma',
      'worship',
      'night',
      'meals',
      'charity',
      'challenges',
    ],
    this.prayerAdjustments = const {
      'fajr': 0,
      'sunrise': 0,
      'dhuhr': 0,
      'asr': 0,
      'maghrib': 0,
      'isha': 0,
    },
  });

  AppSeasonMode get effectiveSeasonMode {
    if (seasonMode != null) return seasonMode!;
    switch (modePreference) {
      case RamadanModePreference.auto:
        return AppSeasonMode.auto;
      case RamadanModePreference.manualOn:
        return AppSeasonMode.ramadan;
      case RamadanModePreference.manualOff:
        return AppSeasonMode.yearRound;
    }
  }

  static RamadanModePreference modePreferenceForSeason(AppSeasonMode mode) {
    switch (mode) {
      case AppSeasonMode.auto:
        return RamadanModePreference.auto;
      case AppSeasonMode.ramadan:
        return RamadanModePreference.manualOn;
      case AppSeasonMode.dhulHijjah:
      case AppSeasonMode.yearRound:
        return RamadanModePreference.manualOff;
    }
  }

  RamadanSettings copyWith({
    RamadanModePreference? modePreference,
    AppSeasonMode? seasonMode,
    String? cityId,
    String? cityName,
    double? latitude,
    double? longitude,
    double? timezoneOffset,
    String? calculationMethod,
    int? asrMadhhab,
    int? imsakOffsetMinutes,
    int? hijriOffsetDays,
    String? dashboardStyle,
    bool? showFastingCard,
    bool? showKhatmaCard,
    bool? showWorshipCard,
    bool? showNightPrayerCard,
    bool? showMealsCard,
    bool? showCharityCard,
    bool? showChallengesCard,
    List<String>? sectionOrder,
    Map<String, int>? prayerAdjustments,
  }) {
    final nextSeasonMode = seasonMode ??
        (modePreference != null
            ? switch (modePreference) {
                RamadanModePreference.auto => AppSeasonMode.auto,
                RamadanModePreference.manualOn => AppSeasonMode.ramadan,
                RamadanModePreference.manualOff => AppSeasonMode.yearRound,
              }
            : this.seasonMode);
    final nextModePref = modePreference ??
        (seasonMode != null
            ? modePreferenceForSeason(seasonMode)
            : this.modePreference);

    return RamadanSettings(
      modePreference: nextModePref,
      seasonMode: nextSeasonMode,
      cityId: cityId ?? this.cityId,
      cityName: cityName ?? this.cityName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timezoneOffset: timezoneOffset ?? this.timezoneOffset,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      asrMadhhab: asrMadhhab ?? this.asrMadhhab,
      imsakOffsetMinutes: imsakOffsetMinutes ?? this.imsakOffsetMinutes,
      hijriOffsetDays: hijriOffsetDays ?? this.hijriOffsetDays,
      dashboardStyle: dashboardStyle ?? this.dashboardStyle,
      showFastingCard: showFastingCard ?? this.showFastingCard,
      showKhatmaCard: showKhatmaCard ?? this.showKhatmaCard,
      showWorshipCard: showWorshipCard ?? this.showWorshipCard,
      showNightPrayerCard: showNightPrayerCard ?? this.showNightPrayerCard,
      showMealsCard: showMealsCard ?? this.showMealsCard,
      showCharityCard: showCharityCard ?? this.showCharityCard,
      showChallengesCard: showChallengesCard ?? this.showChallengesCard,
      sectionOrder: sectionOrder ?? this.sectionOrder,
      prayerAdjustments: prayerAdjustments ?? this.prayerAdjustments,
    );
  }
}

class PrayerTimesDay {
  final DateTime date;
  final int? ramadanDay;
  final DateTime imsak;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final DateTime qiyamLastThirdStart;

  const PrayerTimesDay({
    required this.date,
    this.ramadanDay,
    required this.imsak,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.qiyamLastThirdStart,
  });
}

class FastingRecord {
  final int ramadanYear;
  final int dayNumber;
  final FastingStatus status;
  final String? excuseNote;
  final DateTime updatedAt;

  const FastingRecord({
    required this.ramadanYear,
    required this.dayNumber,
    required this.status,
    this.excuseNote,
    required this.updatedAt,
  });
}

class WorshipGoalItem {
  final String key;
  final String title;
  final String category;
  final int targetCount;
  final bool enabled;
  final int sortOrder;

  const WorshipGoalItem({
    required this.key,
    required this.title,
    required this.category,
    this.targetCount = 1,
    this.enabled = true,
    this.sortOrder = 0,
  });
}

class WorshipDayLog {
  final String dateIso;
  final String goalKey;
  final int completedCount;
  final bool skipped;

  const WorshipDayLog({
    required this.dateIso,
    required this.goalKey,
    this.completedCount = 0,
    this.skipped = false,
  });
}

class KhatmaPlan {
  final int? id;
  final String title;
  final int totalPages;
  final int totalDays;
  final int completedPages;
  final int currentJuz;
  final String lastSurah;
  final KhatmaStatus status;
  final String? reminderTime;
  final DateTime createdAt;

  const KhatmaPlan({
    this.id,
    required this.title,
    this.totalPages = 604,
    this.totalDays = 30,
    this.completedPages = 0,
    this.currentJuz = 1,
    this.lastSurah = 'سورة الفاتحة',
    this.status = KhatmaStatus.active,
    this.reminderTime,
    required this.createdAt,
  });

  double get completionPercent =>
      totalPages > 0 ? (completedPages / totalPages).clamp(0.0, 1.0) : 0.0;

  int get remainingPages => (totalPages - completedPages).clamp(0, totalPages);

  int dailyTargetPages(int currentRamadanDay) {
    final daysPassed = (currentRamadanDay - 1).clamp(0, totalDays - 1);
    final remainingDays = (totalDays - daysPassed).clamp(1, totalDays);
    return (remainingPages / remainingDays).ceil();
  }
}

class NightWorshipRecord {
  final int ramadanYear;
  final int dayNumber;
  final bool tarawihDone;
  final int tarawihRakaat;
  final bool qiyamDone;
  final bool witrDone;
  final bool itikafDone;

  const NightWorshipRecord({
    required this.ramadanYear,
    required this.dayNumber,
    this.tarawihDone = false,
    this.tarawihRakaat = 8,
    this.qiyamDone = false,
    this.witrDone = false,
    this.itikafDone = false,
  });
}

class MealDayLog {
  final String dateIso;
  final String? suhoorMeal;
  final String? iftarMeal;
  final int waterCups;
  final String? notes;
  final List<String> prepChecked;

  const MealDayLog({
    required this.dateIso,
    this.suhoorMeal,
    this.iftarMeal,
    this.waterCups = 0,
    this.notes,
    this.prepChecked = const [],
  });
}

class CharityRecord {
  final int? id;
  final int ramadanYear;
  final int dayNumber;
  final double amount;
  final CharityCategory category;
  final String? description;
  final DateTime createdAt;

  const CharityRecord({
    this.id,
    required this.ramadanYear,
    required this.dayNumber,
    required this.amount,
    required this.category,
    this.description,
    required this.createdAt,
  });
}

class RamadanChallengeItem {
  final String id;
  final String title;
  final int targetDays;
  final List<int> completedDays;
  final bool isCustom;
  final bool enabled;

  const RamadanChallengeItem({
    required this.id,
    required this.title,
    this.targetDays = 30,
    this.completedDays = const [],
    this.isCustom = false,
    this.enabled = true,
  });
}

class RamadanNoteOrEvent {
  final int? id;
  final int ramadanYear;
  final int dayNumber;
  final String title;
  final String? details;
  final bool isEvent;
  final bool reminderEnabled;

  const RamadanNoteOrEvent({
    this.id,
    required this.ramadanYear,
    required this.dayNumber,
    required this.title,
    this.details,
    this.isEvent = false,
    this.reminderEnabled = false,
  });
}

class RamadanReminderConfig {
  final String key;
  final String title;
  final String description;
  final bool enabled;
  final int offsetMinutes; // relative offset or minutes from midnight
  final bool isRelativeToPrayer;
  final String soundName;

  const RamadanReminderConfig({
    required this.key,
    required this.title,
    required this.description,
    this.enabled = false,
    this.offsetMinutes = 15,
    this.isRelativeToPrayer = true,
    this.soundName = 'default',
  });
}

class RamadanDuaItem {
  final String id;
  final String category; // iftar, suhoor, qiyam, last_ten, laylat_qadr, general
  final String title;
  final String text;
  final String source;
  final String grade;
  final int recommendedRepeat;
  final String? note;

  const RamadanDuaItem({
    required this.id,
    required this.category,
    required this.title,
    required this.text,
    required this.source,
    required this.grade,
    this.recommendedRepeat = 1,
    this.note,
  });
}

class MealIdeaItem {
  final String id;
  final String title;
  final String mealTime; // suhoor | iftar
  final String category; // خفيفة | مشبعة | سريعة
  final String ingredients;

  const MealIdeaItem({
    required this.id,
    required this.title,
    required this.mealTime,
    required this.category,
    required this.ingredients,
  });
}
