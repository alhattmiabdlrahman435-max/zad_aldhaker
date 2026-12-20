import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad_aldhaker/quran/services/quran_gharib_store.dart';
import 'package:zad_aldhaker/quran/services/quran_mutashabihat_pack_store.dart';
import 'package:zad_aldhaker/quran/services/quran_tafsir_service.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_gharib_mutashabihat_tabs.dart';

void main() {
  tearDown(() {
    QuranGharibStore.instance.resetForTest();
    QuranMutashabihatPackStore.instance.resetForTest();
  });

  test('QuranGharibStore parses meanings dump, matches words, filters by book, and searches offline', () {
    final sample = {
      'data': [
        {
          'surah': 1,
          'ayah': 2,
          'meanings': [
            {
              'book_info': {'id': 491, 'name': 'السراج في بيان غريب القرآن'},
              'words': [
                {'text': 'الْعَالَمِينَ', 'meaning': 'كل ما سوى الله تعالى.'},
              ],
            },
            {
              'book_info': {'id': 208, 'name': 'تذكرة الأريب'},
              'words': [
                {'text': 'رَبِّ الْعَالَمِينَ', 'meaning': 'مالك الخلق ومربيهم.'},
              ],
            },
          ],
        },
        {
          'surah': 2,
          'ayah': 2,
          'meanings': [
            {
              'book_info': {'id': 1424, 'name': 'كلمات القرآن'},
              'words': [
                {'text': 'لَا رَيْبَ', 'meaning': 'لا شك فيه.'},
              ],
            },
          ],
        },
      ],
    };
    final rawGz = gzip.encode(utf8.encode(jsonEncode(sample)));
    final compactGz = QuranGharibStore.parseAndCompactDump(rawGz);
    final decoded = QuranGharibStore.decodeCompactGzip(compactGz);

    expect(decoded.length, 2);
    expect(QuranGharibStore.verifyIntegrity(decoded, minAyahs: 2, minEntries: 3), isTrue);

    QuranGharibStore.instance.loadForTest(decoded);

    // Exact ayah isolation: 1:2 does not leak into 2:2
    expect(QuranGharibStore.instance.getAyahEntries(1, 2).length, 2);
    expect(QuranGharibStore.instance.getAyahEntries(1, 2, bookId: 491).length, 1);
    expect(QuranGharibStore.instance.getAyahEntries(2, 2).length, 1);
    expect(QuranGharibStore.instance.getAyahEntries(1, 1), isEmpty);

    // Word matching for UnifiedWordCardSheet
    final wordHits = QuranGharibStore.instance.getWordEntries(1, 2, 'ٱلْعَٰلَمِينَ');
    expect(wordHits.length, 2);

    // Offline search
    final searchHits = QuranGharibStore.instance.searchOffline('شك');
    expect(searchHits.length, 1);
    expect(searchHits.first.surah, 2);
    expect(searchHits.first.ayah, 2);
  });

  test('QuranMutashabihatPackStore parses similar dump, deduplicates rules, and maps ayahs', () {
    final sample = {
      'data': [
        {
          'surah': 1,
          'ayah': 2,
          'similar': [
            {
              'notes': 'ضبط مواضع السور التي بدأت بـ (الحمد لله)',
              'ayahs': [
                {'info': {'surah_id': 1, 'number': 2}},
                {'info': {'surah_id': 6, 'number': 1}},
              ],
            },
          ],
        },
        {
          'surah': 6,
          'ayah': 1,
          'similar': [
            {
              'notes': 'ضبط مواضع السور التي بدأت بـ (الحمد لله)',
              'ayahs': [
                {'info': {'surah_id': 1, 'number': 2}},
                {'info': {'surah_id': 6, 'number': 1}},
              ],
            },
          ],
        },
      ],
    };
    final rawGz = gzip.encode(utf8.encode(jsonEncode(sample)));
    final compactGz = QuranMutashabihatPackStore.parseAndCompactDump(rawGz);
    final decoded = QuranMutashabihatPackStore.decodeCompactGzip(compactGz);

    // Deduplicated to 1 shared rule across 2 ayahs
    expect(decoded.rules.length, 1);
    expect(decoded.ayahRefs.length, 2);
    expect(
      QuranMutashabihatPackStore.verifyIntegrity(decoded, minAyahs: 2, minRules: 1),
      isTrue,
    );

    QuranMutashabihatPackStore.instance.loadForTest(
      rules: decoded.rules,
      ayahRefs: decoded.ayahRefs,
    );
    final rules = QuranMutashabihatPackStore.instance.getAyahRules(1, 2);
    expect(rules.length, 1);
    expect(rules.first.ayahs.length, 2);
    expect(QuranMutashabihatPackStore.instance.getAyahRules(114, 1), isEmpty);
  });

  testWidgets('MushafGharibTabBody renders book filters, source attribution, and offline search', (tester) async {
    QuranGharibStore.instance.loadForTest({
      '1:2': const [
        GharibWordEntry(bookId: 491, word: 'العالمين', meaning: 'كل ما سوى الله.'),
        GharibWordEntry(bookId: 208, word: 'رب العالمين', meaning: 'مالك الخلق.'),
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MushafGharibTabBody(
              surahNumber: 1,
              ayahNumber: 2,
              isDark: false,
              bundleFuture: Future.value(
                const AyahScholarlyBundle(
                  asbabAlNuzul: [],
                  hadiths: [],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('السراج'), findsOneWidget);
    expect(find.text('ابن الجوزي'), findsOneWidget);
    expect(find.text('كل ما سوى الله.'), findsOneWidget);
    expect(find.textContaining('السراج في بيان غريب القرآن'), findsOneWidget);

    // Filter to Ibn al-Jawzi only
    await tester.tap(find.text('ابن الجوزي'));
    await tester.pumpAndSettle();
    expect(find.text('كل ما سوى الله.'), findsNothing);
    expect(find.text('مالك الخلق.'), findsOneWidget);

    // Filter to Ibn al-Ha'im (no entry on 1:2) -> explicit book-scoped empty message
    await tester.tap(find.text('ابن الهائم'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('لا توجد ألفاظ مسجلة لهذه الآية في كتاب'),
      findsOneWidget,
    );
  });

  testWidgets('MushafMutashabihatTabBody renders scholarly rule cards with jump chips', (tester) async {
    QuranMutashabihatPackStore.instance.loadForTest(
      rules: const [
        MutashabihatRuleGroup(
          note: 'ضبط مواضع السور التي بدأت بـ (الحمد لله)',
          ayahs: [(surah: 1, ayah: 2), (surah: 6, ayah: 1)],
        ),
      ],
      ayahRefs: const {'1:2': [0]},
    );

    (int, int)? jumped;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MushafMutashabihatTabBody(
              surahNumber: 1,
              ayahNumber: 2,
              isDark: false,
              localMatches: const [],
              onJumpToAyah: (s, a) => jumped = (s, a),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('ضبط مواضع السور'), findsOneWidget);
    expect(find.textContaining('الأنعام'), findsOneWidget);
    await tester.tap(find.textContaining('الأنعام'));
    await tester.pumpAndSettle();
    expect(jumped, (6, 1));
  });
}
