import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/services/quran_hifz_analytics_store.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_smart_quiz_generator.dart';
import 'package:zad_aldhaker/quran/widgets/sheets/mushaf_smart_quiz_sheet.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  tearDown(() async {
    QuranHifzAnalyticsStore.instance.clearCooldownCache();
    RamadanDatabase.setInstanceForTest(null);
  });

  test(
    'Phase 2 — SQLite v2->v3 upgrade preserves user data and creates Hifz tables & indexes',
    () async {
      final tmpDir = await Directory.systemTemp.createTemp('zad_v2_upgrade_');
      try {
        final dbPath = p.join(tmpDir.path, 'ramadan_upgrade.db');
        final initial = await RamadanDatabase.openFileForTest(
          databaseFactoryFfi,
          dbPath,
        );
        await initial.rawDatabase.insert('ramadan_settings', {
          'key': 'user_pref',
          'value': 'preserved_42',
        });
        await initial.rawDatabase.execute('DROP TABLE quran_mistake_history');
        await initial.rawDatabase.execute('DROP TABLE quran_srs_cards');
        await initial.rawDatabase.execute('PRAGMA user_version = 2');
        await initial.rawDatabase.close();

        final upgraded = await RamadanDatabase.openFileForTest(
          databaseFactoryFfi,
          dbPath,
        );
        final rows = await upgraded.rawDatabase.query(
          'ramadan_settings',
          where: 'key = ?',
          whereArgs: ['user_pref'],
        );
        expect(rows.single['value'], 'preserved_42');

        final tables = await upgraded.rawDatabase.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table'",
        );
        final tableNames = tables.map((r) => r['name'] as String).toSet();
        expect(tableNames, containsAll(['quran_mistake_history', 'quran_srs_cards']));

        final indexes = await upgraded.rawDatabase.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index'",
        );
        final indexNames = indexes.map((r) => r['name'] as String).toSet();
        expect(
          indexNames,
          containsAll([
            'idx_qmh_location_key',
            'idx_qmh_surah_ayah',
            'idx_qmh_timestamp',
            'idx_qsc_due_at',
            'idx_qsc_type_page',
          ]),
        );
        await upgraded.rawDatabase.close();
      } finally {
        try {
          await tmpDir.delete(recursive: true);
        } catch (_) {}
      }
    },
  );

  test(
    'Phase 2 — Mistake tracking persists across app restart, filters false positives, and groups by surah:ayah:wordIndex',
    () async {
      final tmpDir = await Directory.systemTemp.createTemp('zad_restart_');
      try {
        final dbPath = p.join(tmpDir.path, 'ramadan_persist.db');
        var db = await RamadanDatabase.openFileForTest(databaseFactoryFfi, dbPath);
        RamadanDatabase.setInstanceForTest(db);
        final store = QuranHifzAnalyticsStore.instance;
        final t0 = DateTime(2026, 12, 15, 9, 0, 0);

        final m = QuranRecitationMistake(
          surah: 2,
          ayah: 3,
          wordIndex: 1,
          expectedText: 'يُؤْمِنُونَ',
          spokenText: 'يُنْفِقُونَ',
          errorTitle: 'كلمة غير مطابقة',
          createdAt: t0,
        );

        // Low confidence (<0.45) must be ignored
        expect(await store.recordMistake(m, confidence: 0.30, now: t0), isFalse);

        // First valid mistake -> stored
        expect(await store.recordMistake(m, confidence: 0.85, now: t0), isTrue);

        // Rapid duplicate within 8s -> deduplicated
        expect(
          await store.recordMistake(m, confidence: 0.90, now: t0.add(const Duration(seconds: 3))),
          isFalse,
        );

        // Genuine repeat 15s later -> stored & aggregated
        expect(
          await store.recordMistake(m, confidence: 0.90, now: t0.add(const Duration(seconds: 15))),
          isTrue,
        );

        // Simulate app restart: close DB, clear singleton, reopen from disk
        await db.rawDatabase.close();
        RamadanDatabase.setInstanceForTest(null);
        db = await RamadanDatabase.openFileForTest(databaseFactoryFfi, dbPath);
        RamadanDatabase.setInstanceForTest(db);

        final agg = await store.loadAggregatedMistakes();
        expect(agg.length, 1);
        expect(agg.first.locationKey, '2:3:1');
        expect(agg.first.repeatCount, 2);

        final recent = await store.loadRecentMistakes();
        expect(recent.length, 2);
        await db.rawDatabase.close();
      } finally {
        try {
          await tmpDir.delete(recursive: true);
        } catch (_) {}
      }
    },
  );

  test(
    'Phase 2 — Hifz-SM2 SRS updates due dates and prioritizes high-error locations',
    () async {
      final db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
      RamadanDatabase.setInstanceForTest(db);
      final store = QuranHifzAnalyticsStore.instance;
      final now = DateTime(2026, 12, 15, 10, 0);

      // Card A: clean review -> scheduled in future (+1d, then +3d)
      final c1 = await store.recordReviewOutcome(
        cardType: 'page',
        pageNumber: 2,
        surah: 2,
        ayah: 1,
        accuracyPct: 92,
        mistakesCount: 0,
        explicitQuality: 4,
        now: now,
      );
      expect(c1.intervalDays, 1);
      final c2 = await store.recordReviewOutcome(
        cardType: 'page',
        pageNumber: 2,
        surah: 2,
        ayah: 1,
        accuracyPct: 95,
        mistakesCount: 0,
        explicitQuality: 4,
        now: now.add(const Duration(days: 1)),
      );
      expect(c2.intervalDays, 3);
      expect(c2.dueAt.isAfter(now.add(const Duration(days: 3))), isTrue);

      // Card B: overdue clean ayah
      await store.recordReviewOutcome(
        cardType: 'ayah',
        pageNumber: 1,
        surah: 1,
        ayah: 2,
        accuracyPct: 85,
        mistakesCount: 0,
        explicitQuality: 4,
        now: now.subtract(const Duration(days: 3)),
      );

      // Card C: high-error ayah (mistakes recorded) -> must rank #1 in due queue
      await store.recordMistake(
        QuranRecitationMistake(
          surah: 2,
          ayah: 4,
          wordIndex: 2,
          expectedText: 'أُنزِلَ',
          spokenText: 'أَنزَلَ',
        ),
        confidence: 0.9,
        now: now.subtract(const Duration(hours: 2)),
      );

      final due = await store.loadDueReviews(now: now);
      expect(due.length, greaterThanOrEqualTo(2));
      expect(due.first.cardKey, 'ayah:2:4');
      await db.rawDatabase.close();
    },
  );

  testWidgets(
    'Phase 2 — Smart Review Quiz hides continuation before attempt and updates mastery after quiz',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      late RamadanDatabase db;
      await tester.runAsync(() async {
        db = await RamadanDatabase.openInMemoryForTest(databaseFactoryFfi);
        RamadanDatabase.setInstanceForTest(db);
        final qs = await QuranSmartQuizGenerator.generate(
          scope: SmartQuizScope.currentPage,
          currentPage: 2,
          maxQuestions: 2,
        );
        expect(qs, isNotEmpty);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showMushafSmartQuizSheet(
                  context: ctx,
                  currentPage: 2,
                  onJumpToLocation: (_, _, _) {},
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pumpAndSettle();

      // Before attempt: masked prompt with `ـــــــــــــ` is shown, next button is absent
      expect(find.textContaining('ـــــــــــــ'), findsOneWidget);
      expect(find.text('السؤال التالي'), findsNothing);

      // Attempt via self-recall button -> reveals answer & grading buttons
      final selfRecallBtn = find.text('أتممت التسميع غيباً — اكشف الإجابة للتقييم');
      await tester.ensureVisible(selfRecallBtn);
      await tester.pumpAndSettle();
      await tester.tap(selfRecallBtn);
      await tester.pumpAndSettle();
      expect(find.text('أصبت (تثبيت)'), findsOneWidget);

      await tester.runAsync(() => db.rawDatabase.close());
    },
  );
}
