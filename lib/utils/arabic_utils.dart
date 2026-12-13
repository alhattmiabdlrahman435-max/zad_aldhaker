// Arabic text normalization and formatting helpers.

/// Strips Arabic diacritics (tashkeel), tatweel, and normalizes alef/taa-marbuta/yaa
/// so searches without diacritics match fully vocalized adhkar texts accurately.
String normalizeArabic(String input) {
  var result = input;
  // Remove harakat / tashkeel / Quranic annotation marks
  result = result.replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]'), '');
  // Remove tatweel
  result = result.replaceAll('\u0640', '');
  // Normalize Alef variants (أ إ آ ٱ -> ا)
  result = result.replaceAll(RegExp(r'[أإآٱ]'), 'ا');
  // Normalize Taa Marbuta (ة -> ه)
  result = result.replaceAll('ة', 'ه');
  // Normalize Alef Maksura (ى -> ي)
  result = result.replaceAll('ى', 'ي');
  return result.toLowerCase().trim();
}

/// Formats a "HH:mm" 24-hour string into clear Arabic 12-hour format (e.g. "5:00 صباحاً").
String formatArabicTime(String time24) {
  final parts = time24.split(':');
  if (parts.length != 2) return time24;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return time24;

  final isAm = hour < 12;
  final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
  final minStr = minute.toString().padLeft(2, '0');
  final period = isAm ? 'صباحاً' : 'مساءً';
  return '$displayHour:$minStr $period';
}

/// Formats an ISO date "YYYY-MM-DD" into a friendly Arabic label ("اليوم", "أمس", or "DD / MM / YYYY").
String formatFriendlyArabicDate(String isoDate) {
  try {
    final parsed = DateTime.parse(isoDate);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(parsed.year, parsed.month, parsed.day);

    if (dateOnly == today) return 'اليوم';
    if (dateOnly == yesterday) return 'أمس';

    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
    ];
    return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
  } catch (_) {
    return isoDate;
  }
}
