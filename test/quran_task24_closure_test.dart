import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/models/quran_qiraat_models.dart';
import 'package:zad_aldhaker/quran/models/quran_riwayah_mushaf_models.dart';
import 'package:zad_aldhaker/quran/services/quran_qiraat_audio_service.dart';
import 'package:zad_aldhaker/quran/services/quran_qiraat_store.dart';
import 'package:zad_aldhaker/quran/widgets/reader/mushaf_riwayah_text_widgets.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_qiraat_compare_view.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_qiraat_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleSpots = <String, List<QiraatWordSpot>>{
    '1:4': [
      const QiraatWordSpot(
        surah: 1,
        ayah: 4,
        ayahWord: 'مَالِكِ',
        variants: [
          QiraatReadingVariant(
            readingText: 'مَالِكِ (بإثبات الألف)',
            rawiIds: [9, 10, 13, 14, 17, 18, 19, 20],
            audioUrlsByRawi: {
              10: 'https://verse.mp3quran.net/arabic/ibrahim_alakhdar/32/001004.mp3',
              9: 'https://files.quranpedia.net/recitations/275/001004.mp3',
            },
          ),
          QiraatReadingVariant(
            readingText: 'مَلِكِ (بحذف الألف)',
            rawiIds: [1, 2, 3, 4, 5, 6, 7, 8, 11, 12, 15, 16],
            audioUrlsByRawi: {
              1: 'https://files.quranpedia.net/recitations/257/001004.mp3',
              2: 'https://files.quranpedia.net/recitations/261/001004.mp3',
              6: 'https://files.quranpedia.net/recitations/272/001004.mp3',
            },
          ),
        ],
      ),
    ],
  };

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    QuranQiraatStore.instance.resetForTest();
  });

  tearDown(() {
    QuranQiraatStore.instance.resetForTest();
  });

  test('QuranQiraatAudioService generates deterministic shared cache filenames', () {
    const urlA = 'https://files.quranpedia.net/recitations/257/001004.mp3';
    const urlB = 'https://files.quranpedia.net/recitations/261/001004.mp3';
    final f1 = QuranQiraatAudioService.cacheFileNameForUrl(urlA);
    final f2 = QuranQiraatAudioService.cacheFileNameForUrl(urlA);
    final f3 = QuranQiraatAudioService.cacheFileNameForUrl(urlB);
    expect(f1, equals(f2));
    expect(f1, isNot(equals(f3)));
    expect(f1, endsWith('001004.mp3'));
  });

  test('ID3-verified reciter names are recorded for Shubah and Qunbul without inventing others', () {
    final shubah = riwayahMushafById(9)!;
    final qunbul = riwayahMushafById(8)!;
    final warsh = riwayahMushafById(4)!;
    expect(shubah.reciterNameAr, contains('عبد الرشيد صوفي'));
    expect(qunbul.reciterNameAr, contains('محمد عبد الحكيم'));
    expect(warsh.reciterNameAr, equals('تلاوة رواية ورش المعتمدة'));
  });

  testWidgets('MushafQiraatCompareView displays verified two-Rawi differences side by side', (tester) async {
    QuranQiraatStore.instance.loadForTest(byAyah: sampleSpots);
    int rawiA = 10; // حفص
    int rawiB = 1; // قالون

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) => SingleChildScrollView(
                child: MushafQiraatCompareView(
                  surahNumber: 1,
                  ayahNumber: 4,
                  rawiAId: rawiA,
                  rawiBId: rawiB,
                  onChangeRawiA: (v) => setState(() => rawiA = v),
                  onChangeRawiB: (v) => setState(() => rawiB = v),
                  cardBg: Colors.white,
                  secondary: Colors.grey,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('موضع خلاف'), findsOneWidget);
    expect(find.text('مَالِكِ (بإثبات الألف)'), findsOneWidget);
    expect(find.text('مَلِكِ (بحذف الألف)'), findsOneWidget);
  });

  testWidgets('MushafQiraatSheet supports Qari filtering and toggling to Two-Rawi comparison', (tester) async {
    QuranQiraatStore.instance.loadForTest(byAyah: sampleSpots);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showMushafQiraatSheet(
                ctx,
                surahNumber: 1,
                ayahNumber: 4,
                pageNumber: 1,
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();

    expect(find.text('كل القراء'), findsOneWidget);
    expect(find.text('مقارنة راويين'), findsOneWidget);

    await tester.tap(find.text('مقارنة راويين'));
    await tester.pumpAndSettle();
    expect(find.text('موضع خلاف'), findsOneWidget);
  });

  testWidgets('RiwayahAyahRunText highlights verified Qiraat words without altering Quranic text', (tester) async {
    QuranQiraatStore.instance.loadForTest(
      byAyah: sampleSpots,
      highlightOnMushaf: true,
    );
    const ayah = RiwayahAyah(
      surah: 1,
      number: 4,
      pageNumber: 1,
      juz: 1,
      hizb: 1,
      text: 'مَٰلِكِ يَوۡمِ ٱلدِّينِ',
      marker: '٤',
      hafsAyahNumbers: [4],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: RiwayahAyahRunText(
              ayahs: const [ayah],
              fontFamily: 'RiwayahFont_10',
              fontSize: 20,
              paper: MushafPaperTheme.parchment,
              selectedAyah: null,
              qiraatRawiId: 6, // السوسي
              onTapAyah: (_) {},
            ),
          ),
        ),
      ),
    );

    final rich = tester.widget<Text>(find.byType(Text));
    final rootSpan = rich.textSpan! as TextSpan;
    final children = rootSpan.children!.cast<TextSpan>();

    // Word 0 (`مَٰلِكِ`) gets purple highlight while text remains unmodified Uthmani
    expect(children.first.text, contains('مَٰلِكِ'));
    expect(children.first.style?.backgroundColor, isNotNull);
    expect(children[1].text, contains('يَوۡمِ'));
    expect(children[1].style?.backgroundColor, isNull);
  });
}
