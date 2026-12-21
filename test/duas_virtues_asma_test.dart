import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad_aldhaker/screens/asma_husna_screen.dart';
import 'package:zad_aldhaker/screens/hisn_almuslim_screen.dart';
import 'package:zad_aldhaker/screens/verified_duas_screen.dart';
import 'package:zad_aldhaker/screens/virtues_hadiths_screen.dart';
import 'package:zad_aldhaker/services/asma_husna_service.dart';
import 'package:zad_aldhaker/services/duas_virtues_service.dart';
import 'package:zad_aldhaker/services/verified_duas_service.dart';
import 'package:zad_aldhaker/theme/app_theme.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Asma ul-Husna asset loads 99 names with meanings and supports search', () async {
    final data = await AsmaHusnaService.load();
    expect(data.names.length, 99);
    expect(data.names.first.name, isNotEmpty);
    expect(data.names.every((n) => n.meaning.isNotEmpty), isTrue);

    final byName = AsmaHusnaService.search(data.names, 'السميع');
    expect(byName.any((n) => n.number == 11), isTrue);

    final byNum = AsmaHusnaService.search(data.names, '٩٩');
    expect(byNum.single.number, 99);

    final today = AsmaHusnaService.nameOfDay(data.names, DateTime(2026, 12, 20));
    expect(today.number, inInclusiveRange(1, 99));
  });

  test('Hisn al-Muslim asset loads 133 chapters / 302 items with search', () async {
    final data = await DuasVirtuesService.loadHisn();
    expect(data.chapters.length, 133);
    expect(data.totalItems, 302);

    final found = DuasVirtuesService.searchHisnItems(data.chapters, 'الاستيقاظ');
    expect(found, isNotEmpty);
    expect(found.first.item.reference, isNotEmpty);
  });

  test('Virtues & Hadiths asset loads 8 collections / 972 hadiths', () async {
    final data = await DuasVirtuesService.loadVirtues();
    expect(data.collections.length, 8);
    expect(data.totalHadiths, 972);

    final nawawi = data.collections.firstWhere((c) => c.id == 'nawawi40');
    expect(nawawi.items.length, 42);

    final found = DuasVirtuesService.searchVirtues(data.collections, 'بالنيات');
    expect(found, isNotEmpty);
    expect(found.first.item.source, isNotEmpty);
  });

  testWidgets('AsmaHusnaScreen renders today card and grid', (tester) async {
    await tester.pumpWidget(_wrap(const AsmaHusnaScreen()));
    await tester.pumpAndSettle();
    expect(find.text('أسماء الله الحسنى'), findsWidgets);
    expect(find.textContaining('اسم اليوم'), findsOneWidget);
  });

  testWidgets('HisnAlmuslimScreen renders chapters list and search', (tester) async {
    await tester.pumpWidget(_wrap(const HisnAlmuslimScreen()));
    await tester.pumpAndSettle();
    expect(find.text('حصن المسلم'), findsWidgets);
    expect(find.textContaining('١٣٣ باباً'), findsNothing);
    expect(find.textContaining('133 باباً'), findsOneWidget);
  });

  testWidgets('VirtuesHadithsScreen renders 8 authentic collections', (tester) async {
    await tester.pumpWidget(_wrap(const VirtuesHadithsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('الفضائل والأحاديث'), findsWidgets);
    expect(find.text('الأربعون النووية'), findsOneWidget);
    expect(find.text('الأحاديث القدسية الأربعون'), findsOneWidget);
  });

  test('VerifiedDuasService loads 142 strictly verified duas and 34 morning/evening adhkar', () async {
    final data = await VerifiedDuasService.load();
    expect(data.duas.length, 142);
    expect(data.morningEvening.length, 34);
    expect(data.auditNotes.length, 4);

    // Ensure no weak/rejected grades leaked into the verified duas list
    for (final d in data.duas) {
      expect(d.grade.contains('ضعيف'), isFalse);
      expect(d.grade.contains('موضوع'), isFalse);
      expect(d.grade.contains('سكت عنه'), isFalse);
    }

    final quranOnly = VerifiedDuasService.filterDuas(data.duas, query: '', filter: 'quran');
    expect(quranOnly.length, 53);
    final hadithOnly = VerifiedDuasService.filterDuas(data.duas, query: '', filter: 'hadith');
    expect(hadithOnly.length, 89);
  });

  testWidgets('VerifiedDuasScreen switches between tabs cleanly', (tester) async {
    await tester.pumpWidget(_wrap(const VerifiedDuasScreen()));
    await tester.pumpAndSettle();
    expect(find.text('الأدعية الموثّقة'), findsWidgets);
    expect(find.text('الأدعية (142)'), findsOneWidget);

    await tester.tap(find.text('الصباح والمساء'));
    await tester.pumpAndSettle();
    expect(find.text('الصباح'), findsWidgets);

    await tester.tap(find.text('تدقيق علمي'));
    await tester.pumpAndSettle();
    expect(find.text('منهجية التوثيق العلمي'), findsOneWidget);
  });
}
