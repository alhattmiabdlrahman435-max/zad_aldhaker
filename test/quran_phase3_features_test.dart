import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/models/quran_notes_models.dart';
import 'package:zad_aldhaker/quran/models/quran_tafsir_pack_models.dart';
import 'package:zad_aldhaker/quran/services/quran_linguistic_store.dart';
import 'package:zad_aldhaker/quran/services/quran_notes_store.dart';
import 'package:zad_aldhaker/quran/services/quran_syntax_tree_store.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_manager_service.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_service.dart';
import 'package:zad_aldhaker/quran/widgets/scholarly/ayah_irab_tab.dart';
import 'package:zad_aldhaker/quran/widgets/scholarly/dynamic_tafsir_packs_section.dart';
import 'package:zad_aldhaker/quran/widgets/scholarly/tafsir_text_formatter.dart';
import 'package:zad_aldhaker/quran/widgets/scholarly/unified_word_card_sheet.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  late RamadanDatabase db;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('zad_phase3_all_');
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

  test('Stage 3.2: Tafsir Manager seeds catalog, registers local pack, reorders, searches offline, and deletes cleanly', () async {
    final mgr = QuranTafsirManagerService.instance;
    final packs = await mgr.getAllPacks();
    expect(packs.length, 25);
    expect(
      packs.map((p) => p.category).toSet(),
      containsAll([
        TafsirCategory.mathur,
        TafsirCategory.fiqhi,
        TafsirCategory.linguistic,
        TafsirCategory.irabAndSciences,
        TafsirCategory.concise,
        TafsirCategory.educational,
        TafsirCategory.contemporary,
      ]),
    );
    expect(packs.every((p) => p.originalTextStatus.isNotEmpty), isTrue);
    expect(packs.every((p) => p.licenseId.isNotEmpty), isTrue);
    expect(packs.every((p) => p.expectedAyahCount >= 1000), isTrue);
    expect(packs.any((p) => p.packId == 'tafsir-al-razi'), isTrue);
    expect(packs.any((p) => p.packId == 'quranpedia-tafsir-319'), isTrue);
    expect(packs.any((p) => p.packId == 'quranpedia-e3rab-309'), isTrue);
    expect(packs.first.packId, 'saadi');
    expect(packs.first.isBundled, isTrue);

    // Reorder: move muyassar above saadi
    await mgr.movePackOrder('muyassar', -1);
    final reordered = await mgr.getAllPacks();
    expect(reordered.first.packId, 'muyassar');

    // Register a simulated downloaded offline pack (Ibn Kathir)
    final packFile = File('${tempDir.path}/tafsir_ibn_kathir.json.gz');
    final sampleMap = {
      '1:1': 'تفسير ابن كثير للبسملة: بسم الله الرحمن الرحيم افتتح بها الكتاب.',
      '2:255': 'هذه آية الكرسي ولها شأن عظيم في التوحيد.',
    };
    final gzBytes = gzip.encode(utf8.encode(jsonEncode({'map': sampleMap})));
    await packFile.writeAsBytes(gzBytes);

    await mgr.registerLocalPackFile(
      packId: 'ar-tafsir-ibn-kathir',
      filePath: packFile.path,
      sizeBytes: gzBytes.length,
    );

    final text = await mgr.getTafsirText('ar-tafsir-ibn-kathir', 2, 255);
    expect(text, contains('آية الكرسي'));

    // Offline search finds the downloaded pack hit (exact + diacritic/alef normalized)
    final hits = await mgr.searchInstalledTafsirs('ولها شأن عظيم');
    expect(hits, isNotEmpty);
    expect(hits.first.packId, 'ar-tafsir-ibn-kathir');
    expect(hits.first.surah, 2);
    expect(hits.first.ayah, 255);

    final normHits = await mgr.searchInstalledTafsirs('ايه الكرسي');
    expect(
      normHits.any(
        (h) =>
            h.packId == 'ar-tafsir-ibn-kathir' &&
            h.snippet.contains('آية الكرسي'),
      ),
      isTrue,
    );

    // Deleting a downloaded pack removes file and disables it; bundled packs cannot be deleted
    await mgr.deletePack('ar-tafsir-ibn-kathir');
    expect(await packFile.exists(), isFalse);
    await mgr.deletePack('saadi');
    final afterDelete = await mgr.getAllPacks();
    expect(afterDelete.firstWhere((p) => p.packId == 'saadi').isInstalled, isTrue);
    expect(
      afterDelete.firstWhere((p) => p.packId == 'ar-tafsir-ibn-kathir').isInstalled,
      isFalse,
    );
  });

  test('Stage 3.3: QuranLinguisticStore loads 77,429 offline words, parses Morphology & I\'rab, and searches roots', () async {
    final store = QuranLinguisticStore.instance;
    await store.ensureLoaded();

    expect(store.isLoaded, isTrue);
    expect(store.totalIndexedWords, greaterThan(77000));
    expect(store.totalIndexedRoots, greaterThan(1500));

    // 1:1 word 0 = بِسْمِ (prefix بِ + stem سْمِ, root سمو, مجرور)
    final bism = await store.getWordAnalysis(surah: 1, ayah: 1, wordIndex0: 0);
    expect(bism, isNotNull);
    expect(bism!.root, 'سمو');
    expect(bism.grammaticalCaseAr, 'مجرور');
    expect(bism.governorAr, contains('حرف الجر'));
    expect(bism.segments.length, 2);

    // 1:1 word 3 = ٱلرَّحِيمِ (root رحم, lemma رَحِيم, نعت مجرور)
    final rahim = await store.getWordAnalysis(surah: 1, ayah: 1, wordIndex0: 3);
    expect(rahim, isNotNull);
    expect(rahim!.root, 'رحم');
    expect(rahim.lemma, 'رَحِيم');
    expect(rahim.grammaticalCaseAr, 'مجرور');
    expect(rahim.irabSummaryAr, contains('نعت'));

    // 114:1 word 0 = قُلْ (فعل أمر, root قول)
    final qul = await store.getWordAnalysis(surah: 114, ayah: 1, wordIndex0: 0);
    expect(qul, isNotNull);
    expect(qul!.root, 'قول');
    expect(qul.posAr, 'فعل');
    expect(qul.morphFeaturesAr, contains('فعل أمر'));

    // 2:21 word 10 = تَتَّقُونَ (MOOD:IND -> مرفوع, VF:8 -> افْتَعَلَ, suffix 2MP)
    final tattaqun = await store.getWordAnalysis(surah: 2, ayah: 21, wordIndex0: 10);
    expect(tattaqun, isNotNull);
    expect(tattaqun!.grammaticalCaseAr, 'مرفوع');
    expect(tattaqun.pattern, 'افْتَعَلَ');
    expect(tattaqun.morphFeaturesAr, contains('ضمير متصل: مخاطب مذكر جمع'));

    // 2:21 word 9 = لَعَلَّكُمْ (FAM:إِنّ -> من أخوات إنّ (ناسخ))
    final laallakum = await store.getWordAnalysis(surah: 2, ayah: 21, wordIndex0: 9);
    expect(laallakum, isNotNull);
    expect(laallakum!.morphFeaturesAr, contains('من أخوات إنّ (ناسخ)'));

    // 1:7 word 0 = صِرَٰطَ (standalone M -> مذكر)
    final sirat = await store.getWordAnalysis(surah: 1, ayah: 7, wordIndex0: 0);
    expect(sirat, isNotNull);
    expect(sirat!.morphFeaturesAr, contains('مذكر'));

    // Root search across entire Quran for 'رحم'
    final sw = Stopwatch()..start();
    final occs = await store.findByRoot('رحم', limit: 60);
    sw.stop();
    expect(occs.length, 60);
    expect(store.totalOccurrencesForRoot('رحم'), greaterThan(200));
    expect(sw.elapsedMilliseconds, lessThan(150));
  });

  testWidgets('Stage 3.4: UnifiedWordCardSheet renders RTL Meaning/Tajweed, Morphology, and I\'rab tabs', (tester) async {
    await QuranLinguisticStore.instance.ensureLoaded();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showUnifiedWordCardSheet(
                  context: ctx,
                  surahNumber: 1,
                  ayahNumber: 1,
                  wordIndex: 3,
                  wordText: 'ٱلرَّحِيمِ',
                  onOpenFullAyahSheet: () {},
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('المعنى والتجويد'), findsOneWidget);
    expect(find.text('الصرف'), findsOneWidget);
    expect(find.text('الإعراب'), findsOneWidget);
    expect(find.text('فتح التفسير الكامل للآية'), findsOneWidget);

    // Switch to Morphology tab
    await tester.tap(find.text('الصرف'));
    await tester.pumpAndSettle();
    expect(find.text('ر ح م'), findsOneWidget);
    expect(find.textContaining('آيات بنفس الجذر'), findsOneWidget);

    // Switch to I'rab tab
    await tester.tap(find.text('الإعراب'));
    await tester.pumpAndSettle();
    expect(find.text('مجرور'), findsOneWidget);
    expect(find.text('التحليل الإعرابي والنحوي الموثّق:'), findsOneWidget);

    // Step to previous word in ayah (4/4 -> 3/4)
    expect(find.text('٤/٤'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_right_circle));
    await tester.pumpAndSettle();
    expect(find.text('٣/٤'), findsOneWidget);
  });

  test('Stage 3.5 Treebank: QuranSyntaxTreeStore loads 76k+ MIT dependency nodes and links Head <-> Dependents', () async {
    final tree = QuranSyntaxTreeStore.instance;
    await tree.ensureLoaded();
    expect(tree.isLoaded, isTrue);
    expect(tree.totalIndexedWords, greaterThan(76000));

    final nodes = await tree.getAyahSyntaxNodes(1, 1);
    expect(nodes.length, 4);
    // Word 2 (ٱللَّهِ) is مضاف إليه of Word 1 (سْمِ) and Head of Words 3 & 4
    final allah = nodes[1];
    expect(allah.syntacticRoleAr, 'مضاف إليه');
    expect(allah.primaryHeadWordPos, 1);
    expect(allah.caseSignAr, 'الكسرة الظاهرة');
    expect(allah.dependentWordPositions, containsAll([3, 4]));

    // Check Surah 2:255 & Surah 114:1 have syntax nodes too
    final kursi = await tree.getAyahSyntaxNodes(2, 255);
    expect(kursi.length, greaterThan(40));
    final nas = await tree.getAyahSyntaxNodes(114, 1);
    expect(nas.length, 4);
  });

  testWidgets('Stage 3.5: AyahIrabTab renders interactive syntax tree and detailed word I\'rab', (tester) async {
    await QuranLinguisticStore.instance.ensureLoaded();
    await QuranSyntaxTreeStore.instance.ensureLoaded();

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

    // Interactive tree view is shown by default
    expect(find.text('شجرة الإعراب التفاعلية'), findsOneWidget);
    expect(find.text('إعراب الكلمات التفصيلي'), findsOneWidget);

    // Tap word 2 (ٱللَّهِ) in the tree ribbon and verify Head & Dependents
    await tester.tap(find.text('ٱللَّهِ').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('الكلمات المتعلقة بها (2)'), findsOneWidget);

    // Switch to detailed word list mode
    await tester.tap(find.text('إعراب الكلمات التفصيلي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('جذر: س م و'), findsOneWidget);
    expect(find.textContaining('جذر: ر ح م'), findsNWidgets(2));
  });

  test('Stage 3.1 Backup: RamadanDatabase JSON export/import round-trip preserves quran_notes', () async {
    final notesStore = QuranNotesStore.instance;
    await notesStore.saveNote(
      QuranNote(
        surah: 1,
        ayah: 1,
        wordIndex: 0,
        pageNumber: 1,
        title: 'نسخة احتياطية',
        body: 'ملاحظة مهمة على البسملة',
        tags: const ['تدبر'],
        isPinned: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );

    final exportedJson = await db.exportBackupJson();
    expect(exportedJson, contains('ملاحظة مهمة على البسملة'));

    // Wipe table and restore from backup JSON
    await db.rawDatabase.delete('quran_notes');
    expect(await notesStore.totalNotesCount(), 0);

    await db.importBackupJson(exportedJson);
    final restored = await notesStore.allNotes();
    expect(restored.length, 1);
    expect(restored.first.body, 'ملاحظة مهمة على البسملة');
    expect(restored.first.wordIndex, 0);
    expect(restored.first.isPinned, isTrue);
  });

  test('Stage 3.2 E2E: Ibn Kathir, Al-Razi & Al-Nasafi separate Installed/Enabled/Selected across restart', () async {
    SharedPreferences.setMockInitialValues({});
    final mgr = QuranTafsirManagerService.instance;
    final ikFile = File('${tempDir.path}/tafsir_ar-tafsir-ibn-kathir.json.gz');
    final raziFile = File('${tempDir.path}/tafsir_tafsir-al-razi.json.gz');
    final nasafiFile = File('${tempDir.path}/tafsir_tafsir-al-nasafi.json.gz');

    const ikMarker = 'نص_ابن_كثير_المحمّل_فعلياً_للفاتحة';
    const raziMarker = 'نص_مفاتيح_الغيب_للرازي_المحمّل_فعلياً_للفاتحة';
    const nasafiMarker = 'نص_مدارك_التنزيل_للنسفي_للفاتحة';

    await ikFile.writeAsBytes(
      gzip.encode(utf8.encode(jsonEncode({'map': {'1:1': ikMarker, '112:1': 'ابن كثير الإخلاص'}}))),
    );
    await raziFile.writeAsBytes(
      gzip.encode(utf8.encode(jsonEncode({'map': {'1:1': raziMarker, '2:255': 'الرازي الكرسي'}}))),
    );
    await nasafiFile.writeAsBytes(
      gzip.encode(utf8.encode(jsonEncode({'map': {'1:1': nasafiMarker}}))),
    );

    await mgr.registerLocalPackFile(
      packId: 'ar-tafsir-ibn-kathir',
      filePath: ikFile.path,
      sizeBytes: await ikFile.length(),
    );
    // User explicitly selects Ibn Kathir
    await mgr.setSelectedPackId('ar-tafsir-ibn-kathir');

    // Installing Al-Razi & Al-Nasafi afterwards MUST NOT overwrite Selected/Active
    await mgr.registerLocalPackFile(
      packId: 'tafsir-al-razi',
      filePath: raziFile.path,
      sizeBytes: await raziFile.length(),
    );
    await mgr.registerLocalPackFile(
      packId: 'tafsir-al-nasafi',
      filePath: nasafiFile.path,
      sizeBytes: await nasafiFile.length(),
    );
    expect(mgr.activePackIdNotifier.value, 'ar-tafsir-ibn-kathir');

    // Simulate full app restart by clearing all in-memory caches
    mgr.resetCacheForTest();

    expect(await mgr.loadSelectedPackId(), 'ar-tafsir-ibn-kathir');
    final enabled = await mgr.getEnabledInstalledPacks();
    expect(enabled.any((p) => p.packId == 'ar-tafsir-ibn-kathir'), isTrue);
    expect(enabled.any((p) => p.packId == 'tafsir-al-razi'), isTrue);
    expect(enabled.any((p) => p.packId == 'tafsir-al-nasafi'), isTrue);

    expect(await mgr.getTafsirText('ar-tafsir-ibn-kathir', 1, 1), ikMarker);
    expect(await mgr.getTafsirText('tafsir-al-razi', 1, 1), raziMarker);
    expect(await mgr.getTafsirText('tafsir-al-nasafi', 1, 1), nasafiMarker);
    // Missing ayah in Nasafi cleanly returns null (handled explicitly in UI)
    expect(await mgr.getTafsirText('tafsir-al-nasafi', 2, 255), isNull);
  });

  testWidgets('Stage 3.2 UI: DynamicTafsirPacksSection displays compare & syntax tree controls', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              child: DynamicTafsirPacksSection(
                surah: 1,
                ayah: 1,
                bundle: const AyahScholarlyBundle(
                  tafsirSaadi: 'تفسير السعدي للبسملة',
                  tafsirMuyassar: 'التفسير الميسر للبسملة',
                ),
                isDark: false,
                primary: Colors.teal,
                goldAccent: Colors.amber,
                onOpenIrabTab: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('مقارنة'), findsOneWidget);
    expect(find.text('شجرة الإعراب'), findsOneWidget);
    expect(find.text('تفسير السعدي للبسملة'), findsOneWidget);
  });

  test('Stage 3.6 Display Formatter: cleans double-escaped quotes, curly verses, and ASCII commas', () {
    const raw =
        '{ بِسْمِ اللَّهِ } أي: أبتدئ, وأتى بـ \\" من \\" الدالة على التبعيض, في قوله: \\" آية المنافق \\".';
    final cleaned = TafsirTextFormatter.formatForDisplay(raw);
    expect(cleaned, contains('﴿بِسْمِ اللَّهِ﴾'));
    expect(cleaned, contains('«من»'));
    expect(cleaned, contains('«آية المنافق»'));
    expect(cleaned, isNot(contains(r'\"')));
    expect(cleaned, isNot(contains('{')));
    expect(cleaned, isNot(contains(',')));
    expect(cleaned, contains('،'));
  });
}
