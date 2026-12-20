/// Verified `mp3quran.net/api/v3` full-surah audio catalog for Rawis among the
/// 12 non-full-Mushaf transmissions (`rawiId` matches `kTwentyRawis`).
class RawiSurahAudioMeta {
  final int rawiId;
  final String reciterNameAr;
  final String riwayahLabelAr;
  final int availableSurahsCount;
  final String serverBaseUrl;

  const RawiSurahAudioMeta({
    required this.rawiId,
    required this.reciterNameAr,
    required this.riwayahLabelAr,
    required this.availableSurahsCount,
    required this.serverBaseUrl,
  });

  bool get isCompleteQuran => availableSurahsCount >= 114;

  String surahUrl(int surahNumber) {
    final s = surahNumber.clamp(1, 114).toString().padLeft(3, '0');
    return '$serverBaseUrl$s.mp3';
  }
}

/// Verified via `https://mp3quran.net/api/v3/reciters?language=ar&rewaya=...`
/// on 2026-12-17. Never substitutes Hafs recordings for any other Rawi.
const Map<int, RawiSurahAudioMeta> kTwelveRawisSurahAudioCatalog = {
  7: RawiSurahAudioMeta(
    rawiId: 7,
    reciterNameAr: 'أحمد ديبان',
    riwayahLabelAr: 'هشام عن ابن عامر — مرتل',
    availableSurahsCount: 27,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r12/',
  ),
  8: RawiSurahAudioMeta(
    rawiId: 8,
    reciterNameAr: 'مفتاح السلطني',
    riwayahLabelAr: 'ابن ذكوان عن ابن عامر — مرتل',
    availableSurahsCount: 114,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/muftah-saltani/r5/',
  ),
  11: RawiSurahAudioMeta(
    rawiId: 11,
    reciterNameAr: 'عبد الرشيد صوفي',
    riwayahLabelAr: 'خلف عن حمزة — مرتل',
    availableSurahsCount: 114,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r1/',
  ),
  14: RawiSurahAudioMeta(
    rawiId: 14,
    reciterNameAr: 'محمد عبد الحكيم سعيد العبدالله',
    riwayahLabelAr: 'الدوري عن الكسائي — مرتل',
    availableSurahsCount: 114,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-abdullah/r2/',
  ),
  16: RawiSurahAudioMeta(
    rawiId: 16,
    reciterNameAr: 'أحمد ديبان',
    riwayahLabelAr: 'ابن جماز عن أبي جعفر — مرتل',
    availableSurahsCount: 11,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r13/',
  ),
  17: RawiSurahAudioMeta(
    rawiId: 17,
    reciterNameAr: 'ياسر المزروعي',
    riwayahLabelAr: 'قراءة يعقوب الحضرمي (رويس وروح) — مرتل',
    availableSurahsCount: 114,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/yasser-mazrouei/r1/',
  ),
  18: RawiSurahAudioMeta(
    rawiId: 18,
    reciterNameAr: 'ياسر المزروعي',
    riwayahLabelAr: 'قراءة يعقوب الحضرمي (رويس وروح) — مرتل',
    availableSurahsCount: 114,
    serverBaseUrl: 'https://cdn.mp3quran.net/audio/yasser-mazrouei/r1/',
  ),
};

RawiSurahAudioMeta? rawiSurahAudioById(int rawiId) =>
    kTwelveRawisSurahAudioCatalog[rawiId];
