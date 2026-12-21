import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/models/prayer_tracker_models.dart';
import 'package:zad_aldhaker/ramadan/data/ramadan_content_data.dart';
import 'package:zad_aldhaker/ramadan/models/ramadan_models.dart';
import 'package:zad_aldhaker/ramadan/screens/ramadan_adhkar_qibla_screen.dart';
import 'package:zad_aldhaker/ramadan/screens/ramadan_dashboard_screen.dart';
import 'package:zad_aldhaker/ramadan/screens/ramadan_fasting_screen.dart';
import 'package:zad_aldhaker/ramadan/screens/ramadan_imsakiyah_screen.dart';
import 'package:zad_aldhaker/ramadan/screens/ramadan_last_ten_screen.dart';
import 'package:zad_aldhaker/ramadan/services/prayer_calculator.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';
import 'package:zad_aldhaker/screens/islamic_calendar_screen.dart';
import 'package:zad_aldhaker/screens/reminders_screen.dart';
import 'package:zad_aldhaker/services/adhan_service.dart';
import 'package:zad_aldhaker/seasons/dhul_hijjah_dashboard_screen.dart';
import 'package:zad_aldhaker/seasons/year_round_dashboard_screen.dart';
import 'package:zad_aldhaker/utils/hijri_utils.dart';

void main() {
  sqfliteFfiInit();

  group('Ramadan Mode, Calendar & Astronomical Prayer Tests', () {
    test('Auto-activates in Ramadan, supports manual ON/OFF, and handles Hijri sighting offset', () {
      // Find a Gregorian date that maps to 15 Ramadan 1447
      final midRamadanGregorian = HijriDate(year: 1447, month: 9, day: 15).toGregorian();
      const autoSettings = RamadanSettings(modePreference: RamadanModePreference.auto);
      final ctxAuto = PrayerCalculator.getRamadanContext(autoSettings, now: midRamadanGregorian);
      expect(ctxAuto.isRamadanByDate, isTrue);
      expect(ctxAuto.isRamadanModeActive, isTrue);
      expect(ctxAuto.ramadanDay, 15);
      expect(ctxAuto.isLastTenNights, isFalse);

      // Manual OFF overrides even during Ramadan
      const offSettings = RamadanSettings(modePreference: RamadanModePreference.manualOff);
      final ctxOff = PrayerCalculator.getRamadanContext(offSettings, now: midRamadanGregorian);
      expect(ctxOff.isRamadanModeActive, isFalse);

      // Manual ON activates outside Ramadan (e.g. Sha'ban 1)
      final shabanDate = HijriDate(year: 1447, month: 8, day: 1).toGregorian();
      const onSettings = RamadanSettings(modePreference: RamadanModePreference.manualOn);
      final ctxOn = PrayerCalculator.getRamadanContext(onSettings, now: shabanDate);
      expect(ctxOn.isRamadanByDate, isFalse);
      expect(ctxOn.isRamadanModeActive, isTrue);

      // Hijri sighting offset shifts day by +1 / -1
      const offsetPlus1 = RamadanSettings(hijriOffsetDays: 1);
      final ctxShifted = PrayerCalculator.getRamadanContext(offsetPlus1, now: midRamadanGregorian);
      expect(ctxShifted.ramadanDay, 16);
    });

    test('Last 10 Nights and Odd Nights activate properly on days 21..30 and Eid on 1 Shawwal', () {
      final day23 = HijriDate(year: 1447, month: 9, day: 23).toGregorian();
      final ctx23 = PrayerCalculator.getRamadanContext(const RamadanSettings(), now: day23);
      expect(ctx23.isLastTenNights, isTrue);
      expect(ctx23.isOddNight, isTrue);

      final day24 = HijriDate(year: 1447, month: 9, day: 24).toGregorian();
      final ctx24 = PrayerCalculator.getRamadanContext(const RamadanSettings(), now: day24);
      expect(ctx24.isLastTenNights, isTrue);
      expect(ctx24.isOddNight, isFalse);

      final eid1 = HijriDate(year: 1447, month: 10, day: 1).toGregorian();
      final ctxEid = PrayerCalculator.getRamadanContext(const RamadanSettings(), now: eid1);
      expect(ctxEid.isEidWindow, isTrue);
      expect(ctxEid.isRamadanModeActive, isTrue);
    });

    test('Calculates Sana\'a prayer times, full Imsakiyah, and Qibla bearing offline', () {
      const sanaa = RamadanSettings(
        cityId: 'sanaa',
        cityName: 'صنعاء',
        latitude: 15.3694,
        longitude: 44.1910,
        timezoneOffset: 3.0,
        imsakOffsetMinutes: 10,
      );
      final prayers = PrayerCalculator.calculateForDate(DateTime(2026, 3, 10), sanaa);
      expect(prayers.imsak.isBefore(prayers.fajr), isTrue);
      expect(prayers.fajr.difference(prayers.imsak).inMinutes, 10);
      expect(prayers.fajr.isBefore(prayers.sunrise), isTrue);
      expect(prayers.sunrise.isBefore(prayers.dhuhr), isTrue);
      expect(prayers.dhuhr.isBefore(prayers.asr), isTrue);
      expect(prayers.asr.isBefore(prayers.maghrib), isTrue);
      expect(prayers.maghrib.isBefore(prayers.isha), isTrue);
      expect(prayers.qiyamLastThirdStart.isAfter(prayers.maghrib), isTrue);

      final imsakiyah = PrayerCalculator.generateRamadanImsakiyah(sanaa);
      expect(imsakiyah.length, anyOf(29, 30));
      expect(imsakiyah.first.ramadanDay, 1);

      // Qibla from Sana'a to Makkah should be NNW (~326 degrees)
      final bearing = PrayerCalculator.calculateQiblaBearing(15.3694, 44.1910);
      expect(bearing, inInclusiveRange(315.0, 340.0));
    });
  });

  group('SQLite 14-Table Local Persistence, Daily Reset & Backup/Restore Tests', () {
    test('Persists fasting, daily worship preserving past days, khatma, night prayer, charity, and JSON backup', () async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);

      // 1. Settings persistence
      const customSettings = RamadanSettings(
        cityId: 'aden',
        cityName: 'عدن',
        latitude: 12.7855,
        longitude: 45.0187,
        imsakOffsetMinutes: 15,
        hijriOffsetDays: -1,
      );
      await db.saveSettings(customSettings);
      final loadedSettings = await db.getSettings();
      expect(loadedSettings.cityId, 'aden');
      expect(loadedSettings.imsakOffsetMinutes, 15);
      expect(loadedSettings.hijriOffsetDays, -1);

      // 2. Fasting records (not assumed automatically)
      final initialFasting = await db.getFastingRecordsForYear(1447);
      expect(initialFasting.isEmpty, isTrue);
      await db.saveFastingRecord(FastingRecord(
        ramadanYear: 1447,
        dayNumber: 3,
        status: FastingStatus.fasting,
        updatedAt: DateTime.now(),
      ));
      await db.saveFastingRecord(FastingRecord(
        ramadanYear: 1447,
        dayNumber: 4,
        status: FastingStatus.notFasting,
        excuseNote: 'سفر',
        updatedAt: DateTime.now(),
      ));
      final loadedFasting = await db.getFastingRecordsForYear(1447);
      expect(loadedFasting[3]?.status, FastingStatus.fasting);
      expect(loadedFasting[4]?.status, FastingStatus.notFasting);
      expect(loadedFasting[4]?.excuseNote, 'سفر');

      // 3. Daily worship log: logging today must NOT delete yesterday's progress
      await db.saveWorshipLog(
        log: const WorshipDayLog(dateIso: '2026-03-01', goalKey: 'fajr', completedCount: 1),
        ramadanYear: 1447,
        dayNumber: 11,
      );
      await db.saveWorshipLog(
        log: const WorshipDayLog(dateIso: '2026-03-02', goalKey: 'quran', completedCount: 1),
        ramadanYear: 1447,
        dayNumber: 12,
      );
      final day1Logs = await db.getWorshipLogsForDate('2026-03-01');
      final day2Logs = await db.getWorshipLogsForDate('2026-03-02');
      expect(day1Logs['fajr']?.completedCount, 1);
      expect(day2Logs['quran']?.completedCount, 1);
      expect(day2Logs['fajr'], isNull); // new day resets cleanly without deleting day 1

      // 4. Khatma plan & reading redistribution
      final planId = await db.createKhatmaPlan(KhatmaPlan(
        title: 'ختمة 30 يوماً',
        totalPages: 604,
        totalDays: 30,
        createdAt: DateTime.now(),
      ));
      await db.logKhatmaReading(
        planId: planId,
        dateIso: '2026-03-02',
        pagesRead: 40,
        newTotalPages: 40,
        currentJuz: 2,
        lastSurah: 'سورة البقرة',
      );
      final plans = await db.getKhatmaPlans();
      expect(plans.first.completedPages, 40);
      expect(plans.first.currentJuz, 2);
      expect(plans.first.dailyTargetPages(10), greaterThan(20)); // redistributed remaining pages

      // 5. Night worship & Charity
      await db.saveNightWorship(
        '2026-03-02',
        const NightWorshipRecord(
          ramadanYear: 1447,
          dayNumber: 12,
          tarawihDone: true,
          tarawihRakaat: 11,
          qiyamDone: true,
          witrDone: true,
        ),
      );
      final night = await db.getNightWorship(1447, 12);
      expect(night.tarawihDone, isTrue);
      expect(night.tarawihRakaat, 11);

      await db.addCharityRecord(CharityRecord(
        ramadanYear: 1447,
        dayNumber: 12,
        amount: 5000,
        category: CharityCategory.sadaqah,
        description: 'إفطار صائم',
        createdAt: DateTime.now(),
      ));
      final charities = await db.getCharityRecords(1447);
      expect(charities.length, 1);
      expect(charities.first.amount, 5000);

      // 6. Export JSON backup -> delete all -> import JSON backup
      final backupJson = await db.exportBackupJson();
      await db.deleteAllRamadanData();
      expect((await db.getFastingRecordsForYear(1447)).isEmpty, isTrue);
      expect((await db.getKhatmaPlans()).isEmpty, isTrue);

      final restoredCount = await db.importBackupJson(backupJson);
      expect(restoredCount, greaterThan(0));
      expect((await db.getFastingRecordsForYear(1447))[3]?.status, FastingStatus.fasting);
      expect((await db.getKhatmaPlans()).first.completedPages, 40);
      expect((await db.getCharityRecords(1447)).first.amount, 5000);
    });
  });

  group('Last 10 Nights Fiqh & UI Verification', () {
    testWidgets('Ramadan screens render cleanly with offline SQLite', (WidgetTester tester) async {
      await tester.runAsync(() async {
        final testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(testDb);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RamadanLastTenScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('العشر الأواخر وليلة القدر'), findsOneWidget);
      expect(find.textContaining('لم تُحدد ليلة القدر بليلة واحدة ثابتة'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('اللَّهُمَّ إِنَّكَ عَفُوٌّ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('اللَّهُمَّ إِنَّكَ عَفُوٌّ'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RamadanDashboardScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('بوابة رمضان'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RamadanImsakiyahScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('إمساكية رمضان'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RamadanFastingScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('متابعة الصيام'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));

      RamadanDatabase.setInstanceForTest(null);
    });
  });

  group('Unified 3-Mode Season & Yemeni Governorates Tests', () {
    test('Auto mode activates Dhul-Hijjah on 1..13, Year-Round otherwise, and manual overrides work', () {
      final arafahDate = HijriDate(year: 1447, month: 12, day: 9).toGregorian();
      final ctxArafah = PrayerCalculator.getRamadanContext(
        const RamadanSettings(seasonMode: AppSeasonMode.auto),
        now: arafahDate,
      );
      expect(ctxArafah.activeSeason, ActiveSeason.dhulHijjah);
      expect(ctxArafah.isDhulHijjahModeActive, isTrue);
      expect(ctxArafah.isArafahDay, isTrue);

      final normalDate = HijriDate(year: 1447, month: 5, day: 14).toGregorian();
      final ctxYearRound = PrayerCalculator.getRamadanContext(
        const RamadanSettings(seasonMode: AppSeasonMode.auto),
        now: normalDate,
      );
      expect(ctxYearRound.activeSeason, ActiveSeason.yearRound);
      expect(ctxYearRound.isYearRoundModeActive, isTrue);
      expect(ctxYearRound.isWhiteDays, isTrue);

      final ctxForcedDh = PrayerCalculator.getRamadanContext(
        const RamadanSettings(seasonMode: AppSeasonMode.dhulHijjah),
        now: normalDate,
      );
      expect(ctxForcedDh.activeSeason, ActiveSeason.dhulHijjah);
      expect(ctxForcedDh.isDhulHijjahModeActive, isTrue);
    });

    test('All 22 Yemeni governorate cities are included and searchable', () {
      final yemeniCities =
          RamadanContentData.cities.where((c) => c.countryAr == 'اليمن').toList();
      expect(yemeniCities.length, 22);
      expect(yemeniCities.any((c) => c.nameAr == 'صنعاء'), isTrue);
      expect(yemeniCities.any((c) => c.nameAr == 'عدن'), isTrue);
      expect(yemeniCities.any((c) => c.nameAr == 'تعز'), isTrue);
      expect(yemeniCities.any((c) => c.nameAr == 'مأرب'), isTrue);
      expect(yemeniCities.any((c) => c.nameAr.contains('سقطرى')), isTrue);
    });

    test('Persists seasonMode, Dhul-Hijjah fasting & takbeer, and Year-Round checklists', () async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      await db.saveSettings(
        const RamadanSettings(seasonMode: AppSeasonMode.dhulHijjah, cityId: 'taiz', cityName: 'تعز'),
      );
      final loaded = await db.getSettings();
      expect(loaded.effectiveSeasonMode, AppSeasonMode.dhulHijjah);
      expect(loaded.cityId, 'taiz');

      final days = await db.toggleDhulHijjahFastingDay(1447, 9);
      expect(days.contains(9), isTrue);

      final count = await db.setDhulHijjahTakbeerCount('2026-06-01', 33);
      expect(count, 33);
      expect(await db.getDhulHijjahTakbeerCount('2026-06-01'), 33);

      final sunan = await db.toggleDailyChecklistItem('yr_sunan', '2026-06-01', 'yr_duha');
      expect(sunan.contains('yr_duha'), isTrue);
    });

    testWidgets('DhulHijjahDashboardScreen and YearRoundDashboardScreen render cleanly',
        (WidgetTester tester) async {
      await tester.runAsync(() async {
        final testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(testDb);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: DhulHijjahDashboardScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
      expect(find.text('عشر ذي الحجة'), findsOneWidget);
      expect(find.text('التكبير المطلق والمقيد'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: YearRoundDashboardScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
      expect(find.text('العبادات والسنن'), findsOneWidget);
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
        if (find.text('السنن اليومية والرواتب').evaluate().isNotEmpty) break;
      }
      if (find.text('السنن اليومية والرواتب').evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text('السنن اليومية والرواتب'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
      }
      expect(find.text('السنن اليومية والرواتب'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));

      RamadanDatabase.setInstanceForTest(null);
    });
  });

  group('Reminders & Last 10 Duas Content Verification', () {
    test('Default reminders use updated times/descriptions and migrate cleanly from v1 backup', () async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      final reminders = await db.getReminders();
      final byKey = {for (final r in reminders) r.key: r};

      expect(byKey['zakat_fitr']?.offsetMinutes, 4 * 60);
      expect(byKey['zakat_fitr']?.description, contains('قبل الخروج لصلاة عيد الفطر'));
      expect(byKey['quran_wird']?.offsetMinutes, 6 * 60);
      expect(byKey['quran_wird_evening']?.offsetMinutes, 17 * 60);
      expect(byKey['charity']?.offsetMinutes, 7 * 60);
      expect(byKey['charity']?.description, contains('ابدأ يومك بصدقة'));

      // Verify v1 backup import migrates untouched defaults and adds quran_wird_evening
      const v1Backup = '''
      {
        "schemaVersion": 1,
        "tables": {
          "ramadan_reminders": [
            {
              "key": "quran_wird",
              "title": "تذكير ورد القرآن",
              "description": "تذكير يومي بقراءة ورد الختمة",
              "enabled": 1,
              "offset_minutes": 780,
              "is_relative": 0,
              "sound_name": "default"
            },
            {
              "key": "charity",
              "title": "تذكير الصدقة اليومية",
              "description": "تذكير بالإنفاق والصدقة في شهر الخير",
              "enabled": 0,
              "offset_minutes": 960,
              "is_relative": 0,
              "sound_name": "default"
            },
            {
              "key": "zakat_fitr",
              "title": "تذكير زكاة الفطر",
              "description": "تذكير بإخراج زكاة الفطر قبل صلاة العيد",
              "enabled": 0,
              "offset_minutes": 600,
              "is_relative": 0,
              "sound_name": "default"
            }
          ]
        }
      }
      ''';
      await db.importBackupJson(v1Backup);
      final migrated = {for (final r in await db.getReminders()) r.key: r};
      expect(migrated['quran_wird']?.enabled, isTrue);
      expect(migrated['quran_wird']?.offsetMinutes, 6 * 60);
      expect(migrated['quran_wird_evening']?.offsetMinutes, 17 * 60);
      expect(migrated['charity']?.offsetMinutes, 7 * 60);
      expect(migrated['charity']?.description, contains('ابدأ يومك بصدقة'));
      expect(migrated['zakat_fitr']?.offsetMinutes, 4 * 60);
      expect(migrated['zakat_fitr']?.description, contains('قبل الخروج لصلاة عيد الفطر'));
    });

    testWidgets('Sayyid al-Istighfar is excluded from Last 10 Nights category', (WidgetTester tester) async {
      await tester.runAsync(() async {
        final testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(testDb);
      });

      final lastTenDuas = RamadanContentData.ramadanDuas
          .where((d) => d.category == 'last_ten' || d.category == 'laylat_qadr')
          .toList();
      expect(lastTenDuas.any((d) => d.title == 'سيد الاستغفار'), isFalse);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RamadanAdhkarQiblaScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();

      await tester.tap(find.text('العشر الأواخر'));
      await tester.pump();

      expect(find.text('دعاء ليلة القدر والعشر الأواخر'), findsOneWidget);
      expect(find.text('سيد الاستغفار'), findsNothing);

      RamadanDatabase.setInstanceForTest(null);
    });

    testWidgets('RemindersScreen displays updated Quran, Charity, and Zakat al-Fitr reminders',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        final testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(testDb);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RemindersScreen(),
          ),
        ),
      );
      for (int i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }

      await tester.scrollUntilVisible(
        find.text('تذكير زكاة الفطر'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('تذكير ورد القرآن (صباحاً)'), findsOneWidget);
      expect(find.text('6:00 صباحاً'), findsOneWidget);
      expect(find.text('تذكير ورد القرآن (مساءً)'), findsOneWidget);
      expect(find.text('5:00 مساءً'), findsOneWidget);
      expect(find.text('تذكير الصدقة اليومية'), findsOneWidget);
      expect(find.textContaining('ابدأ يومك بصدقة'), findsOneWidget);
      expect(find.text('7:00 صباحاً'), findsOneWidget);
      expect(find.text('تذكير زكاة الفطر'), findsOneWidget);
      expect(find.text('تذكير بإخراج زكاة الفطر قبل الخروج لصلاة عيد الفطر'), findsOneWidget);
      expect(find.text('4:00 صباحاً'), findsOneWidget);

      RamadanDatabase.setInstanceForTest(null);
    });

    test('AdhanService computes 7-day prayer slots and persists config', () async {
      SharedPreferences.setMockInitialValues({});
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      RamadanDatabase.setInstanceForTest(db);

      final defaultConfig = await AdhanService.loadConfig();
      expect(defaultConfig.enabled, isTrue);
      expect(defaultConfig.loudMode, isTrue);
      expect(defaultConfig.isPrayerEnabled(PrayerId.fajr), isTrue);

      final earlyMorning = DateTime(2026, 3, 10, 0, 5);
      final slots = AdhanService.computeUpcomingSlots(
        settings: const RamadanSettings(cityName: 'صنعاء'),
        config: defaultConfig,
        nowOverride: earlyMorning,
      );
      expect(slots.length, 35);
      expect(slots.first.prayer, PrayerId.fajr);
      expect(slots.first.requestCode, AdhanService.baseAlarmId);
      expect(slots.last.requestCode, AdhanService.baseAlarmId + 34);

      final disabledFajr = defaultConfig.copyWith(
        prayers: {
          PrayerId.fajr: false,
          PrayerId.dhuhr: true,
          PrayerId.asr: true,
          PrayerId.maghrib: true,
          PrayerId.isha: true,
        },
      );
      await AdhanService.saveConfig(disabledFajr, requestPermissionIfNeeded: false);
      final reloaded = await AdhanService.loadConfig();
      expect(reloaded.isPrayerEnabled(PrayerId.fajr), isFalse);
      expect(reloaded.isPrayerEnabled(PrayerId.dhuhr), isTrue);

      final filteredSlots = AdhanService.computeUpcomingSlots(
        settings: const RamadanSettings(cityName: 'صنعاء'),
        config: reloaded,
        nowOverride: earlyMorning,
      );
      expect(filteredSlots.length, 28);
      expect(filteredSlots.any((s) => s.prayer == PrayerId.fajr), isFalse);

      final disabledMaster = reloaded.copyWith(enabled: false);
      expect(
        AdhanService.computeUpcomingSlots(
          settings: const RamadanSettings(),
          config: disabledMaster,
          nowOverride: earlyMorning,
        ),
        isEmpty,
      );

      RamadanDatabase.setInstanceForTest(null);
    });

    testWidgets('RemindersScreen displays Five Prayers Adhan controls',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        final testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(testDb);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RemindersScreen(),
          ),
        ),
      );
      for (int i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }

      expect(find.text('أذان الصلوات الخمس'), findsOneWidget);
      expect(find.text('تشغيل الأذان عند دخول الوقت'), findsOneWidget);
      expect(find.text('صوت أذان عالٍ (قناة المنبّه)'), findsOneWidget);
      expect(find.text('أذان الفجر'), findsOneWidget);
      expect(find.text('أذان الظهر'), findsOneWidget);
      expect(find.text('أذان العصر'), findsOneWidget);
      expect(find.text('أذان المغرب'), findsOneWidget);
      expect(find.text('أذان العشاء'), findsOneWidget);
      expect(find.text('تجربة الأذان الآن'), findsOneWidget);
      expect(find.text('بعد ٥ ث'), findsOneWidget);

      RamadanDatabase.setInstanceForTest(null);
    });

    testWidgets('IslamicCalendarScreen applies hijriOffsetDays (+1) consistently',
        (WidgetTester tester) async {
      await tester.runAsync(() async {
        final testDb = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        await testDb.saveSettings(const RamadanSettings(hijriOffsetDays: 1));
        RamadanDatabase.setInstanceForTest(testDb);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: IslamicCalendarScreen(nowOverride: DateTime(2026, 12, 7)),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump();

      expect(find.text('27 جمادى الآخرة 1448 هـ'), findsOneWidget);
      expect(find.text('26 جمادى الآخرة 1448 هـ'), findsNothing);
      expect(find.text('الإثنين، 7 ديسمبر 2026 م'), findsOneWidget);

      RamadanDatabase.setInstanceForTest(null);
    });
  });
}
