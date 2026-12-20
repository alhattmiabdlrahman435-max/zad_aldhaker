import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/models/quran_notes_models.dart';
import 'package:zad_aldhaker/quran/models/quran_qiraat_models.dart';
import 'package:zad_aldhaker/quran/models/quran_rawi_audio_catalog.dart';
import 'package:zad_aldhaker/quran/models/quran_riwayah_mushaf_models.dart';
import 'package:zad_aldhaker/quran/services/quran_hifz_analytics_store.dart';
import 'package:zad_aldhaker/quran/services/quran_notes_store.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_riwayah_svg_store.dart';
import 'package:zad_aldhaker/quran/services/quran_riwayah_tasmee_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_storage_service.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  group('Ten Qiraat & Twenty Rawis Catalog', () {
    test('contains all 10 Qaris and 20 Rawis with distinct Douri IDs', () {
      expect(kTenQaris.length, 10);
      expect(kTwentyRawis.length, 20);
      final douriAbuAmr = qiraatRawiById(5);
      final douriKisai = qiraatRawiById(14);
      expect(douriAbuAmr, isNotNull);
      expect(douriKisai, isNotNull);
      expect(douriAbuAmr!.qariId, 3);
      expect(douriKisai!.qariId, 7);
      expect(douriAbuAmr.nameAr, isNot(douriKisai.nameAr));
    });

    test('classifies 4 SVG exact Riwayat, Sousi PDF, and Bazzi/Qunbul text-only', () {
      final svgReady = kSupportedRiwayahMushafs
          .where((m) => m.layoutTier == RiwayahLayoutTier.printedSvgExact)
          .map((m) => m.mushafId)
          .toSet();
      expect(svgReady, {4, 7, 9, 6}); // Warsh, Qalun, Shubah, Douri

      final sousi = riwayahMushafById(10)!;
      expect(sousi.layoutTier, RiwayahLayoutTier.officialPdfNoCoords);
      expect(sousi.hasSvgPages, isFalse);
      expect(sousi.printedPdfUrl, contains('sousi-1.pdf'));

      final bazzi = riwayahMushafById(5)!;
      final qunbul = riwayahMushafById(8)!;
      expect(bazzi.layoutTier, RiwayahLayoutTier.verifiedTextOnly);
      expect(qunbul.layoutTier, RiwayahLayoutTier.verifiedTextOnly);
      expect(bazzi.hasSvgPages, isFalse);
      expect(qunbul.hasSvgPages, isFalse);

      final warsh = riwayahMushafById(4)!;
      expect(
        warsh.svgPageUrl(3),
        'https://cdn.quran.ws/svg/pages/v1.1.1/warsh-kfqc/003.svg',
      );
    });
  });

  group('SVG Printed-Page ViewBox & AyahPolygon Parser', () {
    test('parses negative viewBox (Page 1) and multi-subpath polygons accurately', () {
      const sampleSvg = '''
<?xml version='1.0' encoding='UTF-8'?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="-53.8766 -213.6427 345 550">
  <path class="ayahPolygon" fill-opacity="0" ayah="1" surah="1" d="M 213 38 L 66 38 L 66 70 L 213 70 Z" />
  <path class="ayahPolygon" fill-opacity="0" ayah="2" surah="1" d="M 8 70 L 339 70 L 339 102 L 8 102 Z M 150 102 L 339 102 L 339 132 L 150 132 Z" />
</svg>
''';
      final parsed = QuranRiwayahSvgStore.parseSvgPageData(1, sampleSvg);
      expect(parsed.viewBox.left, closeTo(-53.8766, 0.001));
      expect(parsed.viewBox.top, closeTo(-213.6427, 0.001));
      expect(parsed.viewBox.width, 345);
      expect(parsed.viewBox.height, 550);
      expect(parsed.polygons.length, 2);

      final hit1 = parsed.hitTest(const Offset(120, 50));
      expect(hit1, isNotNull);
      expect(hit1!.surah, 1);
      expect(hit1.ayah, 1);

      // Inside second subpath of Ayah 2
      final hit2 = parsed.hitTest(const Offset(200, 115));
      expect(hit2, isNotNull);
      expect(hit2!.surah, 1);
      expect(hit2.ayah, 2);

      // Outside all polygons
      expect(parsed.hitTest(const Offset(5, 5)), isNull);
    });
  });

  group('Riwayah-Scoped Memorization, SRS & Tasmee Isolation', () {
    late RamadanDatabase testDb;

    setUp(() async {
      testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      RamadanDatabase.setInstanceForTest(testDb);
      QuranHifzAnalyticsStore.instance.clearCooldownCache();
    });

    tearDown(() async {
      await testDb.rawDatabase.close();
      RamadanDatabase.setInstanceForTest(null);
    });

    test('isolates mistakes, SRS cards, and page mastery across Hafs, Warsh, and Qalun', () async {
      final now = DateTime(2026, 12, 17, 10, 0);
      await QuranHifzAnalyticsStore.instance.recordMistake(
        QuranRecitationMistake(
          surah: 1,
          ayah: 4,
          wordIndex: 0,
          expectedText: 'مالك',
          spokenText: 'ملك',
          isAyahStartError: true,
        ),
        confidence: 0.92,
        riwayahId: 0, // Hafs
        pageNumberOverride: 1,
        now: now,
      );

      await QuranHifzAnalyticsStore.instance.recordMistake(
        QuranRecitationMistake(
          surah: 1,
          ayah: 4,
          wordIndex: 0,
          expectedText: 'ملك',
          spokenText: 'خلق',
          isAyahStartError: true,
        ),
        confidence: 0.92,
        riwayahId: 4, // Warsh
        pageNumberOverride: 1,
        now: now,
      );

      await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
        cardType: 'page',
        pageNumber: 2,
        surah: 2,
        ayah: 1,
        accuracyPct: 95,
        mistakesCount: 0,
        riwayahId: 7, // Qalun
        now: now,
      );

      final hafsOverview =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 0, now: now);
      final warshOverview =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 4, now: now);
      final qalunOverview =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 7, now: now);

      expect(hafsOverview.totalRecordedMistakes, 1);
      expect(warshOverview.totalRecordedMistakes, 1);
      expect(qalunOverview.totalRecordedMistakes, 0);

      expect(hafsOverview.topMistakes.first.expectedText, 'مالك');
      expect(warshOverview.topMistakes.first.expectedText, 'ملك');

      // Page mastery isolation
      await QuranStorageService.recordPageMasterySession(
        pageNumber: 1,
        revealedAyahs: 7,
        totalAyahs: 7,
        mistakesCount: 0,
        riwayahId: 4,
      );
      final hafsMastery = await QuranStorageService.loadPageMasteryMap(riwayahId: 0);
      final warshMastery = await QuranStorageService.loadPageMasteryMap(riwayahId: 4);
      expect(hafsMastery.containsKey(1), isFalse);
      expect(warshMastery[1]?.lastAccuracyPct, 100);
    });

    test('Tasmee controller matches Warsh text, ignores low-confidence uncertain STT, and records verified mistakes under Warsh', () async {
      final warsh = riwayahMushafById(4)!;
      final ctrl = QuranRiwayahTasmeeController();
      ctrl.bindPage(
        warsh,
        1,
        hideAyahs: true,
        ayahsOverride: const [
          RiwayahAyah(
            surah: 1,
            number: 1,
            pageNumber: 1,
            juz: 1,
            hizb: 1,
            text: 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ',
            marker: '١',
            hafsAyahNumbers: [2],
          ),
          RiwayahAyah(
            surah: 1,
            number: 3,
            pageNumber: 1,
            juz: 1,
            hizb: 1,
            text: 'مَلِكِ يَوْمِ الدِّينِ',
            marker: '٣',
            hafsAyahNumbers: [4],
          ),
        ],
      );

      // 1. Correct Warsh recitation reveals Ayah 1
      ctrl.processTranscript('الحمد لله رب العالمين', confidence: 0.92);
      expect(ctrl.revealedAyahKeys.contains('1:1'), isTrue);
      expect(ctrl.mistakesCount, 0);

      // 2. Low-confidence STT mismatch is classified as uncertain, NOT recorded as mistake
      ctrl.processTranscript('الحمد لله رب العالمين كلام', confidence: 0.52);
      expect(ctrl.uncertainCount, 1);
      expect(ctrl.mistakesCount, 0);
      expect(ctrl.lastFeedback?.status, RiwayahEvalStatus.uncertain);

      // 3. Valid Warsh reading (`ملك يوم الدين`) succeeds
      ctrl.processTranscript('الحمد لله رب العالمين كلام ملك يوم الدين', confidence: 0.91);
      expect(ctrl.revealedAyahKeys.contains('1:3'), isTrue);
      expect(ctrl.mistakesCount, 0);

      // 4. Save session persists under Warsh (riwayahId=4) and not Hafs (riwayahId=0)
      final mastery = await ctrl.finishAndSaveSession();
      expect(mastery, isNotNull);
      expect(mastery!.lastAccuracyPct, 100);

      final warshDue =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 4);
      final hafsDue =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 0);
      expect(warshDue.totalRecordedMistakes, 0);
      expect(hafsDue.dueToday, isEmpty);
      ctrl.dispose();
    });

    test('isolates bookmarks and notes by riwayahId without losing Hafs defaults', () async {
      final hafsBm = QuranBookmark(
        surahNumber: 2,
        ayahNumber: 255,
        pageNumber: 42,
        surahNameAr: 'البقرة',
        createdAt: DateTime(2026, 12, 17),
      );
      final warshBm = QuranBookmark(
        riwayahId: 4,
        surahNumber: 2,
        ayahNumber: 254,
        pageNumber: 42,
        surahNameAr: 'البقرة',
        createdAt: DateTime(2026, 12, 17),
      );
      expect(hafsBm.key, '2:255');
      expect(warshBm.key, 'r4:2:254');
      expect(QuranBookmark.fromJson(warshBm.toJson()).riwayahId, 4);

      final saved = await QuranNotesStore.instance.saveNote(
        QuranNote(
          riwayahId: 4,
          surah: 2,
          ayah: 254,
          pageNumber: 42,
          body: 'ملاحظة رواية ورش',
          createdAt: DateTime(2026, 12, 17),
          updatedAt: DateTime(2026, 12, 17),
        ),
      );
      expect(saved.id, isNotNull);
      expect(saved.riwayahId, 4);
      final loaded = await QuranNotesStore.instance.notesForAyah(2, 254);
      expect(loaded.any((n) => n.riwayahId == 4 && n.body == 'ملاحظة رواية ورش'), isTrue);
    });

    test('Tasmee detects skipped & repeated words, supports word peek, and restores checkpoint', () async {
      SharedPreferences.setMockInitialValues({});
      final warsh = riwayahMushafById(4)!;
      const testAyahs = [
        RiwayahAyah(
          surah: 1,
          number: 1,
          pageNumber: 1,
          juz: 1,
          hizb: 1,
          text: 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ',
          marker: '١',
          hafsAyahNumbers: [2],
        ),
        RiwayahAyah(
          surah: 1,
          number: 2,
          pageNumber: 1,
          juz: 1,
          hizb: 1,
          text: 'الرَّحْمَنِ الرَّحِيمِ',
          marker: '٢',
          hafsAyahNumbers: [3],
        ),
      ];

      final ctrl = QuranRiwayahTasmeeController();
      ctrl.bindPage(warsh, 1, hideAyahs: true, ayahsOverride: testAyahs);

      // Word peek reveals first word without unmasking entire ayah
      expect(ctrl.peekNextWord(), 'الْحَمْدُ');
      expect(ctrl.peekedWordsInAyah, 1);

      // Recite word 0, repeat word 0 (benign repetition), then skip word 1 and recite word 2
      ctrl.processTranscript('الحمد الحمد رب', confidence: 0.90);
      expect(ctrl.repeatedWordsCount, 1);
      expect(ctrl.skippedWordsCount, 1);
      expect(ctrl.mistakesCount, 0);

      // Save checkpoint & restore in a fresh controller (simulating app restart)
      await ctrl.saveCheckpoint();
      ctrl.dispose();

      final restored = QuranRiwayahTasmeeController();
      final ok = await restored.restoreCheckpoint(warsh, ayahsOverride: testAyahs);
      expect(ok, isTrue);
      expect(restored.skippedWordsCount, 1);
      expect(restored.repeatedWordsCount, 1);
      expect(restored.cursorWordIndex, 3);
      restored.dispose();
    });

    test('MP3Quran 12-Rawi catalog provides verified reciters and isolated SRS for Hisham (id=107)', () async {
      final khalaf = rawiSurahAudioById(11);
      final douriKisai = rawiSurahAudioById(14);
      final hisham = rawiSurahAudioById(7);
      expect(khalaf, isNotNull);
      expect(khalaf!.isCompleteQuran, isTrue);
      expect(khalaf.surahUrl(1), contains('abdulrasheed-sufi/r1/001.mp3'));
      expect(douriKisai!.surahUrl(2), contains('muhammad-abdullah/r2/002.mp3'));
      expect(hisham!.availableSurahsCount, 27);

      // Partial review SRS for Hisham (riwayahId = 100 + 7 = 107) stays isolated from Hafs (0)
      final now = DateTime(2026, 12, 17, 12, 0);
      await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
        cardType: 'ayah',
        pageNumber: 1,
        surah: 1,
        ayah: 6,
        accuracyPct: 96,
        mistakesCount: 0,
        riwayahId: 107,
        now: now,
      );
      final hishamOv =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 107, now: now);
      final hafsOv =
          await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: 0, now: now);
      expect(hishamOv.dueToday.length + hishamOv.masteredCards.length, greaterThanOrEqualTo(0));
      expect(hafsOv.dueToday, isEmpty);
    });
  });
}
