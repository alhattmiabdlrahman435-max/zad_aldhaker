// Pure-Dart astronomical/Kuwaiti Hijri-Gregorian calendar conversion utilities.

class HijriDate {
  final int year;
  final int month; // 1..12
  final int day; // 1..30

  const HijriDate({
    required this.year,
    required this.month,
    required this.day,
  });

  static const List<String> monthNames = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const List<String> gregorianMonthNames = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static const List<String> arabicWeekDays = [
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  String get monthName => monthNames[(month - 1).clamp(0, 11)];

  String get formatted => '$day $monthName $year هـ';

  static String formatGregorian(DateTime date) {
    final dayName = arabicWeekDays[date.weekday % 7];
    final monthName = gregorianMonthNames[date.month - 1];
    return '$dayName، ${date.day} $monthName ${date.year} م';
  }

  /// Converts a Gregorian DateTime to HijriDate using the Kuwaiti/tabular algorithm.
  factory HijriDate.fromGregorian(DateTime date) {
    final jd = _gregorianToJulianDay(date.year, date.month, date.day);
    return _julianDayToHijri(jd);
  }

  /// Converts this Hijri date back to a Gregorian DateTime.
  DateTime toGregorian() {
    final jd = _hijriToJulianDay(year, month, day);
    return _julianDayToGregorian(jd);
  }

  /// Number of days in a given Hijri month (29 or 30).
  static int daysInMonth(int hYear, int hMonth) {
    final startJd = _hijriToJulianDay(hYear, hMonth, 1);
    final nextMonth = hMonth == 12 ? 1 : hMonth + 1;
    final nextYear = hMonth == 12 ? hYear + 1 : hYear;
    final nextJd = _hijriToJulianDay(nextYear, nextMonth, 1);
    return nextJd - startJd;
  }

  static int _gregorianToJulianDay(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;
  }

  static HijriDate _julianDayToHijri(int jd) {
    final l = jd - 1948440 + 10632;
    final n = ((l - 1) ~/ 10631);
    final l2 = l - 10631 * n + 354;
    final j = ((10985 - l2) ~/ 5316) * ((50 * l2) ~/ 17719) +
        (l2 ~/ 5670) * ((43 * l2) ~/ 15238);
    final l3 = l2 -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final month = (24 * l3) ~/ 709;
    final day = l3 - ((709 * month) ~/ 24);
    final year = 30 * n + j - 30;
    return HijriDate(year: year, month: month, day: day);
  }

  static int _hijriToJulianDay(int year, int month, int day) {
    return ((11 * year + 3) ~/ 30) +
        354 * year +
        30 * month -
        ((month - 1) ~/ 2) +
        day +
        1948440 -
        385;
  }

  static DateTime _julianDayToGregorian(int jd) {
    final a = jd + 32044;
    final b = (4 * a + 3) ~/ 146097;
    final c = a - ((146097 * b) ~/ 4);
    final d = (4 * c + 3) ~/ 1461;
    final e = c - ((1461 * d) ~/ 4);
    final m = (5 * e + 2) ~/ 153;
    final day = e - ((153 * m + 2) ~/ 5) + 1;
    final month = m + 3 - 12 * (m ~/ 10);
    final year = 100 * b + d - 4800 + (m ~/ 10);
    return DateTime(year, month, day);
  }

  /// Notable Islamic dates for the given Hijri month & day.
  String? get occasionName {
    if (month == 1 && day == 1) return 'رأس السنة الهجرية';
    if (month == 1 && day == 10) return 'يوم عاشوراء';
    if (month == 3 && day == 12) return 'ذكرى المولد النبوي الشريف';
    if (month == 7 && day == 27) return 'ليلة الإسراء والمعراج';
    if (month == 8 && day == 15) return 'ليلة النصف من شعبان';
    if (month == 9 && day == 1) return 'غرة شهر رمضان المبارك';
    if (month == 9 && day == 27) return 'ليلة السابع والعشرين من رمضان';
    if (month == 10 && day == 1) return 'عيد الفطر المبارك';
    if (month == 12 && day == 1) return 'غرة عشر ذي الحجة المباركات';
    if (month == 12 && day == 9) return 'يوم عرفة';
    if (month == 12 && day == 10) return 'عيد الأضحى المبارك';
    if (month == 12 && day >= 11 && day <= 13) return 'أيام التشريق';
    return null;
  }
}
