import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_device_compass/flutter_device_compass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show MushafEdition, QuranPageView, QuranSurahListView;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/data/morning_adhkar.dart';
import 'package:zad_aldhaker/data/post_prayer_adhkar.dart';
import 'package:zad_aldhaker/data/sleep_adhkar.dart';
import 'package:zad_aldhaker/data/tasbeeh_adhkar.dart';
import 'package:zad_aldhaker/models/prayer_tracker_models.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/models/quran_surah_metadata.dart';
import 'package:zad_aldhaker/quran/screens/mushaf_reader_screen.dart';
import 'package:zad_aldhaker/quran/screens/quran_hub_screen.dart';
import 'package:zad_aldhaker/quran/services/quran_storage_service.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_service.dart';
import 'package:zad_aldhaker/quran/widgets/sanaa_mushaf_chrome.dart';
import 'package:zad_aldhaker/ramadan/models/ramadan_models.dart';
import 'package:zad_aldhaker/ramadan/screens/ramadan_imsakiyah_screen.dart';
import 'package:zad_aldhaker/ramadan/services/prayer_calculator.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';
import 'package:zad_aldhaker/screens/prayer_monitor_screen.dart';
import 'package:zad_aldhaker/screens/progress_screen.dart';
import 'package:zad_aldhaker/screens/qibla_compass_screen.dart';
import 'package:zad_aldhaker/screens/zekr_details_screen.dart';
import 'package:zad_aldhaker/services/prayer_report_service.dart';
import 'package:zad_aldhaker/services/prayer_tracker_service.dart';
import 'package:zad_aldhaker/services/qibla_compass_service.dart';
import 'package:zad_aldhaker/theme/app_theme.dart';
import 'package:zad_aldhaker/utils/hijri_utils.dart';
import 'package:zad_aldhaker/widgets/ios_glass_tab_bar.dart';
import 'package:zad_aldhaker/widgets/prayer_monitor_section.dart';
import 'package:zad_aldhaker/widgets/qibla_compass_widget.dart';

Widget _wrapRtlApp(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: child,
    ),
  );
}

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

  group('QiblaCompassService math', () {
    test('shortestAngleDelta wraps cleanly around 0/360 north boundary', () {
      expect(QiblaCompassService.shortestAngleDelta(325, 325), 0);
      expect(QiblaCompassService.shortestAngleDelta(2, 358), 4);
      expect(QiblaCompassService.shortestAngleDelta(358, 2), -4);
      expect(QiblaCompassService.shortestAngleDelta(180, 0), 180);
    });

    test('smoothCompassAngle preserves continuous angle across 358->2 wraparound', () {
      final first = QiblaCompassService.smoothCompassAngle(null, 358);
      expect(first, 358);
      final wrapped = QiblaCompassService.smoothCompassAngle(first, 2);
      expect(wrapped, 362);
      final back = QiblaCompassService.smoothCompassAngle(wrapped, 357);
      expect(back, 357);
    });

    test('cardinalDirectionAr returns accurate Arabic bearings', () {
      expect(QiblaCompassService.cardinalDirectionAr(0), 'الشمال');
      expect(QiblaCompassService.cardinalDirectionAr(90), 'الشرق');
      expect(QiblaCompassService.cardinalDirectionAr(325), 'الشمال الغربي');
    });

    test('smoothCircularHeading blends across 355 and 5 near 0/360 without 180 flip', () {
      final s1 = QiblaCompassService.smoothCircularHeading(
        prevSin: null,
        prevCos: null,
        rawHeadingDeg: 355,
      );
      final s2 = QiblaCompassService.smoothCircularHeading(
        prevSin: s1.sinVal,
        prevCos: s1.cosVal,
        rawHeadingDeg: 5,
        alpha: 0.5,
      );
      // Average of 355 and 5 is near 0/360, never near 180.
      final deltaFromNorth =
          QiblaCompassService.shortestAngleDelta(0, s2.headingDeg).abs();
      expect(deltaFromNorth, lessThan(3.0));
    });
  });

  group('LiveQiblaCompassWidget & QiblaCompassScreen', () {
    testWidgets('shows live alignment feedback and rotation hints from stream', (
      tester,
    ) async {
      final controller = StreamController<CompassEvent>();
      addTearDown(controller.close);

      const lat = 15.3694;
      const lng = 44.1910;
      final qiblaBearing = PrayerCalculator.calculateQiblaBearing(lat, lng);

      await tester.pumpWidget(
        _wrapRtlApp(
          Scaffold(
            body: SingleChildScrollView(
              child: LiveQiblaCompassWidget(
                latitude: lat,
                longitude: lng,
                locationLabel: 'صنعاء',
                hapticsEnabled: false,
                hasSensorsOverride: () async => true,
                compassStreamOverride: controller.stream,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      controller.add(CompassEvent.fromList([qiblaBearing, 0.0, 5.0]));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('أنت متجه نحو القبلة تماماً'), findsOneWidget);

      controller.add(CompassEvent.fromList([qiblaBearing - 30, 0.0, 5.0]));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('أدر الهاتف لليمين'), findsOneWidget);

      controller.add(CompassEvent.fromList([qiblaBearing + 25, 0.0, 5.0]));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('أدر الهاتف لليسار'), findsOneWidget);
    });

    testWidgets('falls back gracefully when device has no compass sensor', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapRtlApp(
          Scaffold(
            body: SingleChildScrollView(
              child: LiveQiblaCompassWidget(
                latitude: 15.3694,
                longitude: 44.1910,
                locationLabel: 'صنعاء',
                hapticsEnabled: false,
                hasSensorsOverride: () async => false,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('مستشعر البوصلة غير متوفر'),
        findsOneWidget,
      );
    });

    testWidgets('QiblaCompassScreen renders city picker, GPS button, and prayer times', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
      });

      await tester.pumpWidget(_wrapRtlApp(const QiblaCompassScreen()));
      await _pumpUntilFound(tester, find.text('المواقيت والقبلة'));

      expect(find.text('المواقيت والقبلة'), findsOneWidget);
      expect(find.text('موقعي (GPS)'), findsOneWidget);
      expect(find.text('صنعاء'), findsOneWidget);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -480));
      await tester.pump();

      expect(find.text('الفجر'), findsOneWidget);
      expect(find.text('العشاء'), findsOneWidget);
    });

    testWidgets('Monthly schedule opened with initialCurrentMonth displays current Hijri month', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
      });

      final currentMonthName = HijriDate.fromGregorian(DateTime.now()).monthName;

      await tester.pumpWidget(
        _wrapRtlApp(const RamadanImsakiyahScreen(initialCurrentMonth: true)),
      );
      await _pumpUntilFound(
        tester,
        find.text('مواقيت $currentMonthName'),
      );

      expect(find.text('مواقيت $currentMonthName'), findsOneWidget);
      expect(find.text('إمساكية رمضان'), findsNothing);
    });

    testWidgets('IosLiquidGlassTabBar handles small positive bottom safe-area padding safely', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.only(bottom: 3)),
            child: Scaffold(
              bottomNavigationBar: IosLiquidGlassTabBar(
                currentIndex: 0,
                onTap: (_) {},
                items: const [
                  IosTabItem(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home,
                    label: 'الرئيسية',
                  ),
                  IosTabItem(
                    icon: Icons.book_outlined,
                    activeIcon: Icons.book,
                    label: 'القرآن',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('QuranTafsirService & QuranStorageService', () {
    test('provides offline Tafsir Al-Muyassar, translation, and Sajda lookup', () {
      final fatihaTafsir = QuranTafsirService.getTafsirAlMuyassar(1, 1);
      expect(fatihaTafsir, isNotNull);
      expect(fatihaTafsir!.isNotEmpty, isTrue);

      final kursiTafsir = QuranTafsirService.getTafsirAlMuyassar(2, 255);
      expect(kursiTafsir, isNotNull);
      expect(kursiTafsir!, contains('الله'));

      final en = QuranTafsirService.getEnglishTranslation(1, 1);
      expect(en, isNotNull);
      expect(en!, contains('Allāh'));

      expect(QuranTafsirService.isSajda(96, 19), isTrue);
      expect(QuranTafsirService.isSajda(1, 1), isFalse);
    });

    test('loads bundled Saadi, Tadabbur wa Amal, Asbab al-Nuzul, and Hadiths offline', () async {
      final b230 = await QuranTafsirService.getScholarlyBundle(2, 30);
      expect(b230.tafsirSaadi, isNotNull);
      expect(b230.tafsirSaadi!, contains('آدم'));
      expect(b230.tafsirMuyassar, isNotNull);
      expect(b230.tadabbur, isNotNull);
      expect(b230.tadabbur!.stops, isNotEmpty);
      expect(b230.tadabbur!.directives, isNotEmpty);
      expect(b230.tadabbur!.actions, isNotEmpty);
      expect(b230.tadabbur!.wordMeanings, isNotEmpty);
      expect(
        b230.tadabbur!.stops.any((s) => s.contains('وقفة الزائر')),
        isFalse,
      );
      expect(b230.hadiths, isNotEmpty);

      final b289 = await QuranTafsirService.getScholarlyBundle(2, 89);
      expect(b289.asbabAlNuzul, isNotEmpty);

      final b2286 = await QuranTafsirService.getScholarlyBundle(2, 286);
      expect(b2286.tafsirSaadi, isNotNull);
      expect(b2286.hadiths, isNotEmpty);
    });

    test('persists QuranReaderSettings and bookmarks reliably', () async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      RamadanDatabase.setInstanceForTest(db);

      const initial = QuranReaderSettings(
        lastPage: 293,
        lastSurah: 18,
        lastAyah: 10,
        readingMode: QuranReadingMode.surahList,
        paperTheme: MushafPaperTheme.sageGreen,
        isTajweed: true,
        edition: MushafEdition.edition1985,
        listFontSize: 28.0,
        showTranslationInSheet: true,
      );

      await QuranStorageService.saveSettings(initial);
      final loaded = await QuranStorageService.loadSettings();
      expect(loaded.lastPage, 293);
      expect(loaded.lastSurah, 18);
      expect(loaded.readingMode, QuranReadingMode.surahList);
      expect(loaded.paperTheme, MushafPaperTheme.sageGreen);
      expect(loaded.isTajweed, isTrue);
      expect(loaded.edition, MushafEdition.edition1985);
      expect(loaded.listFontSize, 28.0);
      expect(loaded.showTranslationInSheet, isTrue);

      final bm = QuranBookmark(
        surahNumber: 2,
        ayahNumber: 255,
        pageNumber: 42,
        surahNameAr: 'البقرة',
        excerpt: 'آية الكرسي',
        createdAt: DateTime(2026, 12, 2),
      );
      final afterAdd = await QuranStorageService.toggleBookmark(bm);
      expect(afterAdd.length, 1);
      expect(afterAdd.first.key, '2:255');

      final afterRemove = await QuranStorageService.toggleBookmark(bm);
      expect(afterRemove, isEmpty);

      // Reset to default mushafPage mode so shared :memory: SQLite remains clean.
      await QuranStorageService.saveSettings(const QuranReaderSettings());
    });
  });

  group('QuranHubScreen & MushafReaderScreen', () {
    testWidgets('QuranHubScreen renders 114 surahs, 30 juz, and offline search', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
      });

      await tester.pumpWidget(_wrapRtlApp(const QuranHubScreen()));
      await _pumpUntilFound(tester, find.text('فتح المصحف الكامل'));

      expect(find.text('فتح المصحف الكامل'), findsOneWidget);
      expect(find.text('سورة الفاتحة'), findsOneWidget);

      await tester.ensureVisible(find.byType(TextField).first);
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'الرحمن');
      await tester.pump();
      expect(find.text('سورة الرحمن'), findsOneWidget);

      await tester.ensureVisible(find.text('الأجزاء'));
      await tester.pump();
      await tester.tap(find.text('الأجزاء'));
      await tester.pump();
      expect(find.text('الجزء ١'), findsOneWidget);

      await tester.ensureVisible(find.text('البحث'));
      await tester.pump();
      await tester.tap(find.text('البحث'));
      await tester.pump();
      await tester.ensureVisible(find.byType(TextField).last);
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, 'الحي القيوم');
      await tester.pump();
      expect(find.textContaining('البقرة'), findsWidgets);
    });

    testWidgets('MushafReaderScreen renders Mushaf page, ayah highlight pill, and list mode', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
      });

      await tester.pumpWidget(
        _wrapRtlApp(
          const MushafReaderScreen(
            initialPage: 42,
            highlightSurah: 2,
            highlightAyah: 255,
          ),
        ),
      );
      await _pumpUntilFound(tester, find.textContaining('ص ٤٢'));

      expect(find.textContaining('ص ٤٢'), findsWidgets);
      expect(find.textContaining('سورة البقرة • آية ٢٥٥'), findsOneWidget);
      expect(find.text('التفسير'), findsOneWidget);
      expect(find.text('التجويد'), findsOneWidget);
      expect(find.text('غريب ومتشابهات'), findsOneWidget);
      expect(find.text('نسخ'), findsOneWidget);
      expect(find.text('تشغيل'), findsOneWidget);

      await tester.tap(find.text('الأدوات'));
      await tester.pumpAndSettle();
      expect(find.text('أدوات المصحف'), findsOneWidget);
      await tester.tap(find.text('إعدادات المصحف الكاملة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('قائمة السور'));
      await _pumpUntilFound(tester, find.text('السورة التالية'));
      expect(find.text('السورة التالية'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
    });

    testWidgets('MushafReaderScreen preserves bundled QCF fonts and Arabic Surah header', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
        await QuranStorageService.saveSettings(const QuranReaderSettings());
      });

      await tester.pumpWidget(
        _wrapRtlApp(const MushafReaderScreen(initialPage: 1)),
      );
      await _pumpUntilFound(tester, find.byType(QuranPageView));

      expect(find.text('سورة الفاتحة'), findsWidgets);
      expect(find.text('1'), findsNothing);

      final pageView = tester.widget<QuranPageView>(find.byType(QuranPageView));
      expect(pageView.ayahStyle?.fontFamily, 'packages/qcf_quran_lite/hafs');

      await tester.tap(find.text('الأدوات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التجويد الملون'));
      await tester.pump();
      final tajweedPageView =
          tester.widget<QuranPageView>(find.byType(QuranPageView));
      expect(
        tajweedPageView.ayahStyle?.fontFamily,
        'packages/qcf_quran_lite/uthmanic_hafs',
      );

      await tester.tap(find.text('إعدادات المصحف الكاملة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('قائمة السور'));
      await _pumpUntilFound(tester, find.byType(QuranSurahListView));
      final listView =
          tester.widget<QuranSurahListView>(find.byType(QuranSurahListView));
      expect(
        listView.ayahStyle?.fontFamily,
        'packages/qcf_quran_lite/uthmanic_hafs',
      );

      await tester.runAsync(
        () => QuranStorageService.saveSettings(const QuranReaderSettings()),
      );
    });

    testWidgets('Ayah scholarly sheet shows Saadi, Tadabbur wa Amal, Asbab, and Hadiths', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
        await QuranStorageService.saveSettings(const QuranReaderSettings());
        await QuranTafsirService.ensureLoaded();
      });

      await tester.pumpWidget(
        _wrapRtlApp(
          const MushafReaderScreen(
            initialPage: 6,
            highlightSurah: 2,
            highlightAyah: 30,
          ),
        ),
      );
      await _pumpUntilFound(tester, find.text('التفسير'));

      await tester.tap(find.text('التفسير'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final sheetList = find.byType(ListView).last;
      await tester.drag(sheetList, const Offset(0, -280));
      await tester.pump();
      expect(find.text('تفسير السعدي'), findsOneWidget);

      await tester.tap(find.text('تدبر وعمل'));
      await tester.pump();
      await tester.drag(sheetList, const Offset(0, -280));
      await tester.pump();
      expect(find.text('الوقفات التدبرية'), findsOneWidget);

      await tester.tap(find.textContaining('النزول والحديث'));
      await tester.pump();
      await tester.drag(sheetList, const Offset(0, -280));
      await tester.pump();
      expect(find.text('سبب النزول'), findsOneWidget);
      expect(find.text('أحاديث نبوية مرتبطة بالآية'), findsOneWidget);
    });

    test('QuranSurahMetadata verifies Surah names, Makki/Madani places, and ayah units', () {
      expect(QuranSurahMetadata.nameAr(14), 'إبراهيم');
      expect(QuranSurahMetadata.nameAr(34), 'سبإ');
      expect(QuranSurahMetadata.nameAr(72), 'الجن');
      expect(QuranSurahMetadata.nameAr(76), 'الإنسان');
      expect(QuranSurahMetadata.nameAr(78), 'النبإ');
      expect(QuranSurahMetadata.nameAr(82), 'الانفطار');
      expect(QuranSurahMetadata.nameAr(84), 'الانشقاق');

      expect(QuranSurahMetadata.isMakkah(72), isTrue);
      expect(QuranSurahMetadata.revelationLabel(72), 'مكية');
      expect(QuranSurahMetadata.isMakkah(59), isFalse);
      expect(QuranSurahMetadata.revelationLabel(59), 'مدنية');

      expect(QuranSurahMetadata.ayahUnit(7), 'آيات');
      expect(QuranSurahMetadata.ayahUnit(28), 'آية');
      expect(QuranSurahMetadata.ayahUnit(286), 'آية');
    });

    testWidgets('showTajweedGuideSheet lists both اللام الشمسية والقمرية with their letters', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapRtlApp(
          Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showTajweedGuideSheet(ctx),
                child: const Text('افتح الدليل'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('افتح الدليل'));
      await tester.pumpAndSettle();

      final list = find.byType(ListView);
      await tester.dragUntilVisible(
        find.text('اللام الشمسية والقمرية'),
        list,
        const Offset(0, -350),
      );
      await tester.pump();

      expect(find.text('اللام الشمسية والقمرية'), findsOneWidget);
      expect(find.textContaining('اللام القمرية'), findsOneWidget);
      expect(find.textContaining('ابغِ حجَّك وخفْ عقيمَه'), findsOneWidget);
    });

    test('Adhkar collections use verified orthography, grammar, and Hadith wording', () {
      final morningShirk = morningAdhkar.firstWhere((z) => z.id == 18);
      expect(
        morningShirk.text,
        'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ أَنْ أُشْرِكَ بِكَ شَيْئًا أَعْلَمُهُ، وَأَسْتَغْفِرُكَ لِمَا لَا أَعْلَمُهُ.',
      );

      final sleepSide = sleepAdhkar.firstWhere((z) => z.id == 1);
      expect(sleepSide.text, contains('إِنْ أَمْسَكْتَ نَفْسِي'));
      expect(sleepSide.text, isNot(contains('فَإِن')));

      final sleepMuawwidhat = sleepAdhkar.firstWhere((z) => z.id == 11);
      expect(sleepMuawwidhat.text, contains('ويقرأ فيهما'));
      expect(sleepMuawwidhat.text, contains('رأسه ووجهه'));
      expect(sleepMuawwidhat.text, isNot(contains('والقراءة فيهما')));

      final tasbeehTahlil = tasbeehAdhkar.firstWhere((z) => z.id == 6);
      expect(tasbeehTahlil.text, contains('عَلَى كُلِّ شَيْءٍ قَدِيرٌ'));
      expect(tasbeehTahlil.text, contains('من قالها في يوم مئة مرة'));

      final tasbeehSalawat = tasbeehAdhkar.firstWhere((z) => z.id == 9);
      expect(tasbeehSalawat.text, contains('اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ'));
      expect(tasbeehSalawat.text, contains('[رواه مسلم والنسائي] (بأي عدد)'));

      final tasbeehJawame = tasbeehAdhkar.firstWhere((z) => z.id == 14);
      expect(tasbeehJawame.text, contains('جمعت لك خير الدنيا والآخرة'));

      final postPrayerMuawwidhat = postPrayerAdhkar.firstWhere((z) => z.id == 6);
      expect(postPrayerMuawwidhat.text, contains('وَلَمْ يَكُن'));
      expect(postPrayerMuawwidhat.text, isNot(contains('وَمَمْ')));
    });

    testWidgets('ZekrDetailsScreen displays prominent counter medallion and remaining badge', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        _wrapRtlApp(
          ZekrDetailsScreen(
            fullAdhkarList: tasbeehAdhkar,
            initialIndex: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('من 100'), findsOneWidget);
      expect(find.text('انقر على البطاقة للعد'), findsOneWidget);
      expect(find.text('المتبقي 100'), findsOneWidget);
      expect(find.byIcon(Icons.touch_app_rounded), findsOneWidget);

      await tester.tap(find.text('انقر على البطاقة للعد'));
      await tester.pump();

      expect(find.text('1'), findsWidgets);
      expect(find.text('المتبقي 99'), findsOneWidget);
    });

    test('PrayerTrackerService computes 12 Rawatib, rewards, and late-prayer diagnostics', () async {
      SharedPreferences.setMockInitialValues({});
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      RamadanDatabase.setInstanceForTest(db);

      final today = DateTime(2026, 12, 5);
      final todayIso = PrayerTrackerService.dateToIso(today);
      final yesterdayIso = PrayerTrackerService.dateToIso(
        today.subtract(const Duration(days: 1)),
      );
      final twoDaysAgoIso = PrayerTrackerService.dateToIso(
        today.subtract(const Duration(days: 2)),
      );

      // Day 1 (two days ago): Fajr late, Dhuhr onTime
      await PrayerTrackerService.setPrayerStatus(
        dateIso: twoDaysAgoIso,
        prayer: PrayerId.fajr,
        status: PrayerStatus.late,
        nowOverride: today,
      );
      await PrayerTrackerService.setPrayerStatus(
        dateIso: twoDaysAgoIso,
        prayer: PrayerId.dhuhr,
        status: PrayerStatus.onTime,
        nowOverride: today,
      );

      // Day 2 (yesterday): Fajr late, Asr late
      await PrayerTrackerService.setPrayerStatus(
        dateIso: yesterdayIso,
        prayer: PrayerId.fajr,
        status: PrayerStatus.late,
        nowOverride: today,
      );
      await PrayerTrackerService.setPrayerStatus(
        dateIso: yesterdayIso,
        prayer: PrayerId.asr,
        status: PrayerStatus.late,
        nowOverride: today,
      );

      // Day 3 (today): all 5 prayers onTime + all 12 Rawatib + Duha & Witr
      final fullToday = DailyPrayerRecord(
        dateIso: todayIso,
        statuses: {
          for (final p in PrayerId.values) p: PrayerStatus.onTime,
        },
        sunnahBeforeDone: {
          PrayerId.fajr: true,
          PrayerId.dhuhr: true,
        },
        sunnahAfterDone: {
          PrayerId.dhuhr: true,
          PrayerId.maghrib: true,
          PrayerId.isha: true,
        },
        duhaDone: true,
        witrDone: true,
      );

      final fb = await PrayerTrackerService.saveRecordWithFeedback(
        fullToday,
        nowOverride: today,
      );

      expect(fullToday.rawatibRakaatDone, 12);
      expect(fullToday.isBaitFilJannahComplete, isTrue);
      expect(fullToday.isAllFiveOnTime, isTrue);
      expect(fb.isPositiveMilestone, isTrue);

      final a = fb.analytics;
      expect(a.daysWithLateOrMissed, 2);
      expect(a.mostDelayedPrayer, PrayerId.fajr);
      expect(a.perPrayer[PrayerId.fajr]!.lateCount, 2);
      expect(a.lateDays.map((d) => d.dateIso), containsAll([yesterdayIso, twoDaysAgoIso]));
      expect(a.badges.firstWhere((b) => b.id == 'on_time_day').unlocked, isTrue);
      expect(a.badges.firstWhere((b) => b.id == 'bait_fil_jannah').unlocked, isTrue);
      expect(a.currentOnTimeStreak, 1);
    });

    test('PrayerTimeWindow Fiqh boundaries & tapSinglePrayerAction enforce single time-locked control', () async {
      SharedPreferences.setMockInitialValues({});
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      await db.deleteAllRamadanData();
      RamadanDatabase.setInstanceForTest(db);

      const settings = RamadanSettings();
      const dateIso = '2026-12-05';
      final dayDate = DateTime(2026, 12, 5);
      final dayTimes = PrayerCalculator.calculateForDate(dayDate, settings);
      final nextTimes = PrayerCalculator.calculateForDate(
        dayDate.add(const Duration(days: 1)),
        settings,
      );
      final windows = PrayerTrackerService.computeWindowsForDate(dateIso, settings);

      expect(windows[PrayerId.fajr]!.start, dayTimes.fajr);
      expect(windows[PrayerId.fajr]!.end, dayTimes.sunrise);
      expect(windows[PrayerId.dhuhr]!.start, dayTimes.dhuhr);
      expect(windows[PrayerId.dhuhr]!.end, dayTimes.asr);
      expect(windows[PrayerId.asr]!.start, dayTimes.asr);
      expect(windows[PrayerId.asr]!.end, dayTimes.maghrib);
      expect(windows[PrayerId.maghrib]!.start, dayTimes.maghrib);
      expect(windows[PrayerId.maghrib]!.end, dayTimes.isha);
      // Isha ends at Islamic midnight (halfway maghrib -> next fajr), well before next Fajr
      expect(windows[PrayerId.isha]!.start, dayTimes.isha);
      expect(windows[PrayerId.isha]!.end.isAfter(dayTimes.isha), isTrue);
      expect(windows[PrayerId.isha]!.end.isBefore(nextTimes.fajr), isTrue);

      // 1) Before Adhan -> strictly locked (remains none)
      final beforeFajr = await PrayerTrackerService.tapSinglePrayerAction(
        dateIso: dateIso,
        prayer: PrayerId.fajr,
        settings: settings,
        nowOverride: windows[PrayerId.fajr]!.start.subtract(const Duration(minutes: 5)),
      );
      expect(beforeFajr.record.statuses[PrayerId.fajr], PrayerStatus.none);
      expect(beforeFajr.pointsDelta, 0);

      // 2) Within Fajr choice window -> records onTime (+30)
      final fajrOnTime = await PrayerTrackerService.tapSinglePrayerAction(
        dateIso: dateIso,
        prayer: PrayerId.fajr,
        settings: settings,
        nowOverride: windows[PrayerId.fajr]!.start.add(const Duration(minutes: 10)),
      );
      expect(fajrOnTime.record.statuses[PrayerId.fajr], PrayerStatus.onTime);
      expect(fajrOnTime.pointsDelta, 30);

      // 3) Within delayed Asr window -> records late & auto-marks expired unlogged Dhuhr as missed
      final asrLate = await PrayerTrackerService.tapSinglePrayerAction(
        dateIso: dateIso,
        prayer: PrayerId.asr,
        settings: settings,
        nowOverride: windows[PrayerId.asr]!.onTimeEnd.add(const Duration(minutes: 10)),
      );
      expect(asrLate.record.statuses[PrayerId.asr], PrayerStatus.late);
      expect(asrLate.record.statuses[PrayerId.dhuhr], PrayerStatus.missed);
      expect(asrLate.record.statuses[PrayerId.maghrib], PrayerStatus.none);

      // 4) Re-enable Maghrib & Isha onTime -> unlocks & claims Daily Vault (+25 bonus)
      await PrayerTrackerService.tapSinglePrayerAction(
        dateIso: dateIso,
        prayer: PrayerId.maghrib,
        settings: settings,
        nowOverride: windows[PrayerId.maghrib]!.start.add(const Duration(minutes: 5)),
      );
      await PrayerTrackerService.tapSinglePrayerAction(
        dateIso: dateIso,
        prayer: PrayerId.isha,
        settings: settings,
        nowOverride: windows[PrayerId.isha]!.start.add(const Duration(minutes: 5)),
      );
      final vaultFb = await PrayerTrackerService.claimDailyVault(
        dateIso: dateIso,
        nowOverride: windows[PrayerId.isha]!.start.add(const Duration(minutes: 6)),
      );
      expect(vaultFb.record.vaultClaimed, isTrue);
      expect(vaultFb.pointsDelta, 25);
    });

    testWidgets('PrayerMonitorScreen enforces single time-locked button, logs Fajr + Rawatib, and ProgressScreen defaults to Adhkar', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        await db.deleteAllRamadanData();
        RamadanDatabase.setInstanceForTest(db);
      });

      const settings = RamadanSettings();
      const dateIso = '2026-12-05';
      final windows = PrayerTrackerService.computeWindowsForDate(dateIso, settings);
      final fajrOpenTime = windows[PrayerId.fajr]!.start.add(const Duration(minutes: 10));

      await tester.pumpWidget(
        _wrapRtlApp(PrayerMonitorScreen(nowOverride: fajrOpenTime)),
      );
      await _pumpUntilFound(tester, find.text('الصلوات الخمس والسنن الرواتب'));

      expect(find.text('مراقبة الصلاة والرواتب'), findsOneWidget);
      expect(find.text('الرواتب: 0/١٢ ركعة'), findsOneWidget);
      // Old 3-button choices are replaced by single time-aware button
      expect(find.text('في وقتها ✓'), findsNothing);
      expect(find.text('متأخرة ⏱'), findsNothing);
      expect(find.text('صلّيتُ الفجر الآن ✓ (+30 نقطة)'), findsOneWidget);
      expect(find.textContaining('يُفتح عند الأذان'), findsWidgets);

      await tester.ensureVisible(find.text('صلّيتُ الفجر الآن ✓ (+30 نقطة)'));
      await tester.pump();
      await tester.tap(find.text('صلّيتُ الفجر الآن ✓ (+30 نقطة)'));
      await _pumpUntilFound(tester, find.text('في وقتها: 1/٥'));
      expect(find.text('في وقتها: 1/٥'), findsOneWidget);
      expect(find.text('تمت الصلاة في وقتها ✓ (+30 نقطة)'), findsOneWidget);

      await tester.ensureVisible(find.text('سنة قبلية (ركعتان)').first);
      await tester.pump();
      await tester.tap(find.text('سنة قبلية (ركعتان)').first);
      await _pumpUntilFound(tester, find.text('الرواتب: 2/١٢ ركعة'));
      expect(find.text('الرواتب: 2/١٢ ركعة'), findsOneWidget);

      // Verify ProgressScreen opens directly on Adhkar & Tasbeeh and can switch to Prayer Reports
      await tester.pumpWidget(_wrapRtlApp(const ProgressScreen()));
      await _pumpUntilFound(tester, find.text('الالتزام المتتالي'));
      expect(find.text('تقدمي وإحصاءاتي'), findsOneWidget);
      await tester.tap(find.text('تقارير الصلاة والرواتب'));
      await _pumpUntilFound(tester, find.text('الصلوات الخمس والسنن الرواتب'));
      expect(find.text('معاينة وطباعة تقرير الالتزام'), findsOneWidget);
    });

    test('Saturday-to-Friday week order, Friday Jumuah rules, and printable reports', () async {
      SharedPreferences.setMockInitialValues({});
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      await db.deleteAllRamadanData();
      RamadanDatabase.setInstanceForTest(db);

      const fridayIso = '2026-12-04'; // Friday
      expect(PrayerId.isFridayIso(fridayIso), isTrue);
      expect(PrayerId.dhuhr.displayNameForDate(fridayIso), 'صلاة الجمعة');
      expect(PrayerId.dhuhr.fardRakaatForDate(fridayIso), 2);
      expect(PrayerId.dhuhr.afterLabelForDate(fridayIso), 'سنة الجمعة البعدية (٤ ركعات)');

      final fridayRec = DailyPrayerRecord(
        dateIso: fridayIso,
        statuses: {
          PrayerId.fajr: PrayerStatus.onTime,
          PrayerId.dhuhr: PrayerStatus.late,
          PrayerId.asr: PrayerStatus.onTime,
          PrayerId.maghrib: PrayerStatus.onTime,
          PrayerId.isha: PrayerStatus.onTime,
        },
        sunnahBeforeDone: {PrayerId.fajr: true},
        sunnahAfterDone: {
          PrayerId.dhuhr: true,
          PrayerId.maghrib: true,
          PrayerId.isha: true,
        },
      );
      expect(fridayRec.rawatibTargetRakaat, 10);
      expect(fridayRec.rawatibRakaatDone, 10);
      expect(fridayRec.isBaitFilJannahComplete, isTrue);

      await PrayerTrackerService.saveRecordWithFeedback(
        fridayRec,
        nowOverride: DateTime(2026, 12, 4),
      );
      final summary = await PrayerTrackerService.getAnalytics(
        windowDays: 7,
        nowOverride: DateTime(2026, 12, 4),
      );

      // Week must run strictly Saturday -> Friday
      expect(summary.recentRecords.length, 7);
      expect(DateTime.parse(summary.recentRecords.first.dateIso).weekday, DateTime.saturday);
      expect(DateTime.parse(summary.recentRecords.last.dateIso).weekday, DateTime.friday);

      final html = PrayerReportService.buildPrintableHtml(
        summary: summary,
        cityName: 'صنعاء',
        generatedAt: DateTime(2026, 12, 4),
      );
      expect(html, contains('التقرير الأسبوعي (٧ أيام)'));
      expect(html, contains('السبت'));
      expect(html, contains('الجمعة'));
      expect(html, contains('صلاة الجمعة'));

      final text = PrayerReportService.buildPlainTextReport(
        summary: summary,
        cityName: 'صنعاء',
        generatedAt: DateTime(2026, 12, 4),
      );
      expect(text, contains('جدول الأسبوع (السبت ← الجمعة)'));
      expect(text, contains('صلاة الجمعة'));

      // Verify 30-day & 90-day quarterly mastery analytics & trend buckets
      final quarterlySummary = await PrayerTrackerService.getAnalytics(
        windowDays: 90,
        nowOverride: DateTime(2026, 12, 4),
      );
      expect(quarterlySummary.periodTitleAr, 'التقرير الربع سنوي (٣ أشهر)');
      expect(quarterlySummary.weeklyTrendBuckets.length, 13);
      expect(quarterlySummary.windowRawatibFullDaysCount, 1);
      expect(quarterlySummary.windowRawatibRakaatTotal, 10);

      final quarterlyHtml = PrayerReportService.buildPrintableHtml(
        summary: quarterlySummary,
        cityName: 'صنعاء',
        generatedAt: DateTime(2026, 12, 4),
      );
      expect(quarterlyHtml, contains('التقرير الربع سنوي (٣ أشهر)'));
      expect(quarterlyHtml, contains('مسار التطوّر عبر الأسابيع'));
      expect(quarterlyHtml, contains('باني بيت في الجنة'));
    });

    testWidgets('PrayerMonitorScreen opens executive printable report sheet with 7d/30d/90d', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        await db.deleteAllRamadanData();
        RamadanDatabase.setInstanceForTest(db);
      });

      await tester.pumpWidget(
        _wrapRtlApp(
          const Scaffold(
            body: SingleChildScrollView(
              child: PrayerMonitorSection(
                mode: PrayerMonitorMode.reportsAndRewards,
              ),
            ),
          ),
        ),
      );
      await _pumpUntilFound(tester, find.text('معاينة وطباعة تقرير الالتزام'));

      expect(find.text('إحصائيات التأخير والمحافظة'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('خريطة الصلوات الخمس (من السبت إلى الجمعة)'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('خريطة الصلوات الخمس (من السبت إلى الجمعة)'), findsOneWidget);
      final expectedLabel =
          DateTime.now().weekday == DateTime.friday ? 'صلاة الجمعة' : 'الظهر';
      expect(find.text(expectedLabel), findsWidgets);
      expect(find.text('الظهر/الجمعة'), findsNothing);
      expect(find.text('شهري'), findsOneWidget);
      expect(find.text('٣'), findsWidgets);
      expect(find.text('أشهر'), findsOneWidget);
      expect(find.text('بيوت في الجنة'), findsOneWidget);

      await tester.ensureVisible(find.text('معاينة وطباعة تقرير الالتزام'));
      await tester.pump();
      await tester.tap(find.text('معاينة وطباعة تقرير الالتزام'));
      await tester.pumpAndSettle();

      expect(find.text('التقرير الاحترافي للطباعة'), findsOneWidget);
      expect(find.text('أسبوعي'), findsOneWidget);
      expect(find.text('شهري'), findsWidgets);
      expect(find.text('طباعة / مشاركة التقرير المصوّر'), findsOneWidget);
      expect(find.text('ملف طباعة A4 HTML'), findsOneWidget);
      expect(find.text('نسخ التقرير'), findsOneWidget);
    });
  });
}
