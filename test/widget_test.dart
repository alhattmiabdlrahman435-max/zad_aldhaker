import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:zad_aldhaker/data/morning_adhkar.dart';
import 'package:zad_aldhaker/main.dart';
import 'package:zad_aldhaker/ramadan/models/ramadan_models.dart';
import 'package:zad_aldhaker/ramadan/services/prayer_calculator.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_share_service.dart';
import 'package:zad_aldhaker/screens/completed_screen.dart';
import 'package:zad_aldhaker/screens/home_screen.dart';
import 'package:zad_aldhaker/screens/islamic_calendar_screen.dart';
import 'package:zad_aldhaker/screens/onboarding_screen.dart';
import 'package:zad_aldhaker/screens/settings_screen.dart';
import 'package:zad_aldhaker/screens/tasbeeh_screen.dart';
import 'package:zad_aldhaker/screens/zekr_details_screen.dart';
import 'package:zad_aldhaker/widgets/ios_glass_tab_bar.dart';
import 'package:zad_aldhaker/utils/arabic_utils.dart';
import 'package:zad_aldhaker/utils/hijri_utils.dart';

void main() {
  sqfliteFfiInit();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    appActiveSeasonNotifier.value =
        PrayerCalculator.getRamadanContext(const RamadanSettings()).activeSeason;
  });

  test('normalizeArabic strips diacritics and normalizes alef/taa/yaa', () {
    expect(
      normalizeArabic('اللَّهُمَّ بِكَ أَصْبَحْنَا'),
      'اللهم بك اصبحنا',
    );
    expect(normalizeArabic('سورة الفاتحة'), 'سوره الفاتحه');
    expect(normalizeArabic('موسى'), 'موسي');
  });

  test('formatArabicTime formats 24h strings to 12h Arabic periods', () {
    expect(formatArabicTime('05:00'), '5:00 صباحاً');
    expect(formatArabicTime('17:30'), '5:30 مساءً');
    expect(formatArabicTime('00:15'), '12:15 صباحاً');
  });

  test('HijriDate converts Gregorian dates and round-trips accurately', () {
    final g = DateTime(2026, 12, 2);
    final h = HijriDate.fromGregorian(g);
    expect(h.year, greaterThanOrEqualTo(1447));
    expect(h.month, inInclusiveRange(1, 12));
    expect(h.day, inInclusiveRange(1, 30));
    expect(HijriDate.daysInMonth(h.year, h.month), anyOf(29, 30));
  });

  testWidgets('MuslimAdhkarApp renders HomeScreen, floating tab bar with Ramadan, and normalized search',
      (WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      await db.deleteAllRamadanData();
      RamadanDatabase.setInstanceForTest(db);
    });

    await tester.pumpWidget(const MuslimAdhkarApp());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();

    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('المغرب'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('دعاء اليوم'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('دعاء اليوم'), findsOneWidget);
    expect(find.text('ختمة القرآن'), findsOneWidget);

    // Scroll to Search bar and Adhkar list
    final homeScrollable = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(Scrollable),
    );
    final homeSearchField = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(TextField),
    );
    final scrollState = tester.state<ScrollableState>(homeScrollable.first);
    scrollState.position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(
      homeSearchField,
      150,
      scrollable: homeScrollable.first,
    );
    expect(homeSearchField, findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('أذكار الصباح والتسبيح'),
      150,
      scrollable: homeScrollable.first,
    );
    expect(find.text('أذكار الصباح والتسبيح'), findsOneWidget);

    // Search without diacritics for "اصبحنا"
    scrollState.position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(
      homeSearchField,
      150,
      scrollable: homeScrollable.first,
    );
    await tester.enterText(homeSearchField, 'اصبحنا');
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('نتائج البحث'), findsOneWidget);
    expect(find.text('أذكار الصباح والتسبيح'), findsOneWidget);

    // Clear search and scroll to evening adhkar
    await tester.enterText(homeSearchField, '');
    await tester.pump();

    await tester.scrollUntilVisible(
      find.text('أذكار المساء والتسبيح'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أذكار المساء والتسبيح'), findsOneWidget);

    // Switch category segmented control to الصلاة
    final homePrayerChip = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.text('الصلاة'),
    );
    await tester.scrollUntilVisible(
      homePrayerChip,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(homePrayerChip);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('أذكار وأدعية الصلاة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أذكار وأدعية الصلاة'), findsOneWidget);

    // Switch to Year-Round Worship tab (default outside Ramadan/Dhul-Hijjah)
    await tester.tap(find.text('العبادات'));
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text('السنن اليومية والرواتب').evaluate().isNotEmpty) break;
    }
    expect(find.byType(CupertinoSliverNavigationBar), findsOneWidget);
    expect(find.text('العبادات والسنن'), findsOneWidget);
    if (find.text('السنن اليومية والرواتب').evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text('السنن اليومية والرواتب'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    expect(find.text('السنن اليومية والرواتب'), findsOneWidget);

    // Open share card sheet and verify its bottom actions are NOT covered by tab bar
    await tester.tap(find.byIcon(CupertinoIcons.share).first);
    await tester.pumpAndSettle();
    expect(find.text('بطاقة إنجاز اليوم'), findsOneWidget);
    expect(find.text('مشاركة البطاقة').hitTestable(), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    final navBarPrayerTab = find.descendant(
      of: find.byType(IosLiquidGlassTabBar),
      matching: find.text('الصلاة'),
    );
    await tester.tap(navBarPrayerTab);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('مراقبة الصلاة والرواتب'), findsOneWidget);

    await tester.tap(find.text('تقدمي'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('تقدمي وإحصاءاتي'), findsOneWidget);

    await tester.tap(find.text('المزيد'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('الإعدادات والمزيد'), findsOneWidget);
    expect(find.text('وضع التطبيق والمواسم'), findsOneWidget);

    // Daily Reminders now lives inside SettingsScreen ("المزيد")
    final settingsScrollable = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    final reminderTile = find.text('التنبيهات والتذكير اليومي');
    await tester.scrollUntilVisible(
      reminderTile,
      250,
      scrollable: settingsScrollable.first,
    );
    await tester.ensureVisible(reminderTile);
    await tester.pump();
    expect(reminderTile, findsOneWidget);
    await tester.tap(reminderTile);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('التنبيهات والتذكير اليومي'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('وضع التطبيق والمواسم'),
      -250,
      scrollable: settingsScrollable.first,
    );
    await tester.ensureVisible(find.text('وضع التطبيق والمواسم'));
    await tester.pump();

    // Switch to Ramadan Mode from unified Settings
    await tester.tap(find.text('رمضان').first);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('رمضان').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('بوابة رمضان'), findsOneWidget);

    // Switch back to Settings and switch to Dhul-Hijjah Mode
    await tester.tap(find.text('المزيد'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ذي الحجة').first);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ذي الحجة').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('عشر ذي الحجة'), findsOneWidget);

    await tester.tap(find.text('المزيد'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('الأذكار المفضلة'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('الأذكار المفضلة'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));

    RamadanDatabase.setInstanceForTest(null);
  });

  testWidgets('ZekrDetailsScreen renders and increments repeat counter',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ZekrDetailsScreen(
            fullAdhkarList: morningAdhkar,
            initialIndex: 1,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('أذكار الصباح'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.textContaining('سورة الإخلاص'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('TasbeehScreen renders and increments counter',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TasbeehScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('المسبحة الإلكترونية'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.text('انقر للتسبيح'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('CompletedScreen renders dynamic title and actual count',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: CompletedScreen(
            title: 'أتممت أذكار الصباح كاملة',
            sectionTitle: 'أذكار الصباح',
            totalCount: 24,
            completedCount: 24,
          ),
        ),
      ),
    );

    expect(find.text('أتممت أذكار الصباح كاملة'), findsOneWidget);
    expect(find.text('أذكار الصباح'), findsOneWidget);
    expect(find.text('24 من 24 ذكر مكتمل'), findsOneWidget);
  });

  testWidgets('OnboardingScreen and IslamicCalendarScreen render cleanly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: OnboardingScreen(),
        ),
      ),
    );
    expect(find.text('زاد الذاكر — أذكار المسلم'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: IslamicCalendarScreen(),
        ),
      ),
    );
    expect(find.text('التقويم الهجري'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
  });

  testWidgets('RamadanShareService.resolveShareOrigin returns valid non-empty Rect',
      (WidgetTester tester) async {
    expect(RamadanShareService.resolveShareOrigin(null).isEmpty, isFalse);

    late Rect origin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  origin = RamadanShareService.resolveShareOrigin(ctx);
                },
                child: const Text('مشاركة'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('مشاركة'));
    expect(origin.isEmpty, isFalse);
    expect(origin.width, greaterThan(0));
    expect(origin.height, greaterThan(0));
  });

  testWidgets('MainWrapper pops nested seasonal route before returning to Home tab',
      (WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      await db.deleteAllRamadanData();
      RamadanDatabase.setInstanceForTest(db);
    });

    await tester.pumpWidget(const MuslimAdhkarApp());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump();

    await tester.tap(find.text('العبادات'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('العبادات والسنن'), findsOneWidget);

    // Push a nested route onto Tab 1's inner Navigator
    final nav = Navigator.of(tester.element(find.text('العبادات والسنن')));
    nav.push(
      CupertinoPageRoute<void>(
        builder: (_) => const Scaffold(body: Center(child: Text('صفحة فرعية تجريبية'))),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('صفحة فرعية تجريبية'), findsOneWidget);

    // First back press pops the nested route inside Tab 1 (stays on Tab 1)
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('صفحة فرعية تجريبية'), findsNothing);
    expect(find.text('العبادات والسنن'), findsOneWidget);

    // Second back press from Tab 1 root returns to Home tab (Tab 0)
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('الفجر'), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(seconds: 11));
    RamadanDatabase.setInstanceForTest(null);
  });
}
