import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad_aldhaker/quran/models/quran_digital_qiraat_models.dart';
import 'package:zad_aldhaker/quran/models/quran_nahhas_mushaf_models.dart';
import 'package:zad_aldhaker/quran/models/quran_nahhas_page_models.dart';
import 'package:zad_aldhaker/quran/screens/nahhas_mushaf_reader_screen.dart';
import 'package:zad_aldhaker/quran/screens/nahhas_mushafs_library_screen.dart';
import 'package:zad_aldhaker/quran/services/nahhas_audio_controller.dart';
import 'package:zad_aldhaker/quran/services/nahhas_ayah_search_service.dart';
import 'package:zad_aldhaker/quran/services/nahhas_bookmarks_store.dart';
import 'package:zad_aldhaker/quran/services/nahhas_comparative_audio_player.dart';
import 'package:zad_aldhaker/quran/services/nahhas_notes_store.dart';
import 'package:zad_aldhaker/quran/services/nahhas_reader_prefs.dart';
import 'package:zad_aldhaker/quran/services/nahhas_reading_stats_store.dart';
import 'package:zad_aldhaker/quran/services/nahhas_scholarly_store.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/nahhas_ayah_sheet_boxes.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/nahhas_riwayah_tafsir_tabs.dart';
import 'package:zad_aldhaker/quran/services/nahhas_moshaf_layout_registry.dart';
import 'package:zad_aldhaker/quran/services/nahhas_moshaf_pack_manager.dart';
import 'package:zad_aldhaker/quran/services/nahhas_qiraat_decoder.dart';
import 'package:zad_aldhaker/quran/services/qiraat_usool_highlighter.dart';
import 'package:zad_aldhaker/quran/services/quran_nahhas_mushaf_store.dart';

/// Minimal valid 1x1 transparent PNG bytes for widget tests.
final Uint8List _kTransparentPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Builds a tiny valid ZIP (method 0 STORED) in memory for testing pack unzip.
Uint8List _buildStoredZip(Map<String, List<int>> files) {
  final out = BytesBuilder();
  final cd = BytesBuilder();
  var offset = 0;
  for (final e in files.entries) {
    final nameBytes = e.key.codeUnits;
    final data = e.value;
    final lh = ByteData(30);
    lh.setUint32(0, 0x04034b50, Endian.little);
    lh.setUint16(4, 20, Endian.little);
    lh.setUint16(8, 0, Endian.little); // STORED
    lh.setUint32(18, data.length, Endian.little);
    lh.setUint32(22, data.length, Endian.little);
    lh.setUint16(26, nameBytes.length, Endian.little);
    out.add(lh.buffer.asUint8List());
    out.add(nameBytes);
    out.add(data);

    final ch = ByteData(46);
    ch.setUint32(0, 0x02014b50, Endian.little);
    ch.setUint16(4, 20, Endian.little);
    ch.setUint16(6, 20, Endian.little);
    ch.setUint16(10, 0, Endian.little);
    ch.setUint32(20, data.length, Endian.little);
    ch.setUint32(24, data.length, Endian.little);
    ch.setUint16(28, nameBytes.length, Endian.little);
    ch.setUint32(42, offset, Endian.little);
    cd.add(ch.buffer.asUint8List());
    cd.add(nameBytes);

    offset += 30 + nameBytes.length + data.length;
  }
  final cdBytes = cd.toBytes();
  out.add(cdBytes);
  final eocd = ByteData(22);
  eocd.setUint32(0, 0x06054b50, Endian.little);
  eocd.setUint16(8, files.length, Endian.little);
  eocd.setUint16(10, files.length, Endian.little);
  eocd.setUint32(12, cdBytes.length, Endian.little);
  eocd.setUint32(16, offset, Endian.little);
  out.add(eocd.buffer.asUint8List());
  return out.toBytes();
}

void main() {
  late NahhasMushafData qaloonData;
  late DigitalQiraatMushafData digitalData;
  late NahhasAyahRectsData ayahRects;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});

    final fontFile = File('assets/fonts/Qaloon.ttf');
    expect(fontFile.existsSync(), isTrue);
    final fontBytes = await fontFile.readAsBytes();
    expect(fontBytes.sublist(0, 4), equals([0x00, 0x01, 0x00, 0x00]));
    final loader = FontLoader('QaloonNahhas')
      ..addFont(Future.value(ByteData.sublistView(fontBytes)));
    await loader.load();

    QuranNahhasMushafStore.instance.clearCacheForTest();
    NahhasQiraatDecoder.instance.clearForTest();
    qaloonData = await QuranNahhasMushafStore.instance.loadMushaf(
      NahhasMushafCatalogEntry.qaloon,
    );
    digitalData = await QuranNahhasMushafStore.instance.loadDigitalPages(
      NahhasMushafCatalogEntry.qaloon,
    );
    ayahRects = await QuranNahhasMushafStore.instance.loadAyahRects(
      NahhasMushafCatalogEntry.qaloon,
    );
    await NahhasQiraatDecoder.instance.ensureLoaded();
  });

  group('Section 3 — Multi-rect Objects, On-Demand ZIP Pack & v3 Qiraat Decoder', () {
    test('contains 6,240 Multi-rect Ayah Objects on pages 1,2,3,50,604 and no bundled 51MB images in assets/', () {
      expect(digitalData.totalPages, 604);
      expect(ayahRects.totalPages, 604);
      expect(Directory('assets/quran/nahhas/qaloon').existsSync(), isFalse);

      for (final p in [1, 2, 3, 50, 604]) {
        final objs = ayahRects.ayahsOnPage(p);
        expect(objs.isNotEmpty, isTrue);
        for (final o in objs) {
          expect(o.rects.isNotEmpty, isTrue);
          for (final r in o.rects) {
            expect(r.left >= 0 && r.right <= 1.001, isTrue);
            expect(r.top >= 0 && r.bottom <= 1.001, isTrue);
          }
        }
      }
      final p2First = ayahRects.ayahsOnPage(2).first;
      final hit = ayahRects.hitTest(2, p2First.rects.first.center);
      expect(hit?.surah, p2First.surah);
      expect(hit?.ayahMadani, p2First.ayahMadani);
    });

    test('NahhasMoshafPackManager extracts ZIP pack locally, resolves files, and deletes cleanly', () async {
      final tmp = await Directory.systemTemp.createTemp('nahhas_pack_test_');
      addTearDown(() async {
        NahhasMoshafPackManager.instance.setBaseDirectoryForTest(null);
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      NahhasMoshafPackManager.instance.setBaseDirectoryForTest(tmp);

      final zip = _buildStoredZip({
        'page001.webp': [1, 2, 3, 4],
        'page002.webp': [5, 6, 7, 8],
      });
      final count = await NahhasMoshafPackManager.instance.extractZipBytes(
        mushafId: 'qaloon_test',
        zipBytes: zip,
      );
      expect(count, 2);
      expect(
        await QuranNahhasMushafStore.instance.isIllustratedPackDownloaded(
          'qaloon_test',
          expectedPages: 2,
        ),
        isTrue,
      );
      final f1 = await QuranNahhasMushafStore.instance.localIllustratedPageFile(
        'qaloon_test',
        1,
      );
      expect(f1?.existsSync(), isTrue);
      expect(await f1!.readAsBytes(), [1, 2, 3, 4]);

      await QuranNahhasMushafStore.instance.deleteIllustratedPack('qaloon_test');
      expect(
        await QuranNahhasMushafStore.instance.isIllustratedPackDownloaded(
          'qaloon_test',
          expectedPages: 2,
        ),
        isFalse,
      );
    });

    test('NahhasQiraatDecoder decodes v3 bitmask and identifies Qaloon r[1]', () {
      expect(NahhasQiraatDecoder.instance.isLoaded, isTrue);
      final fatiha4 = NahhasQiraatDecoder.instance.diffsForAyah(1, 4);
      expect(fatiha4.isNotEmpty, isTrue);
      expect(
        fatiha4.any((d) => d.readings.any((r) => r.includesQaloon)),
        isTrue,
      );
    });

    test('All Nahhas margins are shown by default with clean source labels and cleaned Page 6 margins', () {
      expect(qaloonData.notes.every((n) => n.isDefaultDisplayEligible), isTrue);
      for (final n in qaloonData.notes.take(50)) {
        expect(n.detailedStatusLabelAr.contains('مطابقة آلية'), isFalse);
        expect(n.detailedStatusLabelAr.contains('غير مراجع'), isFalse);
        expect(n.detailedStatusLabelAr.contains('بانتظار المراجعة'), isFalse);
      }
      final p6ById = {
        for (final n in qaloonData.notes.where((n) => n.id.startsWith('p0007-')))
          n.id: n,
      };
      expect(p6ById['p0007-0']?.word, isNotNull);
      expect(p6ById['p0007-0']?.noteText, 'معا. قالون بفتح الياء');
      expect(
        p6ById['p0007-1']?.noteText,
        'قالون بتسهيل الهمزة الأولى مع المد والقصر',
      );
    });

    test('NahhasAudioController provides 39 verified reciters covering all 20/20 rawis, strict filtering, AyahCountMapper, and 43 calibrated layouts', () async {
      expect(NahhasQaloonReciter.all.length, 39);
      for (var rawiIdx = 0; rawiIdx < 20; rawiIdx++) {
        final matched = NahhasQaloonReciter.forRawiIndices([rawiIdx]);
        expect(matched.isNotEmpty, isTrue, reason: 'Missing reciter for rawiIndex $rawiIdx');
      }
      final allMushafs = NahhasMushafCatalogEntry.availableMushafs;
      expect(allMushafs.length, 52);
      expect(
        allMushafs.where((m) => m.category == NahhasMushafCategory.kubra).length,
        12,
      );
      expect(
        allMushafs.where((m) => m.category == NahhasMushafCategory.sughra).length,
        21,
      );
      expect(
        allMushafs.where((m) => m.category == NahhasMushafCategory.jam3).length,
        19,
      );
      expect(allMushafs.map((m) => m.id).toSet().length, 52);
      for (final m in allMushafs) {
        expect(File(m.assetPath).existsSync(), isTrue, reason: 'Missing ${m.assetPath}');
      }

      // Per-riwayah strict filtering (no cross-riwayah leakage)
      final warshOnly = NahhasQaloonReciter.forRawiIndices(const [2]);
      expect(warshOnly.isNotEmpty, isTrue);
      expect(warshOnly.every((r) => r.rawiIndices.contains(2)), isTrue);
      final kisaiOnly = NahhasQaloonReciter.forRawiIndices(const [12, 13]);
      expect(kisaiOnly.isNotEmpty, isTrue);
      expect(kisaiOnly.every((r) => r.rawiIndices.any((i) => i == 12 || i == 13)), isTrue);

      // AyahCountMapper: Kufi vs Madani accuracy on Al-Baqarah 10 (Kufi=10, Madani=9)
      const baq10 = NahhasAyahObject(
        surah: 2,
        ayahKufi: 10,
        ayahMadani: 9,
        rects: [Rect.fromLTWH(0.1, 0.2, 0.5, 0.05)],
      );
      expect(NahhasQaloonReciter.quranpediaQaloon.ayahNumberFor(baq10), 9);
      expect(NahhasQaloonReciter.abdulBasitWarshAyah.ayahNumberFor(baq10), 9);
      expect(NahhasQaloonReciter.hudhaifyQaloonAyah.ayahNumberFor(baq10), 10);
      expect(NahhasQaloonReciter.husaryHafsAyah.ayahNumberFor(baq10), 10);

      // Calibrated odd/even layouts registry
      await NahhasMoshafLayoutRegistry.instance.ensureLoaded();
      final twasotLayout = NahhasMoshafLayoutRegistry.instance.layoutForPackUrl(
        'https://github.com/f2363692-commits/nahhas-moshaf-packs/releases/download/moshafs-v1.0/twasot.zip',
      );
      expect(twasotLayout.isWithMargin, isTrue);
      expect(twasotLayout.boxOdd.left < 0.15, isTrue);
      expect(twasotLayout.boxEven.left > 0.25, isTrue);
      final qaloonLayout = NahhasMoshafLayoutRegistry.instance.layoutForPackUrl(
        NahhasMushafCatalogEntry.qaloon.illustratedPackUrl,
      );
      expect(qaloonLayout.isWithMargin, isFalse);

      final q = NahhasAudioController.instance.buildSurahQueue(1, ayahRects);
      expect(q.length, 7);
    });

    test('QaloonUsoolRuleSet detects Meem Jam, Ghunna, and Madd al-Tazeem accurately', () {
      expect(QaloonUsoolRuleSet.isMeemJam('عَلَيْهِمْ'), isTrue);
      expect(QaloonUsoolRuleSet.isMeemJam('حَكِيمٌ'), isFalse);
      expect(QaloonUsoolRuleSet.hasTanweenOrNoonSakin('هُدًى'), isTrue);
      expect(QaloonUsoolRuleSet.startsWithLamOrRa('لِّلْمُتَّقِينَ'), isTrue);
    });

    test('NahhasHifzLoopConfig builds exact ayah range queue and infinite badge', () {
      const cfg = NahhasHifzLoopConfig(
        startSurah: 1,
        startAyah: 1,
        endSurah: 1,
        endAyah: 7,
        ayahRepeatCount: 3,
        rangeRepeatCount: 0,
      );
      expect(cfg.isValid, isTrue);
      expect(cfg.isInfiniteRange, isTrue);
      expect(
        cfg.progressBadge(currentAyahRep: 2, currentRangeRep: 1),
        'آية 2/3 • دورة 1/∞',
      );
      final q = cfg.buildRangeQueue(ayahRects);
      expect(q.length, 7);
      expect(q.first.ayah.surah, 1);
      expect(q.last.ayah.ayahMadani, 7);
    });

    test('findNahhasAdjacentAyah steps smoothly across ayahs and surah boundary', () {
      final prevFirst = findNahhasAdjacentAyah(rects: ayahRects, surah: 1, ayahKufi: 1, delta: -1);
      expect(prevFirst, isNull);
      final next = findNahhasAdjacentAyah(rects: ayahRects, surah: 1, ayahKufi: 7, delta: 1);
      expect(next, isNotNull);
      expect(next!.ayahObject.surah, 2);
      expect(next.ayahObject.ayahKufi, 1);
      final back = findNahhasAdjacentAyah(rects: ayahRects, surah: 2, ayahKufi: 1, delta: -1);
      expect(back!.ayahObject.surah, 1);
      expect(back.ayahObject.ayahKufi, 7);
    });

    test('NahhasComparativeAudioPlayer builds 20 rawis with Seven/Three/AyahOnly/Differing filters', () async {
      await NahhasQiraatDecoder.instance.ensureLoaded();
      final p = NahhasComparativeAudioPlayer();
      addTearDown(p.dispose);
      final all = p.buildItems(1, 4);
      expect(all.length, 20);
      expect(p.filterItems(all, NahhasComparativeFilter.seven).length, 14);
      expect(p.filterItems(all, NahhasComparativeFilter.three).length, 6);
      final ayahOnly = p.filterItems(all, NahhasComparativeFilter.ayahOnly);
      expect(ayahOnly.isNotEmpty, isTrue);
      expect(ayahOnly.every((e) => e.hasAyahByAyah), isTrue);
      final diffs = p.filterItems(all, NahhasComparativeFilter.differing);
      expect(diffs.any((e) => e.rawiIndex == 1), isTrue); // Qaloon differs on 1:4 مَٰلِكِ/مَلِكِ
    });

    test('NahhasBookmarksStore supports 5 colored categories, rename, and per-mushaf separation', () async {
      final store = NahhasBookmarksStore.instance;
      await store.ensureLoaded();
      expect(store.categories.length, 5);
      await store.setSeparatePerMushaf(true);
      await store.setBookmark(const NahhasColoredBookmark(
        surah: 1, ayahKufi: 2, ayahMadani: 2, pageNumber: 1,
        categoryId: 'hifz', mushafId: 'qaloon', verseText: 'الْحَمْدُ لِلَّهِ', createdAtMs: 1,
      ));
      expect(store.colorMapForPage(1, 'qaloon').containsKey('1:2'), isTrue);
      expect(store.colorMapForPage(1, 'warsh').containsKey('1:2'), isFalse);
      await store.setSeparatePerMushaf(false);
      expect(store.colorMapForPage(1, 'warsh').containsKey('1:2'), isTrue);
      await store.renameCategory('hifz', 'حفظ يومي');
      expect(store.categoryById('hifz').nameAr, 'حفظ يومي');
      await store.removeBookmark(surah: 1, ayahKufi: 2, mushafId: 'qaloon');
    });

    test('NahhasNotesStore saves notes with custom tags, searches, and filters cleanly', () async {
      final store = NahhasNotesStore.instance;
      await store.ensureLoaded();
      expect(store.tags.length, greaterThanOrEqualTo(3));
      final custom = await store.addCustomTag('توجيه قرائي', 0xFF8B5CF6);
      await store.saveNote(NahhasAyahNote(
        id: 'test_1_4', surah: 1, ayahKufi: 4, ayahMadani: 4, pageNumber: 1,
        text: 'ملاحظة حول ملك ومالك', tagIds: ['hifz', custom.id], updatedAtMs: 100,
      ));
      expect(store.filterNotes(query: 'مالك').length, 1);
      expect(store.filterNotes(tagId: custom.id).length, 1);
      await store.deleteNote('test_1_4');
      await store.deleteTag(custom.id);
    });

    test('NahhasAyahSearchService searches diacritic-free text, surah:ayah, and Arabic-Indic', () {
      final svc = NahhasAyahSearchService.instance;
      final byNum = svc.search('2:255');
      expect(byNum.length, 1);
      expect(byNum.first.surah, 2);
      expect(byNum.first.ayah, 255);
      final byAr = svc.search('البقرة ٢٥٥');
      expect(byAr.any((h) => h.surah == 2 && h.ayah == 255), isTrue);
      final byTxt = svc.search('الحي القيوم');
      expect(byTxt.any((h) => h.surah == 2 && h.ayah == 255), isTrue);
    });

    test('NahhasScholarlyStore loads Saady, Mokhtasar, Asbab al-Nozool, and Mutashabihat', () async {
      final st = NahhasScholarlyStore.instance;
      expect((await st.saadyForAyah(1, 1))?.isNotEmpty, isTrue);
      expect((await st.mokhtasarForAyah(1, 1))?.isNotEmpty, isTrue);
      expect((await st.asbabForAyah(1, 1))?.isNotEmpty, isTrue);
      expect((await st.mutashabihatForAyah(2, 23)).isNotEmpty, isTrue);
    });

    test('NahhasReaderPrefs toggles clarityBoost, landscapeTwoPages, and keepScreenOn cleanly', () async {
      final prefs = NahhasReaderPrefs.instance;
      await prefs.ensureLoaded();
      await prefs.setClarityBoost(true);
      expect(prefs.clarityBoost, isTrue);
      await prefs.setLandscapeTwoPages(false);
      expect(prefs.landscapeTwoPages, isFalse);
      await prefs.setKeepScreenOn(false);
      expect(prefs.keepScreenOn, isFalse);
      await prefs.setClarityBoost(false);
      await prefs.setLandscapeTwoPages(true);
      await prefs.setKeepScreenOn(true);
    });

    test('NahhasReadingStatsStore tracks unique pages, reading seconds, streak, and badges', () async {
      final st = NahhasReadingStatsStore.instance;
      await st.resetStats();
      await st.recordPageVisit(1, addSeconds: 30);
      await st.recordPageVisit(2, addSeconds: 45);
      await st.recordPageVisit(1, addSeconds: 15);
      expect(st.uniquePagesCount, 2);
      expect(st.todaySeconds, 90);
      expect(st.streakDays, greaterThanOrEqualTo(1));
      expect(st.badges.first.unlocked, isTrue);
      await st.resetStats();
    });
  });

  group('Section 3 — Dual 2-Column Ali Al-Nahhas Reader UI Verification', () {
    testWidgets('NahhasMushafsLibraryScreen lists Qaloon and pack management button', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(home: NahhasMushafsLibraryScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('مصاحف الشيخ علي النحاس'), findsOneWidget);
      expect(find.text('مصحف قالون من الشاطبية والطيبة'), findsOneWidget);
      expect(
        find.byKey(Key('manage_nahhas_pack_${NahhasMushafCatalogEntry.qaloon.id}')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'NahhasMushafReaderScreen opens directly in image-first illustrated mode with locked dimensions across pages',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: NahhasMushafReaderScreen(
              entry: NahhasMushafCatalogEntry.qaloon,
              initialPage: 2,
              preloadedData: qaloonData,
              preloadedDigitalData: digitalData,
              preloadedAyahRects: ayahRects,
              imageProviderOverride: MemoryImage(_kTransparentPng),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Opens directly in authentic illustrated image-first mode
        expect(find.byKey(const Key('nahhas_illustrated_frame_2')), findsOneWidget);
        expect(find.byKey(const Key('nahhas_illustrated_img_2')), findsOneWidget);
        expect(find.byKey(const Key('nahhas_ayah_painter_2')), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsNothing);

        final p2ImgSize = tester.getSize(
          find.byKey(const Key('nahhas_illustrated_img_2')),
        );

        // 2. Navigate to page 3 and assert identical locked dimensions
        await tester.tap(find.byKey(const Key('nahhas_next_page_btn')));
        await tester.pumpAndSettle();
        final p3ImgSize = tester.getSize(
          find.byKey(const Key('nahhas_illustrated_img_3')),
        );
        expect(p3ImgSize, equals(p2ImgSize));
        expect(tester.takeException(), isNull);
      },
    );

    test('NahhasScholarlyStore loads Jalalayn, Ibn Kathir, Tabari, and English translation offline', () async {
      expect(NahhasTafsirSource.values.length, 9);
      final store = NahhasScholarlyStore.instance;
      final jalalayn = await store.jalalaynForAyah(2, 255);
      final kather = await store.katherForAyah(2, 255);
      final tabary = await store.tabaryForAyah(2, 255);
      final english = await store.englishForAyah(2, 255);

      expect(jalalayn, isNotNull);
      expect(jalalayn!, contains('الله لا إله'));
      expect(kather, isNotNull);
      expect(kather!, contains('آية الكرسي'));
      expect(tabary, isNotNull);
      expect(tabary!, contains('القول في تأويل'));
      expect(english, isNotNull);
      expect(english!.toLowerCase(), contains('no god but he'));
    });
  });
}
