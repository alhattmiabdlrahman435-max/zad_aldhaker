import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/models/quran_tafsir_catalog.dart';
import 'package:zad_aldhaker/quran/models/quran_tafsir_pack_models.dart';
import 'package:zad_aldhaker/quran/services/quran_linguistic_store.dart';
import 'package:zad_aldhaker/quran/services/quran_syntax_tree_store.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_manager_service.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_pack_fetcher.dart';
import 'package:zad_aldhaker/quran/widgets/scholarly/ayah_irab_tab.dart';
import 'package:zad_aldhaker/quran/widgets/scholarly/classical_irab_books_section.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_sources_licenses_sheet.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  late RamadanDatabase db;
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('zad_phase_c_irab_');
    db = await RamadanDatabase.openInMemoryForTest(factory);
    RamadanDatabase.setInstanceForTest(db);
    QuranTafsirManagerService.instance.resetCacheForTest();
  });

  tearDown(() async {
    QuranTafsirManagerService.instance.resetCacheForTest();
    RamadanDatabase.setInstanceForTest(null);
    await db.rawDatabase.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Decoupling non-regression: EQTB tree preserves exact nodes, edges, and headWordPos with or without morphology', () async {
    final tree = QuranSyntaxTreeStore.instance;
    await tree.ensureLoaded();
    await QuranLinguisticStore.instance.ensureLoaded();

    for (final pair in const [(1, 1), (2, 255), (112, 1)]) {
      final enriched = await tree.getAyahSyntaxNodes(
        pair.$1,
        pair.$2,
        includeMorphologyEnrichment: true,
      );
      final standalone = await tree.getAyahSyntaxNodes(
        pair.$1,
        pair.$2,
        includeMorphologyEnrichment: false,
      );

      expect(enriched.isNotEmpty, isTrue);
      expect(standalone.length, enriched.length);
      for (int i = 0; i < enriched.length; i++) {
        expect(standalone[i].wordPos, enriched[i].wordPos);
        expect(standalone[i].edges.length, enriched[i].edges.length);
        expect(standalone[i].primaryHeadWordPos, enriched[i].primaryHeadWordPos);
        expect(
          standalone[i].dependentWordPositions,
          enriched[i].dependentWordPositions,
        );
        expect(standalone[i].wordText.trim().isNotEmpty, isTrue);
      }
    }
  });

  test('Catalog contains all 3 classical I\'rab books with zero duplicate packIds', () {
    final ids = kDefaultTafsirCatalog.map((e) => e.packId).toList();
    expect(ids.toSet().length, ids.length);
    for (final id in ClassicalIrabBooksSection.classicalIrabPackIds) {
      expect(ids, contains(id));
    }
  });

  testWidgets('AyahIrabTab shows 3 modes and ClassicalIrabBooksSection handles offline text, missing ayah, and collapsible cards', (tester) async {
    final mgr = QuranTafsirManagerService.instance;
    final ukbariFile = File('${tempDir.path}/tafsir_quranpedia-e3rab-309.json.gz');
    final nahhasFile = File('${tempDir.path}/tafsir_quranpedia-e3rab-318.json.gz');

    await tester.runAsync(() async {
      await QuranLinguisticStore.instance.ensureLoaded();
      await QuranSyntaxTreeStore.instance.ensureLoaded();
      await ukbariFile.writeAsBytes(
        gzip.encode(
          utf8.encode(
            jsonEncode({
              'map': {
                '2:2': 'إعراب العكبري للآية الثانية مع أوجه إعرابية متعددة.',
              },
            }),
          ),
        ),
      );
      await nahhasFile.writeAsBytes(
        gzip.encode(
          utf8.encode(
            jsonEncode({
              'map': {
                '1:1': 'شرح إعراب سورة أم القرآن للنحاس مع القراءات والعلل واختلاف النحويين.',
              },
            }),
          ),
        ),
      );
      await mgr.registerLocalPackFile(
        packId: 'quranpedia-e3rab-309',
        filePath: ukbariFile.path,
        sizeBytes: await ukbariFile.length(),
        preloadedMap: const {
          '2:2': 'إعراب العكبري للآية الثانية مع أوجه إعرابية متعددة.',
        },
      );
      await mgr.registerLocalPackFile(
        packId: 'quranpedia-e3rab-318',
        filePath: nahhasFile.path,
        sizeBytes: await nahhasFile.length(),
        preloadedMap: const {
          '1:1': 'شرح إعراب سورة أم القرآن للنحاس مع القراءات والعلل واختلاف النحويين.',
        },
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              child: AyahIrabTab(
                surah: 1,
                ayah: 1,
                isDark: false,
                primary: Colors.teal,
                onOpenFullAyahSheet: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('شجرة الإعراب التفاعلية'), findsOneWidget);
    expect(find.text('إعراب الكلمات التفصيلي'), findsOneWidget);
    expect(find.text('كتب الإعراب التراثية'), findsOneWidget);

    await tester.tap(find.text('كتب الإعراب التراثية'));
    await tester.pump();
    for (int i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }

    expect(find.textContaining('التبيان في إعراب القرآن'), findsOneWidget);
    expect(find.textContaining('الدر المصون'), findsOneWidget);
    expect(find.textContaining('إعراب القرآن (أبو جعفر النحاس)'), findsOneWidget);

    // Collapsed by default: body text not auto-rendered
    expect(find.textContaining('شرح إعراب سورة أم القرآن للنحاس'), findsNothing);

    // Expand Al-Nahhas -> shows exact offline text for 1:1
    await tester.tap(find.textContaining('إعراب القرآن (أبو جعفر النحاس)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('شرح إعراب سورة أم القرآن للنحاس'), findsOneWidget);

    // Expand Al-Ukbari on 1:1 (missing ayah) -> shows explicit missing notice
    await tester.tap(find.textContaining('التبيان في إعراب القرآن'));
    await tester.pumpAndSettle();
    expect(find.textContaining('لا يوجد نص لهذه الآية في الطبعة الأصلية'), findsOneWidget);
  });

  test('Quranpedia v2 parser converts Global Ayah IDs, deduplicates merged blocks, and validates integrity', () {
    final sampleDump = {
      'license': {'source': 'https://quranpedia.net', 'version': '2026-08-10'},
      'book': {'id': 318, 'name': 'إعراب القرآن'},
      'ayahs': [
        {
          'surah': 1,
          'ayah': 1,
          'content': [
            {'text': 'شرح إعراب البسملة<br />مستقل', 'ayahs': '1'}
          ],
        },
        {
          'surah': 2,
          'ayah': 35,
          'content': [
            {'text': 'إعراب مشترك للآيتين ٣٥ و٣٦ في النحاس.', 'ayahs': '42,43'}
          ],
        },
        {
          'surah': 2,
          'ayah': 36,
          'content': [
            {'text': 'إعراب مشترك للآيتين ٣٥ و٣٦ في النحاس.', 'ayahs': '42,43'}
          ],
        },
        {
          'surah': 114,
          'ayah': 1,
          'content': [
            {'text': 'إعراب سورة الناس.', 'ayahs': '6231'}
          ],
        },
      ],
    };
    final gz = gzip.encode(utf8.encode(jsonEncode(sampleDump)));
    final parsed = QuranTafsirPackFetcher.parseQuranpediaDumpBytes(gz);

    expect(parsed.isV2, isTrue);
    expect(parsed.coveredAyahCount, 4);
    expect(parsed.uniqueBlockCount, 3);

    final e1 = parsed.lookup(1, 1);
    expect(e1.status, TafsirEntryStatus.standalone);
    expect(e1.mergedRange, isNull);

    final e35 = parsed.lookup(2, 35);
    final e36 = parsed.lookup(2, 36);
    expect(e35.status, TafsirEntryStatus.merged);
    expect(e35.mergedRange, '35..36');
    expect(e36.status, TafsirEntryStatus.merged);
    expect(e36.mergedRange, '35..36');
    expect(e35.text, e36.text);

    final eMissing = parsed.lookup(2, 30);
    expect(eMissing.status, TafsirEntryStatus.notCovered);
    expect(eMissing.text, isNull);

    expect(
      QuranTafsirPackFetcher.verifyDecodedPackIntegrity(
        parsed,
        minCoveredAyahs: 4,
        minUniqueBlocks: 3,
      ),
      isTrue,
    );
    expect(
      QuranTafsirPackFetcher.verifyDecodedPackIntegrity(
        parsed,
        minCoveredAyahs: 4,
        minUniqueBlocks: 4,
      ),
      isFalse,
    );
    expect(
      () => QuranTafsirPackFetcher.parseQuranpediaDumpBytes([1, 2, 3, 4]),
      throwsA(anything),
    );
  });

  testWidgets('Merged ayah UI shows explicit range banner, long-text search, and v2 offline search', (tester) async {
    late File nahhasFile;
    late DecodedTafsirPackData v2Data;
    await tester.runAsync(() async {
      final mgr = QuranTafsirManagerService.instance;
      await mgr.ensureSeeded();
      final longMergedText =
          'إعراب مشترك للآيتين ٣٥ و٣٦ في سورة البقرة: ${'وهو مرفوع بالابتداء والخبر محذوف. ' * 25}';
      v2Data = DecodedTafsirPackData(
        format: 'quranpedia_v2',
        blocks: [longMergedText],
        refs: const {'2:35': 0, '2:36': 0},
        ranges: const {'2:35': '35..36', '2:36': '35..36'},
      );
      nahhasFile = File('${tempDir.path}/tafsir_quranpedia-e3rab-318_v2.json.gz');
      await nahhasFile.writeAsBytes(
        QuranTafsirPackFetcher.encodePackDataToGzip(v2Data),
      );
      await mgr.registerLocalPackFile(
        packId: 'quranpedia-e3rab-318',
        filePath: nahhasFile.path,
        sizeBytes: await nahhasFile.length(),
        preloadedData: v2Data,
        version: '2026-08-10',
      );
      final hits = await mgr.searchInstalledTafsirs('مرفوع بالابتداء');
      expect(
        hits.any((h) => h.packId == 'quranpedia-e3rab-318' && h.surah == 2 && h.ayah == 35),
        isTrue,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              child: AyahIrabTab(
                surah: 2,
                ayah: 35,
                isDark: false,
                primary: Colors.teal,
                onOpenFullAyahSheet: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('كتب الإعراب التراثية'));
    await tester.pump();
    for (int i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }

    expect(find.textContaining('نص مشترك للآيات (٣٥–٣٦)'), findsOneWidget);
    await tester.tap(find.textContaining('إعراب القرآن (أبو جعفر النحاس)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('تنبيه علمي: هذا النص مشترك ويشمل الآيات (٣٥–٣٦)'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Scientific Sources & Licenses sheet renders all verified attributions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showMushafSourcesLicensesSheet(ctx),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('المصادر العلمية والتراخيص'), findsOneWidget);
    expect(find.textContaining('Quranpedia', findRichText: true), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('https://corpus.quran.com'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('https://corpus.quran.com'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('https://github.com/NoorBayan/Quranic'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('https://github.com/NoorBayan/Quranic'), findsOneWidget);
  });
}
