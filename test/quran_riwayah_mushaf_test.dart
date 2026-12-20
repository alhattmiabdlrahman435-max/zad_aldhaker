import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/models/quran_riwayah_mushaf_models.dart';
import 'package:zad_aldhaker/quran/services/quran_riwayah_mushaf_store.dart';
import 'package:zad_aldhaker/quran/services/quran_riwayah_svg_store.dart';
import 'package:zad_aldhaker/quran/widgets/reader/mushaf_riwayah_reader_canvas.dart';
import 'package:zad_aldhaker/quran/widgets/reader/mushaf_riwayah_text_widgets.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_riwayah_picker_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    QuranRiwayahMushafStore.instance.resetForTest();
  });

  test('Catalog contains all 7 approved Riwayat with exact ayah counts & fonts', () {
    expect(kSupportedRiwayahMushafs.length, 7);
    final byId = {for (final m in kSupportedRiwayahMushafs) m.mushafId: m};

    expect(byId[4]!.expectedAyahCount, 6214); // ورش
    expect(byId[4]!.isPrintedPageMatched, isTrue);
    expect(byId[7]!.expectedAyahCount, 6214); // قالون
    expect(byId[7]!.isPrintedPageMatched, isTrue);
    expect(byId[9]!.expectedAyahCount, 6236); // شعبة
    expect(byId[9]!.isPrintedPageMatched, isTrue);
    expect(byId[6]!.expectedAyahCount, 6218); // الدوري
    expect(byId[6]!.isPrintedPageMatched, isTrue);
    expect(byId[10]!.expectedAyahCount, 6218); // السوسي
    expect(byId[10]!.isPrintedPageMatched, isFalse);
    expect(byId[5]!.expectedAyahCount, 6220); // البزي
    expect(byId[5]!.isPrintedPageMatched, isFalse);
    expect(byId[8]!.expectedAyahCount, 6221); // قنبل
    expect(byId[8]!.isPrintedPageMatched, isFalse);
    expect(byId[8]!.fontExtension, '.otf');

    final families = kSupportedRiwayahMushafs.map((m) => m.fontFamily).toSet();
    expect(families.length, 7);
  });

  test('isValidFontHeader accepts TTF/OTF and rejects HTML/WOFF2 garbage', () {
    expect(
      QuranRiwayahMushafStore.isValidFontHeader(
        [0x00, 0x01, 0x00, 0x00, 1, 2, 3, 4, 5, 6, 7, 8],
      ),
      isTrue,
    );
    expect(
      QuranRiwayahMushafStore.isValidFontHeader(
        [0x4F, 0x54, 0x54, 0x4F, 1, 2, 3, 4, 5, 6, 7, 8],
      ),
      isTrue,
    );
    expect(
      QuranRiwayahMushafStore.isValidFontHeader(utf8.encode('<html>404</html>')),
      isFalse,
    );
    expect(
      QuranRiwayahMushafStore.isValidFontHeader(utf8.encode('wOF2xxxxxxxx')),
      isFalse,
    );
  });

  test('parseMushafDump preserves distinct Riwayah verse numbering, Hafs mapping & audio URLs', () {
    final sample = {
      'data': {
        'id': 4,
        'surahs': [
          {
            'id': 1,
            'ayahs': [
              {
                'number': 1,
                'page_number': 1,
                'juz': 1,
                'hizb': 1,
                'text': 'ࡴ۬لْحَمْدُ لِلهِ رَبِّ ࡴ۬لْعَٰلَمِينَ',
                'marker': 'ﰀ',
                'number_in_hafs': [1, 2],
              },
              {
                'number': 3,
                'page_number': 1,
                'juz': 1,
                'hizb': 1,
                'text': 'مَلِكِ يَوْمِ ࡴ۬لدِّينِ',
                'marker': 'ﰂ',
                'number_in_hafs': [4],
              },
            ],
          },
        ],
      },
    };
    final gz = gzip.encode(utf8.encode(jsonEncode(sample)));
    final parsed = QuranRiwayahMushafStore.parseMushafDump((
      mushafId: 4,
      gzBytes: gz,
    ));

    expect(parsed.surahCount, 1);
    expect(parsed.totalAyahs, 2);
    final first = parsed.bySurah[1]!.first;
    expect(first.number, 1);
    expect(first.hafsAyahNumbers, [1, 2]);
    expect(first.primaryHafsAyah, 1);

    final maliki = parsed.bySurah[1]![1];
    expect(maliki.number, 3);
    expect(maliki.primaryHafsAyah, 4);
    expect(
      maliki.audioUrl(riwayahMushafById(4)!.audioBaseUrl),
      'https://files.quranpedia.net/recitations/261/001003.mp3',
    );
  });

  test('All 7 downloaded official Quranpedia dumps verify 114 surahs, 604 pages, exact ayah counts', () {
    final scratchDir = Directory(
      r'C:\Users\ASUS\.gemini\antigravity\brain\28593f5f-cd7e-4a79-9f90-3829ce95cd10\scratch\phase4\mushafs',
    );
    if (!scratchDir.existsSync()) return;

    for (final meta in kSupportedRiwayahMushafs) {
      final f = File('${scratchDir.path}${Platform.pathSeparator}mushafs-${meta.mushafId}.json.gz');
      expect(f.existsSync(), isTrue, reason: 'Missing dump for ${meta.titleAr}');
      final parsed = QuranRiwayahMushafStore.parseMushafDump((
        mushafId: meta.mushafId,
        gzBytes: f.readAsBytesSync(),
      ));
      expect(
        QuranRiwayahMushafStore.verifyIntegrity(parsed, meta),
        isTrue,
        reason: 'Integrity failed for ${meta.titleAr}',
      );
      expect(parsed.surahCount, 114);
      expect(parsed.pageCount, 604);
      expect(parsed.totalAyahs, meta.expectedAyahCount);
    }
  });

  testWidgets('MushafRiwayahReaderCanvas renders Riwayah text, non-printed layout notice, Hafs return, and linked Tafsir/Irab', (tester) async {
    final sousi = riwayahMushafById(10)!;
    final sampleAyah = const RiwayahAyah(
      surah: 1,
      number: 3,
      pageNumber: 1,
      juz: 1,
      hizb: 1,
      text: 'مَّلِكِ يَوۡمِ ࡵ۬لدِّينِ',
      marker: 'ﰂ',
      hafsAyahNumbers: [4],
    );
    QuranRiwayahMushafStore.instance.loadForTest(
      RiwayahMushafData(
        mushafId: sousi.mushafId,
        byPage: {1: [sampleAyah]},
        bySurah: {1: [sampleAyah]},
        totalAyahs: 1,
        surahCount: 1,
        pageCount: 1,
      ),
    );

    bool returnedHafs = false;
    int? openedSurah;
    int? openedHafsAyah;
    int? openedTab;
    final pgCtrl = PageController();
    addTearDown(pgCtrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MushafRiwayahReaderCanvas(
            meta: sousi,
            settings: const QuranReaderSettings(),
            currentPage: 1,
            currentSurah: 1,
            pageController: pgCtrl,
            onPageChanged: (_) {},
            onOpenQuickJump: () {},
            onOpenRiwayahPicker: () {},
            onReturnToHafs: () => returnedHafs = true,
            onOpenAyahSheet: (s, a, {int initialTab = 0}) {
              openedSurah = s;
              openedHafsAyah = a;
              openedTab = initialTab;
            },
            onJumpToLocation: ({int? page, int? surah, int? ayah}) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('السوسي عن أبي عمرو'), findsOneWidget);
    expect(find.textContaining('لا يطابق أسطر المطبوع'), findsOneWidget);
    expect(find.text('حفص'), findsOneWidget);

    await tester.tap(find.text('حفص'));
    await tester.pump();
    expect(returnedHafs, isTrue);

    // Page 1 is centered now, so tapping the center of the rendered Text.rich hits the ayah text
    final ayahFinder = find.textContaining('مَّلِكِ يَوۡمِ');
    await tester.tap(ayahFinder);
    await tester.pumpAndSettle();
    expect(find.textContaining('استماع (السوسي)'), findsOneWidget);
    expect(find.textContaining('تقابل في حفص'), findsOneWidget);

    await tester.tap(find.text('التفسير'));
    await tester.pump();
    expect(openedSurah, 1);
    expect(openedHafsAyah, 4);
    expect(openedTab, 0);

    await tester.tap(find.text('الإعراب'));
    await tester.pump();
    expect(openedHafsAyah, 4);
    expect(openedTab, 2);
  });

  testWidgets('Riwayah picker sheet lists Hafs and all 7 Riwayat', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showMushafRiwayahPickerSheet(context),
              child: const Text('Open Picker'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();

    expect(find.textContaining('حفص عن عاصم'), findsOneWidget);
    for (final m in kSupportedRiwayahMushafs) {
      await tester.scrollUntilVisible(
        find.text(m.titleAr),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text(m.titleAr), findsOneWidget);
    }
  });

  test('bindWaqfMarks binds spaces before waqf signs without altering text', () {
    const raw = 'إِنَّ ࡰ۬للَّهَ ۖ عَلِيمٌ ۛ حَكِيمٌ';
    final bound = RiwayahAyahRunText.bindWaqfMarks(raw);
    expect(bound, 'إِنَّ ࡰ۬للَّهَ\u00A0ۖ عَلِيمٌ\u00A0ۛ حَكِيمٌ');
    expect(bound.replaceAll('\u00A0', ' '), raw);
  });

  test('findAyah resolves exact number_in_hafs across all 7 Riwayat dumps', () {
    final scratchDir = Directory(
      r'C:\Users\ASUS\.gemini\antigravity\brain\28593f5f-cd7e-4a79-9f90-3829ce95cd10\scratch\phase4\mushafs',
    );
    if (!scratchDir.existsSync()) return;

    for (final meta in kSupportedRiwayahMushafs) {
      final f = File('${scratchDir.path}${Platform.pathSeparator}mushafs-${meta.mushafId}.json.gz');
      final parsed = QuranRiwayahMushafStore.parseMushafDump((
        mushafId: meta.mushafId,
        gzBytes: f.readAsBytesSync(),
      ));
      QuranRiwayahMushafStore.instance.loadForTest(parsed);
      // Hafs 2:255 (Ayat Al-Kursi), 18:1, 112:1 must resolve cleanly in every Riwayah
      final kursi = QuranRiwayahMushafStore.instance.findAyah(2, 255, matchHafsNumber: true);
      expect(kursi, isNotNull, reason: '${meta.titleAr} missing 2:255');
      expect(kursi!.hafsAyahNumbers, contains(255));
      expect(kursi.pageNumber, 42);

      final kahf1 = QuranRiwayahMushafStore.instance.findAyah(18, 1, matchHafsNumber: true);
      expect(kahf1, isNotNull, reason: '${meta.titleAr} missing 18:1');
      final ikhlas1 = QuranRiwayahMushafStore.instance.findAyah(112, 1, matchHafsNumber: true);
      expect(ikhlas1, isNotNull, reason: '${meta.titleAr} missing 112:1');
    }
  });

  testWidgets('jumpTargetSurah & jumpTargetAyah highlight corresponding Riwayah ayah on arrival', (tester) async {
    final warsh = riwayahMushafById(4)!;
    const ay1 = RiwayahAyah(
      surah: 2,
      number: 1,
      pageNumber: 2,
      juz: 1,
      hizb: 1,
      text: 'أَلَٓمِّٓ࣌ ذَٰلِكَ ࡰ۬لْكِتَٰبُ',
      marker: '',
      hafsAyahNumbers: [1, 2],
    );
    const ay254 = RiwayahAyah(
      surah: 2,
      number: 254,
      pageNumber: 42,
      juz: 3,
      hizb: 5,
      text: 'ࡰ۬للَّهُ لَآ إِلَٰهَ إِلَّا هُوَ',
      marker: '',
      hafsAyahNumbers: [255],
    );
    QuranRiwayahMushafStore.instance.loadForTest(
      const RiwayahMushafData(
        mushafId: 4,
        byPage: {2: [ay1], 42: [ay254]},
        bySurah: {2: [ay1, ay254]},
        totalAyahs: 2,
        surahCount: 1,
        pageCount: 2,
      ),
    );
    QuranRiwayahSvgStore.instance.putForTest(
      warsh.mushafId,
      QuranRiwayahSvgStore.parseSvgPageData(
        42,
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-6 0 345 550"><path class="ayahPolygon" ayah="254" surah="2" d="M 8 2 L 339 2 L 339 40 L 8 40 Z"/></svg>',
      ),
    );
    final pgCtrl = PageController();
    addTearDown(pgCtrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MushafRiwayahReaderCanvas(
            meta: warsh,
            settings: const QuranReaderSettings(),
            currentPage: 42,
            currentSurah: 2,
            jumpTargetSurah: 2,
            jumpTargetAyah: 255, // Hafs Ayat Al-Kursi -> resolves Warsh 254!
            pageController: pgCtrl,
            onPageChanged: (_) {},
            onOpenQuickJump: () {},
            onOpenRiwayahPicker: () {},
            onReturnToHafs: () {},
            onOpenAyahSheet: (_, _, {int initialTab = 0}) {},
            onJumpToLocation: ({int? page, int? surah, int? ayah}) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('آية ٢٥٤ (ورش)'), findsOneWidget);
    expect(find.textContaining('تقابل في حفص: آية ٢٥٥'), findsOneWidget);
  });
}
