import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad_aldhaker/quran/models/nahhas_books_models.dart';
import 'package:zad_aldhaker/quran/screens/nahhas_books_library_screen.dart';
import 'package:zad_aldhaker/quran/screens/nahhas_pdf_reader_screen.dart';
import 'package:zad_aldhaker/quran/services/nahhas_books_store.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/nahhas_khatm_dua_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 3 — Books & Mutoon Catalog', () {
    test('contains 5 offline mutoon + 17 PDF books with unique IDs', () {
      const items = NahhasBookEntry.catalog;
      expect(items.length, 22);
      final ids = items.map((e) => e.id).toSet();
      expect(ids.length, 22);

      final mutoon =
          items.where((e) => e.kind == NahhasBookKind.matn).toList();
      final pdfs = items.where((e) => e.kind == NahhasBookKind.pdf).toList();
      expect(mutoon.length, 5);
      expect(pdfs.length, 17);

      for (final pdf in pdfs) {
        expect(pdf.remoteUrl, startsWith('https://github.com/'));
        expect(pdf.remoteUrl, contains('/books-v1.0/'));
        expect(pdf.sizeMb, greaterThan(0));
        expect(pdf.pagesOrVerses, greaterThan(0));
      }
    });

    test('loads compressed mutoon asset with zero missing hemistichs', () async {
      final all = await NahhasBooksStore.instance.loadAllMutoon();
      expect(
        all.keys,
        containsAll([
          'shatibiyyah',
          'durrah',
          'tayyibah',
          'jazariyyah',
          'tuhfat_al_atfal',
        ]),
      );

      expect(all['shatibiyyah']!.verseCount, 1173);
      expect(all['shatibiyyah']!.chapters.length, 78);
      expect(all['durrah']!.verseCount, 241);
      expect(all['durrah']!.chapters.length, 37);
      expect(all['tayyibah']!.verseCount, 1015);
      expect(all['tayyibah']!.chapters.length, 63);
      expect(all['jazariyyah']!.verseCount, 109);
      expect(all['tuhfat_al_atfal']!.verseCount, 61);

      for (final matn in all.values) {
        expect(matn.verses.length, matn.verseCount);
        for (final v in matn.verses) {
          expect(v.sadr.trim(), isNotEmpty, reason: '${matn.id} v${v.number}');
          expect(v.ajuz.trim(), isNotEmpty, reason: '${matn.id} v${v.number}');
        }
      }
    });

    test('arabic normalization ignores diacritics and unifies alef forms', () {
      expect(
        NahhasBooksStore.normalizeArabic('بَدَأْتُ بِبِسْمِ اللّٰهِ'),
        'بدات ببسم الله',
      );
      expect(
        NahhasBooksStore.normalizeArabic('أُصُولُ قِرَاءَةٍ'),
        'اصول قراءه',
      );
    });

    test('favorites and matn bookmarks persist in SharedPreferences', () async {
      final fav1 = await NahhasBooksStore.instance.toggleFavorite('shatibiyyah');
      expect(fav1, contains('shatibiyyah'));
      final fav2 = await NahhasBooksStore.instance.toggleFavorite('shatibiyyah');
      expect(fav2, isNot(contains('shatibiyyah')));

      final bm1 = await NahhasBooksStore.instance
          .toggleMatnBookmark('tuhfat_al_atfal', 12);
      expect(bm1, contains(12));
      await NahhasBooksStore.instance.saveLastPosition('book_01', 15);
      expect(await NahhasBooksStore.instance.loadLastPosition('book_01'), 15);
    });
  });

  group('Section 3 — Books Library UI', () {
    testWidgets('renders library screen, searches, and opens matn reader',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: NahhasBooksLibraryScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('مكتبة الكتب والمتون العلمية'), findsOneWidget);
      expect(
        find.text('حرز الأماني ووجه التهاني (متن الشاطبية)'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('nahhas_books_search_field')),
        'تحفة الاطفال',
      );
      await tester.pumpAndSettle();
      expect(find.text('تحفة الأطفال والغلمان في تجويد القرآن'), findsOneWidget);
      expect(find.text('إتحاف الناس بمنظومات النحاس'), findsNothing);

      await tester.tap(find.byKey(const Key('nahhas_book_open_tuhfat_al_atfal')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('٦١ بيت'), findsOneWidget);
    });

    testWidgets('pdf reader bottom bar stays compact and does not cover pages',
        (tester) async {
      const channel = MethodChannel('com.zadaldhaker.app/nahhas_pdf');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      // 1x1 transparent PNG
      final tinyPng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ]);
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'open') {
          return {'pageCount': 44, 'aspectRatio': 0.707};
        }
        if (call.method == 'renderPage') return tinyPng;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final entry = NahhasBookEntry.findById('book_12')!;
      await tester.pumpWidget(
        MaterialApp(
          home: NahhasPdfReaderScreen(entry: entry, filePath: '/fake/b12.pdf'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final sliderSize = tester.getSize(find.byType(Slider));
      final pageViewSize = tester.getSize(find.byType(PageView));
      expect(sliderSize.height, lessThan(80));
      expect(pageViewSize.height, greaterThan(400));
      expect(find.text('ص ١ / ٤٤'), findsOneWidget);
    });

    testWidgets('khatm quran dua sheet opens cleanly inside Section 3',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showNahhasKhatmDuaSheet(ctx),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('دعاء ختم القرآن الكريم'), findsOneWidget);
      expect(find.textContaining('اللَّهُمَّ ارْحَمْنِي'), findsOneWidget);
    });
  });
}
