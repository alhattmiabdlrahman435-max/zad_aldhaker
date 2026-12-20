import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getVerseCount;
import 'package:zad_aldhaker/quran/services/quran_audio_helpers.dart';
import 'package:zad_aldhaker/quran/services/quran_linguistic_store.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_manager_service.dart';

void main() {
  test(
    'Section 4 Alignment Verification: Sweeps all 114 Surahs, 6,236 Ayahs, and verifies deterministic word alignment & isolation',
    () async {
      final store = QuranLinguisticStore.instance;
      await store.ensureLoaded();

      int totalSurahs = 0;
      int totalAyahs = 0;
      int totalMushafWords = 0;
      int verifiedAlignedWords = 0;
      int isolatedUnalignedWords = 0;
      int exactCountAyahs = 0;

      for (int surah = 1; surah <= 114; surah++) {
        totalSurahs++;
        final ayahCount = getVerseCount(surah);
        for (int ayah = 1; ayah <= ayahCount; ayah++) {
          totalAyahs++;
          final mushafWords = QuranWordTokenHelper.getReadableUthmaniWords(
            surah,
            ayah,
          );
          final corpusCount = store.corpusWordCountForAyah(surah, ayah);
          expect(corpusCount, greaterThan(0),
              reason: 'Corpus missing ayah $surah:$ayah');
          if (mushafWords.length == corpusCount) {
            exactCountAyahs++;
          }
          for (int w = 0; w < mushafWords.length; w++) {
            totalMushafWords++;
            final res = await store.getWordAnalysis(
              surah: surah,
              ayah: ayah,
              wordIndex0: w,
              displayWord: mushafWords[w],
            );
            if (res != null) {
              verifiedAlignedWords++;
            } else {
              isolatedUnalignedWords++;
            }
          }
        }
      }

      final matchRatePct =
          (verifiedAlignedWords * 100.0 / totalMushafWords).toStringAsFixed(2);
      debugPrint(
        'Alignment Audit: surahs=$totalSurahs, ayahs=$totalAyahs, '
        'exactCountAyahs=$exactCountAyahs/$totalAyahs, '
        'mushafWords=$totalMushafWords, verified=$verifiedAlignedWords ($matchRatePct%), '
        'isolated=$isolatedUnalignedWords',
      );

      expect(totalSurahs, 114);
      expect(totalAyahs, 6236);
      expect(verifiedAlignedWords / totalMushafWords, greaterThan(0.95));
      // Verify invalid/out-of-bounds word is cleanly isolated (null)
      final invalid = await store.getWordAnalysis(
        surah: 1,
        ayah: 1,
        wordIndex0: 99,
      );
      expect(invalid, isNull);
    },
  );

  test('Section 3.2: Tafsir pack integrity verifier rejects truncated/corrupt packs', () {
    expect(
      QuranTafsirManagerService.verifyPackMapIntegrity({'1:1': 'test'}),
      isFalse,
    );
    final validMap = <String, String>{
      '1:1': 'تفسير الفاتحة',
      '114:1': 'تفسير الناس',
      for (int i = 2; i <= 1100; i++) '2:$i': 'تفسير',
    };
    expect(QuranTafsirManagerService.verifyPackMapIntegrity(validMap), isTrue);
  });
}
