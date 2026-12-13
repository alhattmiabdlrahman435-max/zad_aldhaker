import 'dart:math' as math;
import '../../utils/hijri_utils.dart';
import '../models/ramadan_models.dart';

class RamadanContextInfo {
  final HijriDate adjustedHijri;
  final DateTime gregorian;
  final ActiveSeason activeSeason;
  final bool isRamadanByDate;
  final bool isRamadanModeActive;
  final bool isDhulHijjahByDate;
  final bool isDhulHijjahModeActive;
  final bool isYearRoundModeActive;
  final int ramadanDay; // 1..30 (clamped when active)
  final int ramadanYear;
  final int ramadanLength; // 29 or 30
  final int dhulHijjahDay; // 1..13 (clamped when active)
  final int dhulHijjahYear;
  final bool isLastTenNights;
  final bool isOddNight;
  final bool isEidWindow; // Shawwal 1..3
  final bool isArafahDay; // Dhul-Hijjah 9
  final bool isAdhaEidWindow; // Dhul-Hijjah 10..13
  final int daysUntilRamadan;
  final int daysUntilDhulHijjah;
  final int daysRemainingInRamadan;
  final DateTime expectedEidDate;
  final bool isWhiteDays; // 13, 14, 15 Hijri
  final bool isMondayOrThursday;
  final bool isFriday;
  final bool isShawwalSixWindow; // Shawwal 2..29
  final bool isAshuraWindow; // Muharram 9..10

  const RamadanContextInfo({
    required this.adjustedHijri,
    required this.gregorian,
    required this.activeSeason,
    required this.isRamadanByDate,
    required this.isRamadanModeActive,
    required this.isDhulHijjahByDate,
    required this.isDhulHijjahModeActive,
    required this.isYearRoundModeActive,
    required this.ramadanDay,
    required this.ramadanYear,
    required this.ramadanLength,
    required this.dhulHijjahDay,
    required this.dhulHijjahYear,
    required this.isLastTenNights,
    required this.isOddNight,
    required this.isEidWindow,
    required this.isArafahDay,
    required this.isAdhaEidWindow,
    required this.daysUntilRamadan,
    required this.daysUntilDhulHijjah,
    required this.daysRemainingInRamadan,
    required this.expectedEidDate,
    required this.isWhiteDays,
    required this.isMondayOrThursday,
    required this.isFriday,
    required this.isShawwalSixWindow,
    required this.isAshuraWindow,
  });
}

/// Pure-Dart astronomical prayer times, Ramadan Imsakiyah, Qibla bearing, and Hijri context engine.
class PrayerCalculator {
  static const double _kaabaLat = 21.4225;
  static const double _kaabaLng = 39.8262;

  /// Evaluates the current Ramadan / Dhul-Hijjah / Year-Round state given settings and optional current time.
  static RamadanContextInfo getRamadanContext(
    RamadanSettings settings, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final adjustedGregorian = current.add(Duration(days: settings.hijriOffsetDays));
    final hijri = HijriDate.fromGregorian(adjustedGregorian);

    final isRamadanDate = hijri.month == 9;
    final isEid = hijri.month == 10 && hijri.day >= 1 && hijri.day <= 3;
    final isDhulHijjahDate = hijri.month == 12 && hijri.day >= 1 && hijri.day <= 13;
    final isArafah = hijri.month == 12 && hijri.day == 9;
    final isAdhaEid = hijri.month == 12 && hijri.day >= 10 && hijri.day <= 13;

    final int targetRamadanYear = hijri.month > 9 ? hijri.year + 1 : hijri.year;
    final int activeYear = isRamadanDate ? hijri.year : targetRamadanYear;
    final int ramadanLen = HijriDate.daysInMonth(activeYear, 9);

    final int targetDhulHijjahYear =
        (hijri.month == 12 && hijri.day > 13) ? hijri.year + 1 : hijri.year;
    final int activeDhulHijjahYear =
        isDhulHijjahDate ? hijri.year : targetDhulHijjahYear;

    final ActiveSeason activeSeason;
    switch (settings.effectiveSeasonMode) {
      case AppSeasonMode.auto:
        if (isRamadanDate || isEid) {
          activeSeason = ActiveSeason.ramadan;
        } else if (isDhulHijjahDate) {
          activeSeason = ActiveSeason.dhulHijjah;
        } else {
          activeSeason = ActiveSeason.yearRound;
        }
        break;
      case AppSeasonMode.ramadan:
        activeSeason = ActiveSeason.ramadan;
        break;
      case AppSeasonMode.dhulHijjah:
        activeSeason = ActiveSeason.dhulHijjah;
        break;
      case AppSeasonMode.yearRound:
        activeSeason = ActiveSeason.yearRound;
        break;
    }

    final isActive = activeSeason == ActiveSeason.ramadan;
    final isDhulHijjahActive = activeSeason == ActiveSeason.dhulHijjah;
    final isYearRoundActive = activeSeason == ActiveSeason.yearRound;

    final int currentDay = isRamadanDate ? hijri.day.clamp(1, ramadanLen) : 1;
    final int currentDhulHijjahDay =
        isDhulHijjahDate ? hijri.day.clamp(1, 13) : 1;
    final bool lastTen = isRamadanDate && currentDay >= 21;
    final bool oddNight = lastTen && currentDay.isOdd;

    final startOfTargetRamadan =
        HijriDate(year: targetRamadanYear, month: 9, day: 1).toGregorian();
    final todayDateOnly = DateTime(current.year, current.month, current.day);
    final int daysUntil = isRamadanDate
        ? 0
        : startOfTargetRamadan
            .subtract(Duration(days: settings.hijriOffsetDays))
            .difference(todayDateOnly)
            .inDays
            .clamp(0, 400);

    final startOfTargetDhulHijjah =
        HijriDate(year: targetDhulHijjahYear, month: 12, day: 1).toGregorian();
    final int daysUntilDh = isDhulHijjahDate
        ? 0
        : startOfTargetDhulHijjah
            .subtract(Duration(days: settings.hijriOffsetDays))
            .difference(todayDateOnly)
            .inDays
            .clamp(0, 400);

    final int daysRemaining = isRamadanDate ? (ramadanLen - currentDay) : ramadanLen;
    final expectedEid = HijriDate(year: activeYear, month: 10, day: 1)
        .toGregorian()
        .subtract(Duration(days: settings.hijriOffsetDays));

    return RamadanContextInfo(
      adjustedHijri: hijri,
      gregorian: current,
      activeSeason: activeSeason,
      isRamadanByDate: isRamadanDate,
      isRamadanModeActive: isActive,
      isDhulHijjahByDate: isDhulHijjahDate,
      isDhulHijjahModeActive: isDhulHijjahActive,
      isYearRoundModeActive: isYearRoundActive,
      ramadanDay: currentDay,
      ramadanYear: activeYear,
      ramadanLength: ramadanLen,
      dhulHijjahDay: currentDhulHijjahDay,
      dhulHijjahYear: activeDhulHijjahYear,
      isLastTenNights: lastTen,
      isOddNight: oddNight,
      isEidWindow: isEid,
      isArafahDay: isArafah,
      isAdhaEidWindow: isAdhaEid,
      daysUntilRamadan: daysUntil,
      daysUntilDhulHijjah: daysUntilDh,
      daysRemainingInRamadan: daysRemaining,
      expectedEidDate: expectedEid,
      isWhiteDays: hijri.day == 13 || hijri.day == 14 || hijri.day == 15,
      isMondayOrThursday: current.weekday == DateTime.monday ||
          current.weekday == DateTime.thursday,
      isFriday: current.weekday == DateTime.friday,
      isShawwalSixWindow: hijri.month == 10 && hijri.day >= 2,
      isAshuraWindow: hijri.month == 1 && (hijri.day == 9 || hijri.day == 10),
    );
  }

  /// Calculates prayer times for a single Gregorian date using solar astronomical formulas.
  static PrayerTimesDay calculateForDate(
    DateTime date,
    RamadanSettings settings, {
    int? ramadanDay,
  }) {
    final baseDate = DateTime(date.year, date.month, date.day);
    final jd = _julianDate(baseDate.year, baseDate.month, baseDate.day) -
        settings.longitude / (15.0 * 24.0);

    final params = _methodParams(settings.calculationMethod);
    final fajrAngle = params['fajr']!;
    final ishaValue = params['isha']!;
    final ishaIsMinutes = params['ishaMin'] == 1.0;

    // Initial passes at standard fractional day times
    double fajrH = _computeSunAngleTime(jd, 5 / 24.0, settings.latitude, fajrAngle, ccw: true);
    double sunriseH = _computeSunAngleTime(jd, 6 / 24.0, settings.latitude, 0.833, ccw: true);
    double dhuhrH = _computeMidDay(jd, 12 / 24.0);
    double asrH = _computeAsr(jd, 15 / 24.0, settings.latitude, settings.asrMadhhab);
    double sunsetH = _computeSunAngleTime(jd, 18 / 24.0, settings.latitude, 0.833, ccw: false);
    double ishaH = ishaIsMinutes
        ? sunsetH + (ishaValue / 60.0)
        : _computeSunAngleTime(jd, 19 / 24.0, settings.latitude, ishaValue, ccw: false);

    // Second iteration for high accuracy
    fajrH = _computeSunAngleTime(jd, fajrH / 24.0, settings.latitude, fajrAngle, ccw: true);
    sunriseH = _computeSunAngleTime(jd, sunriseH / 24.0, settings.latitude, 0.833, ccw: true);
    dhuhrH = _computeMidDay(jd, dhuhrH / 24.0);
    asrH = _computeAsr(jd, asrH / 24.0, settings.latitude, settings.asrMadhhab);
    sunsetH = _computeSunAngleTime(jd, sunsetH / 24.0, settings.latitude, 0.833, ccw: false);
    ishaH = ishaIsMinutes
        ? sunsetH + (ishaValue / 60.0)
        : _computeSunAngleTime(jd, ishaH / 24.0, settings.latitude, ishaValue, ccw: false);

    // Shift from solar local time to zone time
    final tzShift = settings.timezoneOffset - settings.longitude / 15.0;

    DateTime toDateTime(double hours, int manualMinutes) {
      final totalMinutes = ((hours + tzShift) * 60.0).round() + manualMinutes;
      return baseDate.add(Duration(minutes: totalMinutes));
    }

    final adj = settings.prayerAdjustments;
    final fajrDt = toDateTime(fajrH, adj['fajr'] ?? 0);
    final sunriseDt = toDateTime(sunriseH, adj['sunrise'] ?? 0);
    final dhuhrDt = toDateTime(dhuhrH, adj['dhuhr'] ?? 0);
    final asrDt = toDateTime(asrH, adj['asr'] ?? 0);
    final maghribDt = toDateTime(sunsetH, adj['maghrib'] ?? 0);
    final ishaDt = toDateTime(ishaH, adj['isha'] ?? 0);
    final imsakDt = fajrDt.subtract(Duration(minutes: settings.imsakOffsetMinutes));

    // Last third of night from Maghrib to next day's Fajr (~same Fajr + 24h)
    final nextFajrApprox = fajrDt.add(const Duration(hours: 24));
    final nightDuration = nextFajrApprox.difference(maghribDt);
    final qiyamStart = maghribDt.add(
      Duration(minutes: (nightDuration.inMinutes * 2 / 3).round()),
    );

    return PrayerTimesDay(
      date: baseDate,
      ramadanDay: ramadanDay,
      imsak: imsakDt,
      fajr: fajrDt,
      sunrise: sunriseDt,
      dhuhr: dhuhrDt,
      asr: asrDt,
      maghrib: maghribDt,
      isha: ishaDt,
      qiyamLastThirdStart: qiyamStart,
    );
  }

  /// Generates full 29/30 day Ramadan Imsakiyah for the active Ramadan year.
  static List<PrayerTimesDay> generateRamadanImsakiyah(RamadanSettings settings) {
    final ctx = getRamadanContext(settings);
    final year = ctx.ramadanYear;
    final length = ctx.ramadanLength;
    final list = <PrayerTimesDay>[];

    for (int d = 1; d <= length; d++) {
      final gDate = HijriDate(year: year, month: 9, day: d)
          .toGregorian()
          .subtract(Duration(days: settings.hijriOffsetDays));
      list.add(calculateForDate(gDate, settings, ramadanDay: d));
    }
    return list;
  }

  /// Great-circle Qibla bearing in degrees clockwise from True North (0..360).
  static double calculateQiblaBearing(double lat, double lng) {
    final phiK = _deg2rad(_kaabaLat);
    final lambdaK = _deg2rad(_kaabaLng);
    final phi = _deg2rad(lat);
    final lambda = _deg2rad(lng);

    final y = math.sin(lambdaK - lambda);
    final x = math.cos(phi) * math.tan(phiK) - math.sin(phi) * math.cos(lambdaK - lambda);
    final bearing = _rad2deg(math.atan2(y, x));
    return (bearing + 360.0) % 360.0;
  }

  /// Haversine distance in kilometers to Makkah al-Mukarramah.
  static double distanceToMeccaKm(double lat, double lng) {
    const r = 6371.0;
    final dLat = _deg2rad(_kaabaLat - lat);
    final dLon = _deg2rad(_kaabaLng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat)) *
            math.cos(_deg2rad(_kaabaLat)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static String formatTime12Ar(DateTime dt) {
    final h = dt.hour;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = h < 12 ? 'ص' : 'م';
    final displayH = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$displayH:$m $period';
  }

  static String formatCountdown(Duration d) {
    if (d.isNegative) return '00:00:00';
    final hours = d.inHours.toString().padLeft(2, '0');
    final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  static Map<String, double> _methodParams(String method) {
    switch (method) {
      case 'mwl':
        return {'fajr': 18.0, 'isha': 17.0, 'ishaMin': 0.0};
      case 'egypt':
        return {'fajr': 19.5, 'isha': 17.5, 'ishaMin': 0.0};
      case 'karachi':
        return {'fajr': 18.0, 'isha': 18.0, 'ishaMin': 0.0};
      case 'isna':
        return {'fajr': 15.0, 'isha': 15.0, 'ishaMin': 0.0};
      case 'gulf':
        return {'fajr': 18.2, 'isha': 90.0, 'ishaMin': 1.0};
      case 'umm_al_qura':
      default:
        return {'fajr': 18.5, 'isha': 90.0, 'ishaMin': 1.0};
    }
  }

  static double _julianDate(int year, int month, int day) {
    int y = year;
    int m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100.0).floor();
    final b = 2 - a + (a / 4.0).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5;
  }

  static ({double decl, double eqTime}) _sunPosition(double jd) {
    final d = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * _dsin(g) + 0.020 * _dsin(2 * g));
    final e = 23.439 - 0.00000036 * d;
    final ra = _rad2deg(math.atan2(_dcos(e) * _dsin(l), _dcos(l))) / 15.0;
    final eqTime = q / 15.0 - _fixHour(ra);
    final decl = _rad2deg(math.asin(_dsin(e) * _dsin(l)));
    return (decl: decl, eqTime: eqTime);
  }

  static double _computeMidDay(double jd, double t) {
    final pos = _sunPosition(jd + t);
    return _fixHour(12.0 - pos.eqTime);
  }

  static double _computeSunAngleTime(
    double jd,
    double t,
    double lat,
    double angle, {
    required bool ccw,
  }) {
    final pos = _sunPosition(jd + t);
    final noon = _computeMidDay(jd, t);
    final num = -_dsin(angle) - _dsin(pos.decl) * _dsin(lat);
    final den = _dcos(pos.decl) * _dcos(lat);
    final cosVal = (num / den).clamp(-1.0, 1.0);
    final diff = _rad2deg(math.acos(cosVal)) / 15.0;
    return noon + (ccw ? -diff : diff);
  }

  static double _computeAsr(double jd, double t, double lat, int factor) {
    final pos = _sunPosition(jd + t);
    final angle = -_rad2deg(math.atan(1.0 / (factor + _dtan((lat - pos.decl).abs()))));
    return _computeSunAngleTime(jd, t, lat, angle, ccw: false);
  }

  static double _deg2rad(double d) => d * math.pi / 180.0;
  static double _rad2deg(double r) => r * 180.0 / math.pi;
  static double _dsin(double d) => math.sin(_deg2rad(d));
  static double _dcos(double d) => math.cos(_deg2rad(d));
  static double _dtan(double d) => math.tan(_deg2rad(d));
  static double _fixAngle(double a) => (a % 360.0 + 360.0) % 360.0;
  static double _fixHour(double h) => (h % 24.0 + 24.0) % 24.0;
}
