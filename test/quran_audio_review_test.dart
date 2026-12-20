import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/screens/mushaf_reader_screen.dart';
import 'package:zad_aldhaker/quran/services/quran_audio_service.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_similarity_service.dart';
import 'package:zad_aldhaker/quran/services/quran_storage_service.dart';
import 'package:zad_aldhaker/quran/services/quran_tajweed_error_explainer.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_recitation_service.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';
import 'package:zad_aldhaker/theme/app_theme.dart';

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (int i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    const eventChannel = EventChannel('dev.tilawa/events');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          eventChannel,
          MockStreamHandler.inline(onListen: (_, _) {}, onCancel: (_) {}),
        );
  });

  tearDown(() {
    RamadanDatabase.setInstanceForTest(null);
  });

  group('QuranReciter & QuranReaderSettings', () {
    test('builds valid EveryAyah verse URLs and QuranCDN word URLs', () {
      final alafasy = QuranReciter.byId('alafasy');
      expect(
        alafasy.ayahAudioUrl(1, 1),
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
      );
      expect(
        alafasy.ayahAudioUrl(2, 255),
        'https://everyayah.com/data/Alafasy_128kbps/002255.mp3',
      );

      final warsh = QuranReciter.byId('warsh_ibrahim_aldosary');
      expect(warsh.riwayahAr, 'ورش عن نافع');
      expect(
        warsh.ayahAudioUrl(18, 10),
        'https://everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps/018010.mp3',
      );

      expect(
        QuranReciter.wordAudioUrl(1, 1, 1),
        'https://audio.qurancdn.com/wbw/001_001_001.mp3',
      );
      expect(
        QuranReciter.wordAudioUrl(2, 26, 4),
        'https://audio.qurancdn.com/wbw/002_026_004.mp3',
      );
    });

    test('persists and restores audio & review settings with v1 backward compatibility', () {
      final legacy = QuranReaderSettings.fromJson({
        'lastPage': 42,
        'lastSurah': 2,
        'isTajweed': true,
      });
      expect(legacy.lastPage, 42);
      expect(legacy.reciterId, 'alafasy');
      expect(legacy.reviewMode, QuranReviewMode.off);
      expect(legacy.playWordOnTap, isTrue);
      expect(legacy.autoTurnPage, isTrue);

      final custom = legacy.copyWith(
        reciterId: 'husary_muallim',
        playbackSpeed: 1.25,
        ayahRepeatCount: 3,
        rangeRepeatCount: 5,
        repeatScope: QuranRepeatScope.currentPage,
        reviewMode: QuranReviewMode.revealWithAudio,
        playWordOnTap: false,
      );
      final restored = QuranReaderSettings.fromJson(custom.toJson());
      expect(restored.reciterId, 'husary_muallim');
      expect(restored.playbackSpeed, 1.25);
      expect(restored.ayahRepeatCount, 3);
      expect(restored.rangeRepeatCount, 5);
      expect(restored.repeatScope, QuranRepeatScope.currentPage);
      expect(restored.reviewMode, QuranReviewMode.revealWithAudio);
      expect(restored.playWordOnTap, isFalse);
    });
  });

  group('QuranWordTokenHelper & QuranAyahRange', () {
    test('aligns QCF and Tajweed word tokens accurately including Hizb rub ۞ verses', () {
      // Al-Fatihah 1:1 -> 4 spoken words
      final fatihahQcf =
          QuranWordTokenHelper.getRenderedWordChunks(1, 1, isTajweed: false);
      final fatihahTajweed =
          QuranWordTokenHelper.getRenderedWordChunks(1, 1, isTajweed: true);
      expect(fatihahQcf.length, 4);
      expect(fatihahTajweed.length, 4);

      // Readable word resolved from QCF glyph index 0 is human-readable Arabic, not PUA
      final firstReadable = QuranWordTokenHelper.readableWordAt(
        1,
        1,
        0,
        isTajweed: false,
      );
      expect(firstReadable.contains('بِسۡمِ') || firstReadable.contains('بسم'), isTrue);

      // Al-Baqarah 2:26 starts with `۞ إِنَّ ٱللَّهَ...` in Tajweed mode
      expect(
        QuranWordTokenHelper.toSpokenWordPosition1Based(
          2,
          26,
          0,
          isTajweed: true,
        ),
        isNull, // `۞` ornament is non-spoken
      );
      expect(
        QuranWordTokenHelper.toSpokenWordPosition1Based(
          2,
          26,
          1,
          isTajweed: true,
        ),
        1, // `إِنَّ` is spoken word #1
      );
      expect(
        QuranWordTokenHelper.toSpokenWordPosition1Based(
          2,
          26,
          0,
          isTajweed: false,
        ),
        1, // In QCF mode `` is token 0 -> spoken word #1
      );
    });

    test('expands multi-surah page 604 range accurately', () {
      final range604 = QuranAyahRange.forPage(604);
      final ayahs = range604.expandAyahs();
      // Surah Al-Ikhlas (4) + Al-Falaq (5) + An-Nas (6) = 15 verses
      expect(ayahs.length, 15);
      expect(ayahs.first, (112, 1));
      expect(ayahs.last, (114, 6));
      expect(range604.contains(113, 3), isTrue);
      expect(range604.contains(111, 5), isFalse);
    });
  });

  group('QuranReviewController', () {
    test('masks unrevealed page verses and reveals progressively with reciter', () {
      final review = QuranReviewController();
      const settings = QuranReaderSettings(
        lastPage: 1,
        lastSurah: 1,
        reviewMode: QuranReviewMode.revealWithAudio,
      );

      // Initially 0 of 7 ayahs on page 1 (Al-Fatihah) are revealed
      expect(review.pageProgress(1), (revealed: 0, total: 7));

      final initialMasks = review.buildWordHighlights(
        settings: settings,
        paper: MushafPaperTheme.parchment,
        currentPage: 1,
        currentSurah: 1,
      );
      expect(
        initialMasks.any(
          (h) =>
              h.surah == 1 &&
              h.verseNumber == 1 &&
              h.textColor == Colors.transparent,
        ),
        isTrue,
      );

      // Reciter begins reciting 1:1 -> 1:1 is revealed while 1:2..7 remain masked!
      review.revealAyah(1, 1);
      expect(review.pageProgress(1), (revealed: 1, total: 7));

      final afterFirstReveal = review.buildWordHighlights(
        settings: settings,
        paper: MushafPaperTheme.parchment,
        currentPage: 1,
        currentSurah: 1,
      );
      expect(
        afterFirstReveal.any((h) => h.surah == 1 && h.verseNumber == 1),
        isFalse,
      );
      expect(
        afterFirstReveal.any(
          (h) =>
              h.surah == 1 &&
              h.verseNumber == 2 &&
              h.textColor == Colors.transparent,
        ),
        isTrue,
      );

      // Peek all unmasks temporarily without losing state
      review.togglePeekAll();
      expect(review.isPeekAllActive, isTrue);
      expect(review.pageProgress(1), (revealed: 7, total: 7));
      review.togglePeekAll();
      expect(review.pageProgress(1), (revealed: 1, total: 7));

      // Reset page hides everything again
      review.resetPage(1);
      expect(review.pageProgress(1), (revealed: 0, total: 7));
    });
  });

  group('QuranRecitationMatcher', () {
    test('evaluates word-by-word recitation and detects word/ayah-start mistakes', () {
      final page1Norm = [
        QuranRecitationMatcher.tokenize('بسم الله الرحمن الرحيم'),
        QuranRecitationMatcher.tokenize('الحمد لله رب العالمين'),
      ];
      final page1Read = [
        ['بِسۡمِ', 'ٱللَّهِ', 'ٱلرَّحۡمَٰنِ', 'ٱلرَّحِيمِ'],
        ['ٱلۡحَمۡدُ', 'لِلَّهِ', 'رَبِّ', 'ٱلۡعَٰلَمِينَ'],
      ];

      // 1. Word 0 matches -> reveals only word 1 (not entire ayah!)
      final step1 = QuranRecitationMatcher.evaluateWord(
        spokenWord: 'بسم',
        pageNormalizedAyahWords: page1Norm,
        pageReadableAyahWords: page1Read,
        cursorAyahIdx: 0,
        cursorWordIdx: 0,
      );
      expect(step1, isA<RecitationWordMatched>());
      final m1 = step1! as RecitationWordMatched;
      expect(m1.ayahIdx, 0);
      expect(m1.newWordIdx, 1);
      expect(m1.ayahCompleted, isFalse);

      // 2. Wrong word in middle of ayah -> flags word mistake with expected word
      final wrongWord = QuranRecitationMatcher.evaluateWord(
        spokenWord: 'العزيز',
        pageNormalizedAyahWords: page1Norm,
        pageReadableAyahWords: page1Read,
        cursorAyahIdx: 0,
        cursorWordIdx: 2,
      );
      expect(wrongWord, isA<RecitationMistakeDetected>());
      final errWord = wrongWord! as RecitationMistakeDetected;
      expect(errWord.isAyahStartError, isFalse);
      expect(errWord.expectedText, 'ٱلرَّحۡمَٰنِ');

      // 3. Wrong start at beginning of ayah 2 -> flags ayah-start error with preview
      final wrongStart = QuranRecitationMatcher.evaluateWord(
        spokenWord: 'مالك',
        pageNormalizedAyahWords: page1Norm,
        pageReadableAyahWords: page1Read,
        cursorAyahIdx: 1,
        cursorWordIdx: 0,
      );
      expect(wrongStart, isA<RecitationMistakeDetected>());
      final errStart = wrongStart! as RecitationMistakeDetected;
      expect(errStart.isAyahStartError, isTrue);
      expect(errStart.expectedText, 'ٱلۡحَمۡدُ لِلَّهِ رَبِّ');
    });
  });

  group('MushafReaderScreen Audio & Review UI integration', () {
    testWidgets('renders Audio & Review dock chips and activates Review Mode banner', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MushafReaderScreen(initialPage: 1),
        ),
      );

      await _pumpUntilFound(tester, find.text('التلاوة'));
      expect(find.text('التلاوة'), findsOneWidget);
      expect(find.text('المراجعة'), findsOneWidget);

      // Open Review Mode sheet
      await tester.tap(find.text('المراجعة'));
      await tester.pumpAndSettle();

      expect(find.text('وضع المراجعة وتثبيت الحفظ'), findsOneWidget);
      expect(find.text('تظهر مع القارئ (استماع)'), findsOneWidget);

      // Activate "تظهر مع القارئ (استماع)"
      await tester.tap(find.text('تظهر مع القارئ (استماع)'));
      await tester.pumpAndSettle();

      // Legacy top banner was removed in favor of unified bottom MushafReviewDock
      expect(find.textContaining('مراجعة مع القارئ'), findsOneWidget);
      expect(find.textContaining('كُشفت ٠ من ٧ آيات'), findsOneWidget);
    });
  });

  group('Reverse-Engineered Quran Extras', () {
    test('persists interAyahPauseSeconds, autoScrollSpeed, and warm theme', () {
      const s = QuranReaderSettings(
        paperTheme: MushafPaperTheme.warm,
        interAyahPauseSeconds: 6,
        autoScrollSpeed: 3,
      );
      final restored = QuranReaderSettings.fromJson(s.toJson());
      expect(restored.paperTheme, MushafPaperTheme.warm);
      expect(restored.paperTheme.paperColor, const Color(0xFFFFF5E1));
      expect(restored.interAyahPauseSeconds, 6);
      expect(restored.autoScrollSpeed, 3);
    });

    test('QuranMutashabihatService finds matching verses across offline Mushaf', () {
      final matches = QuranMutashabihatService.findSimilarAyahs(2, 5);
      expect(matches, isNotEmpty);
      expect(matches.any((m) => m.surah == 31 && m.ayah == 5), isTrue);
    });

    test('QuranCopyAccumulator appends unique ayahs and clears cleanly', () {
      final acc = QuranCopyAccumulator.instance;
      acc.clear();
      acc.appendAyah(1, 1);
      acc.appendAyah(1, 2);
      acc.appendAyah(1, 1);
      expect(acc.count, 2);
      acc.clear();
      expect(acc.isEmpty, isTrue);
    });

    test('QuranTajweedErrorExplainer diagnoses harakat and shadda mistakes', () {
      final diag = QuranTajweedErrorExplainer.explain(
        QuranRecitationMistake(
          surah: 1,
          ayah: 2,
          wordIndex: 0,
          expectedText: 'ٱلۡحَمۡدُ',
          spokenText: 'الحمد',
          errorTitle: 'اختلاف حركة الضبط',
          isPronunciationError: true,
        ),
      );
      expect(diag.title, contains('حركة'));
      expect(diag.correctionTip, isNotEmpty);
    });

    test('QuranStorageService records page mastery and computes accuracy pct', () async {
      final mastery = await QuranStorageService.recordPageMasterySession(
        pageNumber: 2,
        revealedAyahs: 5,
        totalAyahs: 5,
        mistakesCount: 1,
      );
      expect(mastery.pageNumber, 2);
      expect(mastery.lastAccuracyPct, 93);
      expect(mastery.bestAccuracyPct, 93);
      expect(mastery.attemptsCount, 1);
    });
  });
}
