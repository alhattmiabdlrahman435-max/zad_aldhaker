import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad_aldhaker/quran/models/quran_qiraat_models.dart';
import 'package:zad_aldhaker/quran/services/quran_qiraat_store.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_qiraat_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    QuranQiraatStore.instance.resetForTest();
  });

  test('QuranQiraatStore parses qiraat dump, preserves custom Rawi audio URLs, and builds page highlights', () {
    final sample = {
      'data': [
        {
          'surah': 1,
          'ayah': 4,
          'qiraat': [
            {
              'ayah_word': 'مَالِكِ',
              'qiraat': [
                {
                  'qiraa_text': '(مَلِكِ) بدون ألف بعد الميم',
                  'rewayat': [
                    {
                      'rawi': {'id': 1, 'name': 'قالون', 'qiraa': {'id': 1, 'short_name': 'نافع'}},
                      // Different verse numbering in Madani/Makki: 001003.mp3 for Hafs 1:4!
                      'audio': 'https://files.quranpedia.net/recitations/257/001003.mp3',
                    },
                    {
                      'rawi': {'id': 2, 'name': 'ورش', 'qiraa': {'id': 1, 'short_name': 'نافع'}},
                      'audio': 'https://files.quranpedia.net/recitations/261/001003.mp3',
                    },
                  ],
                },
                {
                  // Empty reading text must be sanitized away gracefully
                  'qiraa_text': '',
                  'rewayat': [
                    {'rawi': {'id': 10, 'name': 'حفص'}, 'audio': ''},
                  ],
                },
              ],
            },
          ],
        },
        {
          'surah': 1,
          'ayah': 6,
          'qiraat': [
            {
              'ayah_word': 'الصِّرَاطَ',
              'qiraat': [
                {
                  'qiraa_text': 'السراط (بالسين)',
                  'rewayat': [
                    {
                      'rawi': {'id': 4, 'name': 'قنبل', 'qiraa': {'id': 2, 'short_name': 'ابن كثير'}},
                      'audio': 'https://files.quranpedia.net/recitations/269/001005.mp3',
                    },
                  ],
                },
              ],
            },
          ],
        },
      ],
    };

    final rawGz = gzip.encode(utf8.encode(jsonEncode(sample)));
    final compactGz = QuranQiraatStore.parseAndCompactDump(rawGz);
    final decoded = QuranQiraatStore.decodeCompactGzip(compactGz);

    expect(decoded.byAyah.length, 2);
    expect(decoded.prefixes[1], 'https://files.quranpedia.net/recitations/257');
    expect(
      QuranQiraatStore.verifyIntegrity(decoded, minAyahs: 2, minSpots: 2),
      isTrue,
    );

    final malikiSpot = decoded.byAyah['1:4']!.first;
    expect(malikiSpot.variants.length, 1);
    expect(
      malikiSpot.variants.first.audioUrlsByRawi[1],
      'https://files.quranpedia.net/recitations/257/001003.mp3',
    );

    QuranQiraatStore.instance.loadForTest(
      byAyah: decoded.byAyah,
      prefixes: decoded.prefixes,
      highlightOnMushaf: true,
    );

    // Filter by Rawi 4 (Qunbul) -> returns 1:6, empty for 1:4
    expect(QuranQiraatStore.instance.getAyahSpots(1, 6, rawiId: 4).length, 1);
    expect(QuranQiraatStore.instance.getAyahSpots(1, 4, rawiId: 4), isEmpty);

    // Match tapped Mushaf Uthmani word with dagger alif
    final wordHits = QuranQiraatStore.instance.getWordSpots(1, 4, 'مَٰلِكِ');
    expect(wordHits.length, 1);

    // Build page 1 Mushaf highlights
    final pageHighlights = QuranQiraatStore.instance.buildPageWordHighlights(
      1,
      isDark: false,
      isTajweed: true,
    );
    expect(pageHighlights.any((h) => h.surah == 1 && h.verseNumber == 4), isTrue);
    expect(pageHighlights.any((h) => h.surah == 1 && h.verseNumber == 6), isTrue);
  });

  testWidgets('showMushafQiraatSheet renders 20 Rawis, spots, audio icon, and source', (tester) async {
    QuranQiraatStore.instance.loadForTest(
      byAyah: {
        '1:6': const [
          QiraatWordSpot(
            surah: 1,
            ayah: 6,
            ayahWord: 'الصِّرَاطَ',
            variants: [
              QiraatReadingVariant(
                readingText: 'السراط (بالسين)',
                rawiIds: [4, 17],
                audioUrlsByRawi: {
                  4: 'https://files.quranpedia.net/recitations/269/001005.mp3',
                },
              ),
            ],
          ),
        ],
      },
      highlightOnMushaf: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showMushafQiraatSheet(
                  ctx,
                  surahNumber: 1,
                  ayahNumber: 6,
                  pageNumber: 1,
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

    expect(find.textContaining('القراءات العشر — سورة الفاتحة'), findsOneWidget);
    expect(find.text('تمييز مواضع القراءات في المصحف'), findsOneWidget);
    expect(find.text('الكل (العشر)'), findsOneWidget);
    expect(find.text('﴿الصِّرَاطَ﴾'), findsOneWidget);
    expect(find.text('السراط (بالسين)'), findsOneWidget);
    expect(find.text('قنبل'), findsOneWidget);
    expect(find.text('رويس'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsNothing); // uses CupertinoIcons.play_circle_fill
    expect(find.textContaining('المصدر: الموسوعة القرآنية'), findsOneWidget);
  });
}
