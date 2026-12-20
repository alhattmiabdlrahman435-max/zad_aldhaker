import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../data/ramadan_content_data.dart';
import '../models/ramadan_models.dart';

/// Notifier incremented whenever Ramadan local data changes.
final ValueNotifier<int> ramadanDataChangedNotifier = ValueNotifier<int>(0);

class RamadanDatabase {
  static RamadanDatabase? _instance;
  static Future<RamadanDatabase>? _initFuture;
  final Database _db;

  RamadanDatabase._(this._db);

  /// Exposes the underlying SQLite [Database] for modular feature stores
  /// (e.g. `QuranHifzAnalyticsStore`) without bloating [RamadanDatabase].
  Database get rawDatabase => _db;

  static Future<RamadanDatabase> getInstance() {
    if (_instance != null) return Future.value(_instance!);
    return _initFuture ??= _openDefault();
  }

  static Future<RamadanDatabase> _openDefault() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = p.join(dbPath, 'ramadan_local.db');
      final db = await openDatabase(
        path,
        version: 7,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
      final instance = RamadanDatabase._(db);
      await instance._seedDefaultsIfNeeded();
      _instance = instance;
      return instance;
    } catch (e) {
      _initFuture = null;
      rethrow;
    }
  }

  /// Creates an isolated instance for unit tests (e.g. using sqflite_common_ffi inMemoryDatabasePath).
  @visibleForTesting
  static Future<RamadanDatabase> openInMemoryForTest(DatabaseFactory factory) =>
      openFileForTest(factory, inMemoryDatabasePath);

  /// Opens a test database at [path] (supports testing v2->v3 upgrades and restart persistence).
  @visibleForTesting
  static Future<RamadanDatabase> openFileForTest(
    DatabaseFactory factory,
    String path,
  ) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    final instance = RamadanDatabase._(db);
    await instance._seedDefaultsIfNeeded();
    return instance;
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _migrateRemindersV2(db);
    }
    if (oldVersion < 3) {
      await _createQuranHifzTablesV3(db);
    }
    if (oldVersion < 4) {
      await _createQuranNotesTablesV4(db);
    }
    if (oldVersion < 5) {
      await _createQuranTafsirPacksTableV5(db);
    }
    if (oldVersion < 6) {
      await _migrateQuranRiwayahScopeV6(db);
    }
    if (oldVersion < 7) {
      await _migrateQuranNotesRiwayahScopeV7(db);
    }
  }

  static Future<void> _migrateRemindersV2(DatabaseExecutor db) async {
    for (final r in RamadanContentData.defaultReminders) {
      await db.insert(
        'ramadan_reminders',
        {
          'key': r.key,
          'title': r.title,
          'description': r.description,
          'enabled': r.enabled ? 1 : 0,
          'offset_minutes': r.offsetMinutes,
          'is_relative': r.isRelativeToPrayer ? 1 : 0,
          'sound_name': r.soundName,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await db.update(
      'ramadan_reminders',
      {
        'title': 'تذكير ورد القرآن (صباحاً)',
        'description': 'تذكير يومي صباحي بقراءة ورد الختمة',
      },
      where: 'key = ?',
      whereArgs: ['quran_wird'],
    );
    await db.update(
      'ramadan_reminders',
      {'offset_minutes': 6 * 60},
      where: 'key = ? AND offset_minutes = ?',
      whereArgs: ['quran_wird', 13 * 60],
    );

    await db.update(
      'ramadan_reminders',
      {
        'description': 'ابدأ يومك بصدقة — تذكير يومي بالإنفاق والصدقة',
      },
      where: 'key = ?',
      whereArgs: ['charity'],
    );
    await db.update(
      'ramadan_reminders',
      {'offset_minutes': 7 * 60},
      where: 'key = ? AND offset_minutes = ?',
      whereArgs: ['charity', 16 * 60],
    );

    await db.update(
      'ramadan_reminders',
      {
        'description': 'تذكير بإخراج زكاة الفطر قبل الخروج لصلاة عيد الفطر',
      },
      where: 'key = ?',
      whereArgs: ['zakat_fitr'],
    );
    await db.update(
      'ramadan_reminders',
      {'offset_minutes': 4 * 60},
      where: 'key = ? AND offset_minutes = ?',
      whereArgs: ['zakat_fitr', 10 * 60],
    );
  }

  /// Injects a test instance so widget tests can call RamadanDatabase.getInstance() seamlessly.
  @visibleForTesting
  static void setInstanceForTest(RamadanDatabase? instance) {
    _instance = instance;
    _initFuture = null;
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ramadan_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_daily_progress (
        date_iso TEXT PRIMARY KEY,
        ramadan_year INTEGER NOT NULL,
        day_number INTEGER NOT NULL,
        completion_percent REAL NOT NULL DEFAULT 0,
        tarawih_done INTEGER NOT NULL DEFAULT 0,
        tarawih_rakaat INTEGER NOT NULL DEFAULT 8,
        qiyam_done INTEGER NOT NULL DEFAULT 0,
        witr_done INTEGER NOT NULL DEFAULT 0,
        itikaf_done INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE fasting_records (
        ramadan_year INTEGER NOT NULL,
        day_number INTEGER NOT NULL,
        status TEXT NOT NULL,
        excuse_note TEXT,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (ramadan_year, day_number)
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_worship_logs (
        date_iso TEXT NOT NULL,
        goal_key TEXT NOT NULL,
        completed_count INTEGER NOT NULL DEFAULT 0,
        skipped INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (date_iso, goal_key)
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_goals (
        goal_key TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        target_count INTEGER NOT NULL DEFAULT 1,
        enabled INTEGER NOT NULL DEFAULT 1,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_challenges (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        target_days INTEGER NOT NULL DEFAULT 30,
        completed_days_json TEXT NOT NULL DEFAULT '[]',
        is_custom INTEGER NOT NULL DEFAULT 0,
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_meal_logs (
        date_iso TEXT PRIMARY KEY,
        suhoor_meal TEXT,
        iftar_meal TEXT,
        water_cups INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        prep_checked_json TEXT NOT NULL DEFAULT '[]'
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_khatma_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        total_pages INTEGER NOT NULL DEFAULT 604,
        total_days INTEGER NOT NULL DEFAULT 30,
        completed_pages INTEGER NOT NULL DEFAULT 0,
        current_juz INTEGER NOT NULL DEFAULT 1,
        last_surah TEXT NOT NULL DEFAULT 'سورة الفاتحة',
        status TEXT NOT NULL DEFAULT 'active',
        reminder_time TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_khatma_progress (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        date_iso TEXT NOT NULL,
        pages_read INTEGER NOT NULL,
        new_total_pages INTEGER NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_charity_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ramadan_year INTEGER NOT NULL,
        day_number INTEGER NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        description TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_reminders (
        key TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        enabled INTEGER NOT NULL DEFAULT 0,
        offset_minutes INTEGER NOT NULL DEFAULT 15,
        is_relative INTEGER NOT NULL DEFAULT 1,
        sound_name TEXT NOT NULL DEFAULT 'default'
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ramadan_year INTEGER NOT NULL,
        day_number INTEGER NOT NULL,
        title TEXT NOT NULL,
        details TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ramadan_year INTEGER NOT NULL,
        day_number INTEGER NOT NULL,
        title TEXT NOT NULL,
        details TEXT,
        reminder_enabled INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ramadan_backup_metadata (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        action_type TEXT NOT NULL,
        item_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await _createQuranHifzTablesV3(db);
    await _createQuranNotesTablesV4(db);
    await _createQuranTafsirPacksTableV5(db);
    await _migrateQuranRiwayahScopeV6(db);
    await _migrateQuranNotesRiwayahScopeV7(db);
  }

  static Future<void> _createQuranHifzTablesV3(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quran_mistake_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah INTEGER NOT NULL,
        ayah INTEGER NOT NULL,
        word_index INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        location_key TEXT NOT NULL,
        error_type TEXT NOT NULL,
        expected_text TEXT NOT NULL DEFAULT '',
        spoken_text TEXT NOT NULL DEFAULT '',
        error_title TEXT NOT NULL DEFAULT '',
        confidence REAL NOT NULL DEFAULT 1.0,
        timestamp_ms INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qmh_location_key ON quran_mistake_history(location_key)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qmh_surah_ayah ON quran_mistake_history(surah, ayah)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qmh_timestamp ON quran_mistake_history(timestamp_ms DESC)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS quran_srs_cards (
        card_key TEXT PRIMARY KEY,
        card_type TEXT NOT NULL,
        page_number INTEGER NOT NULL,
        surah INTEGER NOT NULL,
        ayah INTEGER NOT NULL,
        repetition INTEGER NOT NULL DEFAULT 0,
        interval_days INTEGER NOT NULL DEFAULT 1,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        lapse_count INTEGER NOT NULL DEFAULT 0,
        last_accuracy_pct INTEGER NOT NULL DEFAULT 0,
        mistakes_count INTEGER NOT NULL DEFAULT 0,
        due_at_ms INTEGER NOT NULL,
        last_reviewed_at_ms INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qsc_due_at ON quran_srs_cards(due_at_ms)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qsc_type_page ON quran_srs_cards(card_type, page_number)',
    );
  }

  static Future<void> _createQuranNotesTablesV4(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quran_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah INTEGER NOT NULL,
        ayah INTEGER NOT NULL,
        word_index INTEGER,
        page_number INTEGER NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        body TEXT NOT NULL,
        tags_csv TEXT NOT NULL DEFAULT '',
        color_hex TEXT,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_quran_notes_location ON quran_notes(surah, ayah, word_index)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_quran_notes_updated ON quran_notes(is_pinned DESC, updated_at DESC)',
    );
  }

  static Future<void> _createQuranTafsirPacksTableV5(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quran_tafsir_packs (
        pack_id TEXT PRIMARY KEY,
        name_ar TEXT NOT NULL,
        author_ar TEXT NOT NULL,
        language TEXT NOT NULL DEFAULT 'ar',
        is_bundled INTEGER NOT NULL DEFAULT 0,
        is_installed INTEGER NOT NULL DEFAULT 0,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        sort_order INTEGER NOT NULL DEFAULT 0,
        file_path TEXT,
        size_bytes INTEGER NOT NULL DEFAULT 0,
        version TEXT NOT NULL DEFAULT '1.0',
        source_name TEXT NOT NULL,
        source_url TEXT NOT NULL DEFAULT '',
        license_id TEXT NOT NULL DEFAULT '',
        downloaded_at TEXT
      )
    ''');
  }

  static Future<void> _migrateQuranRiwayahScopeV6(DatabaseExecutor db) async {
    Future<void> addColIfMissing(String table, String colSql) async {
      final info = await db.rawQuery('PRAGMA table_info($table)');
      final hasCol = info.any((r) => r['name'] == 'riwayah_id');
      if (!hasCol) {
        await db.execute('ALTER TABLE $table ADD COLUMN $colSql');
      }
    }

    await addColIfMissing(
      'quran_mistake_history',
      'riwayah_id INTEGER NOT NULL DEFAULT 0',
    );
    await addColIfMissing(
      'quran_srs_cards',
      'riwayah_id INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qmh_riwayah_ts ON quran_mistake_history(riwayah_id, timestamp_ms DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_qsc_riwayah_due ON quran_srs_cards(riwayah_id, due_at_ms)',
    );
  }

  static Future<void> _migrateQuranNotesRiwayahScopeV7(
    DatabaseExecutor db,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info(quran_notes)');
    if (!info.any((r) => r['name'] == 'riwayah_id')) {
      await db.execute(
        'ALTER TABLE quran_notes ADD COLUMN riwayah_id INTEGER NOT NULL DEFAULT 0',
      );
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_quran_notes_riwayah ON quran_notes(riwayah_id, updated_at DESC)',
    );
  }

  Future<void> _seedDefaultsIfNeeded() async {
    final goalsCount = Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM ramadan_goals'),
        ) ??
        0;
    if (goalsCount == 0) {
      for (final g in RamadanContentData.defaultWorshipGoals) {
        await _db.insert('ramadan_goals', {
          'goal_key': g.key,
          'title': g.title,
          'category': g.category,
          'target_count': g.targetCount,
          'enabled': g.enabled ? 1 : 0,
          'sort_order': g.sortOrder,
        });
      }
    }

    final challengesCount = Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM ramadan_challenges'),
        ) ??
        0;
    if (challengesCount == 0) {
      for (final c in RamadanContentData.defaultChallenges) {
        await _db.insert('ramadan_challenges', {
          'id': c.id,
          'title': c.title,
          'target_days': c.targetDays,
          'completed_days_json': jsonEncode(c.completedDays),
          'is_custom': c.isCustom ? 1 : 0,
          'enabled': c.enabled ? 1 : 0,
        });
      }
    }

    final remindersCount = Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM ramadan_reminders'),
        ) ??
        0;
    if (remindersCount == 0) {
      for (final r in RamadanContentData.defaultReminders) {
        await _db.insert('ramadan_reminders', {
          'key': r.key,
          'title': r.title,
          'description': r.description,
          'enabled': r.enabled ? 1 : 0,
          'offset_minutes': r.offsetMinutes,
          'is_relative': r.isRelativeToPrayer ? 1 : 0,
          'sound_name': r.soundName,
        });
      }
    }
  }

  void _notifyChanged() {
    ramadanDataChangedNotifier.value++;
  }

  // ── 1. Settings & Preferences (ramadan_settings) ─────────────────────────────

  Future<String?> getSettingValue(String key) async {
    final rows = await _db.query(
      'ramadan_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSettingValue(String key, String value) async {
    await _db.insert(
      'ramadan_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
  }

  Future<RamadanSettings> getSettings() async {
    final raw = await getSettingValue('core_settings');
    if (raw == null) return const RamadanSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final modeStr = map['modePreference'] as String? ?? 'auto';
      final mode = RamadanModePreference.values.firstWhere(
        (m) => m.name == modeStr,
        orElse: () => RamadanModePreference.auto,
      );
      final seasonStr = map['seasonMode'] as String?;
      final AppSeasonMode? seasonMode = seasonStr == null
          ? null
          : AppSeasonMode.values.firstWhere(
              (m) => m.name == seasonStr,
              orElse: () => AppSeasonMode.auto,
            );
      final rawAdj = (map['prayerAdjustments'] as Map<String, dynamic>?) ?? {};
      final adj = <String, int>{
        'fajr': (rawAdj['fajr'] as num?)?.toInt() ?? 0,
        'sunrise': (rawAdj['sunrise'] as num?)?.toInt() ?? 0,
        'dhuhr': (rawAdj['dhuhr'] as num?)?.toInt() ?? 0,
        'asr': (rawAdj['asr'] as num?)?.toInt() ?? 0,
        'maghrib': (rawAdj['maghrib'] as num?)?.toInt() ?? 0,
        'isha': (rawAdj['isha'] as num?)?.toInt() ?? 0,
      };
      final rawOrder = (map['sectionOrder'] as List?)?.cast<String>() ??
          const ['fasting', 'khatma', 'worship', 'night', 'meals', 'charity', 'challenges'];

      return RamadanSettings(
        modePreference: mode,
        seasonMode: seasonMode,
        cityId: map['cityId'] as String? ?? 'sanaa',
        cityName: map['cityName'] as String? ?? 'صنعاء',
        latitude: (map['latitude'] as num?)?.toDouble() ?? 15.3694,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 44.1910,
        timezoneOffset: (map['timezoneOffset'] as num?)?.toDouble() ?? 3.0,
        calculationMethod: map['calculationMethod'] as String? ?? 'umm_al_qura',
        asrMadhhab: (map['asrMadhhab'] as num?)?.toInt() ?? 1,
        imsakOffsetMinutes: (map['imsakOffsetMinutes'] as num?)?.toInt() ?? 10,
        hijriOffsetDays: (map['hijriOffsetDays'] as num?)?.toInt() ?? 0,
        dashboardStyle: map['dashboardStyle'] as String? ?? 'classic',
        showFastingCard: map['showFastingCard'] as bool? ?? true,
        showKhatmaCard: map['showKhatmaCard'] as bool? ?? true,
        showWorshipCard: map['showWorshipCard'] as bool? ?? true,
        showNightPrayerCard: map['showNightPrayerCard'] as bool? ?? true,
        showMealsCard: map['showMealsCard'] as bool? ?? true,
        showCharityCard: map['showCharityCard'] as bool? ?? true,
        showChallengesCard: map['showChallengesCard'] as bool? ?? true,
        sectionOrder: rawOrder,
        prayerAdjustments: adj,
      );
    } catch (_) {
      return const RamadanSettings();
    }
  }

  Future<void> saveSettings(RamadanSettings s) async {
    final jsonStr = jsonEncode({
      'modePreference': s.modePreference.name,
      'seasonMode': s.effectiveSeasonMode.name,
      'cityId': s.cityId,
      'cityName': s.cityName,
      'latitude': s.latitude,
      'longitude': s.longitude,
      'timezoneOffset': s.timezoneOffset,
      'calculationMethod': s.calculationMethod,
      'asrMadhhab': s.asrMadhhab,
      'imsakOffsetMinutes': s.imsakOffsetMinutes,
      'hijriOffsetDays': s.hijriOffsetDays,
      'dashboardStyle': s.dashboardStyle,
      'showFastingCard': s.showFastingCard,
      'showKhatmaCard': s.showKhatmaCard,
      'showWorshipCard': s.showWorshipCard,
      'showNightPrayerCard': s.showNightPrayerCard,
      'showMealsCard': s.showMealsCard,
      'showCharityCard': s.showCharityCard,
      'showChallengesCard': s.showChallengesCard,
      'sectionOrder': s.sectionOrder,
      'prayerAdjustments': s.prayerAdjustments,
    });
    await setSettingValue('core_settings', jsonStr);
  }

  // ── 2. Fasting Records (fasting_records) ────────────────────────────────────

  Future<Map<int, FastingRecord>> getFastingRecordsForYear(int ramadanYear) async {
    final rows = await _db.query(
      'fasting_records',
      where: 'ramadan_year = ?',
      whereArgs: [ramadanYear],
    );
    final map = <int, FastingRecord>{};
    for (final row in rows) {
      final day = row['day_number'] as int;
      final statusStr = row['status'] as String;
      final status = FastingStatus.values.firstWhere(
        (s) => s.name == statusStr,
        orElse: () => FastingStatus.unselected,
      );
      map[day] = FastingRecord(
        ramadanYear: ramadanYear,
        dayNumber: day,
        status: status,
        excuseNote: row['excuse_note'] as String?,
        updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ?? DateTime.now(),
      );
    }
    return map;
  }

  Future<void> saveFastingRecord(FastingRecord record) async {
    await _db.insert(
      'fasting_records',
      {
        'ramadan_year': record.ramadanYear,
        'day_number': record.dayNumber,
        'status': record.status.name,
        'excuse_note': record.excuseNote,
        'updated_at': record.updatedAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
  }

  // ── 3. Worship Goals & Daily Logs (ramadan_goals, ramadan_worship_logs, ramadan_daily_progress) ──

  Future<List<WorshipGoalItem>> getWorshipGoals({bool onlyEnabled = false}) async {
    final rows = await _db.query(
      'ramadan_goals',
      where: onlyEnabled ? 'enabled = 1' : null,
      orderBy: 'sort_order ASC',
    );
    return rows.map((r) {
      return WorshipGoalItem(
        key: r['goal_key'] as String,
        title: r['title'] as String,
        category: r['category'] as String,
        targetCount: r['target_count'] as int,
        enabled: (r['enabled'] as int) == 1,
        sortOrder: r['sort_order'] as int,
      );
    }).toList();
  }

  Future<void> upsertWorshipGoal(WorshipGoalItem item) async {
    await _db.insert(
      'ramadan_goals',
      {
        'goal_key': item.key,
        'title': item.title,
        'category': item.category,
        'target_count': item.targetCount,
        'enabled': item.enabled ? 1 : 0,
        'sort_order': item.sortOrder,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
  }

  Future<Map<String, WorshipDayLog>> getWorshipLogsForDate(String dateIso) async {
    final rows = await _db.query(
      'ramadan_worship_logs',
      where: 'date_iso = ?',
      whereArgs: [dateIso],
    );
    final map = <String, WorshipDayLog>{};
    for (final r in rows) {
      final key = r['goal_key'] as String;
      map[key] = WorshipDayLog(
        dateIso: dateIso,
        goalKey: key,
        completedCount: r['completed_count'] as int,
        skipped: (r['skipped'] as int) == 1,
      );
    }
    return map;
  }

  Future<void> saveWorshipLog({
    required WorshipDayLog log,
    required int ramadanYear,
    required int dayNumber,
  }) async {
    await _db.insert(
      'ramadan_worship_logs',
      {
        'date_iso': log.dateIso,
        'goal_key': log.goalKey,
        'completed_count': log.completedCount,
        'skipped': log.skipped ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _recalculateDailyProgress(log.dateIso, ramadanYear, dayNumber);
    _notifyChanged();
  }

  /// Syncs goal completions tracked by dedicated screens (e.g. PrayerMonitor
  /// or NightWorship) into `ramadan_worship_logs` so daily completion %
  /// stays accurate without duplicating checkboxes across tabs.
  Future<void> syncExternalGoals({
    required String dateIso,
    required Map<String, int> completedCounts,
    required int ramadanYear,
    required int dayNumber,
    bool notify = false,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    for (final entry in completedCounts.entries) {
      await _db.insert(
        'ramadan_worship_logs',
        {
          'date_iso': dateIso,
          'goal_key': entry.key,
          'completed_count': entry.value,
          'skipped': 0,
          'updated_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await _recalculateDailyProgress(dateIso, ramadanYear, dayNumber);
    if (notify) _notifyChanged();
  }

  Future<void> _recalculateDailyProgress(
    String dateIso,
    int ramadanYear,
    int dayNumber,
  ) async {
    final goals = await getWorshipGoals(onlyEnabled: true);
    final logs = await getWorshipLogsForDate(dateIso);
    double pct = 0.0;
    if (goals.isNotEmpty) {
      int activeCount = 0;
      double totalRatio = 0.0;
      for (final g in goals) {
        final log = logs[g.key];
        if (log != null && log.skipped) continue;
        activeCount++;
        final done = log?.completedCount ?? 0;
        totalRatio += (done / g.targetCount).clamp(0.0, 1.0);
      }
      pct = activeCount > 0 ? (totalRatio / activeCount) : 1.0;
    }

    final existing = await _db.query(
      'ramadan_daily_progress',
      where: 'date_iso = ?',
      whereArgs: [dateIso],
      limit: 1,
    );

    if (existing.isEmpty) {
      await _db.insert('ramadan_daily_progress', {
        'date_iso': dateIso,
        'ramadan_year': ramadanYear,
        'day_number': dayNumber,
        'completion_percent': pct,
        'tarawih_done': 0,
        'tarawih_rakaat': 8,
        'qiyam_done': 0,
        'witr_done': 0,
        'itikaf_done': 0,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } else {
      await _db.update(
        'ramadan_daily_progress',
        {
          'completion_percent': pct,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'date_iso = ?',
        whereArgs: [dateIso],
      );
    }
  }

  Future<double> getDailyCompletionPercent(String dateIso) async {
    final rows = await _db.query(
      'ramadan_daily_progress',
      columns: ['completion_percent'],
      where: 'date_iso = ?',
      whereArgs: [dateIso],
      limit: 1,
    );
    if (rows.isEmpty) return 0.0;
    return (rows.first['completion_percent'] as num).toDouble();
  }

  Future<List<Map<String, dynamic>>> getRecentDailyProgress({int limit = 30}) async {
    return _db.query(
      'ramadan_daily_progress',
      orderBy: 'date_iso DESC',
      limit: limit,
    );
  }

  // ── Night Worship (stored per day in ramadan_daily_progress & ramadan_settings) ──

  Future<NightWorshipRecord> getNightWorship(int ramadanYear, int dayNumber) async {
    final rows = await _db.query(
      'ramadan_daily_progress',
      where: 'ramadan_year = ? AND day_number = ?',
      whereArgs: [ramadanYear, dayNumber],
      limit: 1,
    );
    if (rows.isEmpty) {
      return NightWorshipRecord(ramadanYear: ramadanYear, dayNumber: dayNumber);
    }
    final r = rows.first;
    return NightWorshipRecord(
      ramadanYear: ramadanYear,
      dayNumber: dayNumber,
      tarawihDone: (r['tarawih_done'] as int) == 1,
      tarawihRakaat: r['tarawih_rakaat'] as int,
      qiyamDone: (r['qiyam_done'] as int) == 1,
      witrDone: (r['witr_done'] as int) == 1,
      itikafDone: (r['itikaf_done'] as int) == 1,
    );
  }

  Future<List<NightWorshipRecord>> getAllNightWorshipForYear(int ramadanYear) async {
    final rows = await _db.query(
      'ramadan_daily_progress',
      where: 'ramadan_year = ?',
      whereArgs: [ramadanYear],
      orderBy: 'day_number ASC',
    );
    return rows.map((r) {
      return NightWorshipRecord(
        ramadanYear: ramadanYear,
        dayNumber: r['day_number'] as int,
        tarawihDone: (r['tarawih_done'] as int) == 1,
        tarawihRakaat: r['tarawih_rakaat'] as int,
        qiyamDone: (r['qiyam_done'] as int) == 1,
        witrDone: (r['witr_done'] as int) == 1,
        itikafDone: (r['itikaf_done'] as int) == 1,
      );
    }).toList();
  }

  Future<void> saveNightWorship(String dateIso, NightWorshipRecord record) async {
    final existing = await _db.query(
      'ramadan_daily_progress',
      where: 'date_iso = ?',
      whereArgs: [dateIso],
      limit: 1,
    );

    if (existing.isEmpty) {
      await _db.insert('ramadan_daily_progress', {
        'date_iso': dateIso,
        'ramadan_year': record.ramadanYear,
        'day_number': record.dayNumber,
        'completion_percent': 0.0,
        'tarawih_done': record.tarawihDone ? 1 : 0,
        'tarawih_rakaat': record.tarawihRakaat,
        'qiyam_done': record.qiyamDone ? 1 : 0,
        'witr_done': record.witrDone ? 1 : 0,
        'itikaf_done': record.itikafDone ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } else {
      await _db.update(
        'ramadan_daily_progress',
        {
          'tarawih_done': record.tarawihDone ? 1 : 0,
          'tarawih_rakaat': record.tarawihRakaat,
          'qiyam_done': record.qiyamDone ? 1 : 0,
          'witr_done': record.witrDone ? 1 : 0,
          'itikaf_done': record.itikafDone ? 1 : 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'date_iso = ?',
        whereArgs: [dateIso],
      );
    }
    await syncExternalGoals(
      dateIso: dateIso,
      completedCounts: {
        'tarawih': record.tarawihDone ? 1 : 0,
        'qiyam': record.qiyamDone ? 1 : 0,
        'witr': record.witrDone ? 1 : 0,
      },
      ramadanYear: record.ramadanYear,
      dayNumber: record.dayNumber,
      notify: false,
    );
    _notifyChanged();
  }

  // ── 4. Khatma Plans & Progress (ramadan_khatma_plans, ramadan_khatma_progress) ──

  Future<List<KhatmaPlan>> getKhatmaPlans() async {
    final rows = await _db.query('ramadan_khatma_plans', orderBy: 'id DESC');
    return rows.map((r) {
      final statusStr = r['status'] as String? ?? 'active';
      return KhatmaPlan(
        id: r['id'] as int,
        title: r['title'] as String,
        totalPages: r['total_pages'] as int,
        totalDays: r['total_days'] as int,
        completedPages: r['completed_pages'] as int,
        currentJuz: r['current_juz'] as int,
        lastSurah: r['last_surah'] as String,
        status: KhatmaStatus.values.firstWhere(
          (s) => s.name == statusStr,
          orElse: () => KhatmaStatus.active,
        ),
        reminderTime: r['reminder_time'] as String?,
        createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<int> createKhatmaPlan(KhatmaPlan plan) async {
    final id = await _db.insert('ramadan_khatma_plans', {
      'title': plan.title,
      'total_pages': plan.totalPages,
      'total_days': plan.totalDays,
      'completed_pages': plan.completedPages,
      'current_juz': plan.currentJuz,
      'last_surah': plan.lastSurah,
      'status': plan.status.name,
      'reminder_time': plan.reminderTime,
      'created_at': plan.createdAt.toIso8601String(),
    });
    _notifyChanged();
    return id;
  }

  Future<void> updateKhatmaPlan(KhatmaPlan plan) async {
    if (plan.id == null) return;
    await _db.update(
      'ramadan_khatma_plans',
      {
        'title': plan.title,
        'total_pages': plan.totalPages,
        'total_days': plan.totalDays,
        'completed_pages': plan.completedPages,
        'current_juz': plan.currentJuz,
        'last_surah': plan.lastSurah,
        'status': plan.status.name,
        'reminder_time': plan.reminderTime,
      },
      where: 'id = ?',
      whereArgs: [plan.id],
    );
    _notifyChanged();
  }

  Future<void> logKhatmaReading({
    required int planId,
    required String dateIso,
    required int pagesRead,
    required int newTotalPages,
    required int currentJuz,
    required String lastSurah,
    String? note,
  }) async {
    final plans = await getKhatmaPlans();
    final target = plans.firstWhere((p) => p.id == planId);
    final clampedPages = newTotalPages.clamp(0, target.totalPages);
    final newStatus =
        clampedPages >= target.totalPages ? KhatmaStatus.completed : target.status;

    await _db.insert('ramadan_khatma_progress', {
      'plan_id': planId,
      'date_iso': dateIso,
      'pages_read': pagesRead,
      'new_total_pages': clampedPages,
      'note': note,
      'created_at': DateTime.now().toIso8601String(),
    });

    await _db.update(
      'ramadan_khatma_plans',
      {
        'completed_pages': clampedPages,
        'current_juz': currentJuz.clamp(1, 30),
        'last_surah': lastSurah,
        'status': newStatus.name,
      },
      where: 'id = ?',
      whereArgs: [planId],
    );
    _notifyChanged();
  }

  Future<void> deleteKhatmaPlan(int id) async {
    await _db.delete('ramadan_khatma_progress', where: 'plan_id = ?', whereArgs: [id]);
    await _db.delete('ramadan_khatma_plans', where: 'id = ?', whereArgs: [id]);
    _notifyChanged();
  }

  // ── 5. Meal Logs (ramadan_meal_logs) ────────────────────────────────────────

  Future<MealDayLog> getMealLog(String dateIso) async {
    final rows = await _db.query(
      'ramadan_meal_logs',
      where: 'date_iso = ?',
      whereArgs: [dateIso],
      limit: 1,
    );
    if (rows.isEmpty) return MealDayLog(dateIso: dateIso);
    final r = rows.first;
    final prep = (jsonDecode(r['prep_checked_json'] as String? ?? '[]') as List).cast<String>();
    return MealDayLog(
      dateIso: dateIso,
      suhoorMeal: r['suhoor_meal'] as String?,
      iftarMeal: r['iftar_meal'] as String?,
      waterCups: r['water_cups'] as int? ?? 0,
      notes: r['notes'] as String?,
      prepChecked: prep,
    );
  }

  Future<void> saveMealLog(MealDayLog log) async {
    await _db.insert(
      'ramadan_meal_logs',
      {
        'date_iso': log.dateIso,
        'suhoor_meal': log.suhoorMeal,
        'iftar_meal': log.iftarMeal,
        'water_cups': log.waterCups,
        'notes': log.notes,
        'prep_checked_json': jsonEncode(log.prepChecked),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
  }

  // ── 6. Charity & Zakat (ramadan_charity_records) ────────────────────────────

  Future<List<CharityRecord>> getCharityRecords(int ramadanYear) async {
    final rows = await _db.query(
      'ramadan_charity_records',
      where: 'ramadan_year = ?',
      whereArgs: [ramadanYear],
      orderBy: 'id DESC',
    );
    return rows.map((r) {
      final catStr = r['category'] as String;
      return CharityRecord(
        id: r['id'] as int,
        ramadanYear: ramadanYear,
        dayNumber: r['day_number'] as int,
        amount: (r['amount'] as num).toDouble(),
        category: CharityCategory.values.firstWhere(
          (c) => c.name == catStr,
          orElse: () => CharityCategory.sadaqah,
        ),
        description: r['description'] as String?,
        createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> addCharityRecord(CharityRecord record) async {
    await _db.insert('ramadan_charity_records', {
      'ramadan_year': record.ramadanYear,
      'day_number': record.dayNumber,
      'amount': record.amount,
      'category': record.category.name,
      'description': record.description,
      'created_at': record.createdAt.toIso8601String(),
    });
    _notifyChanged();
  }

  Future<void> deleteCharityRecord(int id) async {
    await _db.delete('ramadan_charity_records', where: 'id = ?', whereArgs: [id]);
    _notifyChanged();
  }

  // ── 7. Challenges (ramadan_challenges) ──────────────────────────────────────

  Future<List<RamadanChallengeItem>> getChallenges() async {
    final rows = await _db.query('ramadan_challenges');
    return rows.map((r) {
      final days = (jsonDecode(r['completed_days_json'] as String? ?? '[]') as List)
          .map((e) => (e as num).toInt())
          .toList();
      return RamadanChallengeItem(
        id: r['id'] as String,
        title: r['title'] as String,
        targetDays: r['target_days'] as int,
        completedDays: days,
        isCustom: (r['is_custom'] as int) == 1,
        enabled: (r['enabled'] as int) == 1,
      );
    }).toList();
  }

  Future<void> saveChallenge(RamadanChallengeItem item) async {
    await _db.insert(
      'ramadan_challenges',
      {
        'id': item.id,
        'title': item.title,
        'target_days': item.targetDays,
        'completed_days_json': jsonEncode(item.completedDays),
        'is_custom': item.isCustom ? 1 : 0,
        'enabled': item.enabled ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
  }

  // ── 8. Reminders (ramadan_reminders) ────────────────────────────────────────

  Future<List<RamadanReminderConfig>> getReminders() async {
    final rows = await _db.query('ramadan_reminders');
    final order = {
      for (int i = 0; i < RamadanContentData.defaultReminders.length; i++)
        RamadanContentData.defaultReminders[i].key: i,
    };
    final list = rows.map((r) {
      return RamadanReminderConfig(
        key: r['key'] as String,
        title: r['title'] as String,
        description: r['description'] as String,
        enabled: (r['enabled'] as int) == 1,
        offsetMinutes: r['offset_minutes'] as int,
        isRelativeToPrayer: (r['is_relative'] as int) == 1,
        soundName: r['sound_name'] as String,
      );
    }).toList();
    list.sort((a, b) => (order[a.key] ?? 999).compareTo(order[b.key] ?? 999));
    return list;
  }

  Future<void> saveReminder(RamadanReminderConfig config) async {
    await _db.insert(
      'ramadan_reminders',
      {
        'key': config.key,
        'title': config.title,
        'description': config.description,
        'enabled': config.enabled ? 1 : 0,
        'offset_minutes': config.offsetMinutes,
        'is_relative': config.isRelativeToPrayer ? 1 : 0,
        'sound_name': config.soundName,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
  }

  // ── 9. Notes & Events (ramadan_notes, ramadan_events) ───────────────────────

  Future<List<RamadanNoteOrEvent>> getNotesAndEvents(int ramadanYear) async {
    final notes = await _db.query(
      'ramadan_notes',
      where: 'ramadan_year = ?',
      whereArgs: [ramadanYear],
      orderBy: 'day_number ASC, id DESC',
    );
    final events = await _db.query(
      'ramadan_events',
      where: 'ramadan_year = ?',
      whereArgs: [ramadanYear],
      orderBy: 'day_number ASC, id DESC',
    );

    final result = <RamadanNoteOrEvent>[];
    for (final n in notes) {
      result.add(RamadanNoteOrEvent(
        id: n['id'] as int,
        ramadanYear: ramadanYear,
        dayNumber: n['day_number'] as int,
        title: n['title'] as String,
        details: n['details'] as String?,
        isEvent: false,
      ));
    }
    for (final e in events) {
      result.add(RamadanNoteOrEvent(
        id: e['id'] as int,
        ramadanYear: ramadanYear,
        dayNumber: e['day_number'] as int,
        title: e['title'] as String,
        details: e['details'] as String?,
        isEvent: true,
        reminderEnabled: (e['reminder_enabled'] as int) == 1,
      ));
    }
    result.sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
    return result;
  }

  Future<void> addNoteOrEvent(RamadanNoteOrEvent item) async {
    final nowIso = DateTime.now().toIso8601String();
    if (item.isEvent) {
      await _db.insert('ramadan_events', {
        'ramadan_year': item.ramadanYear,
        'day_number': item.dayNumber,
        'title': item.title,
        'details': item.details,
        'reminder_enabled': item.reminderEnabled ? 1 : 0,
        'created_at': nowIso,
      });
    } else {
      await _db.insert('ramadan_notes', {
        'ramadan_year': item.ramadanYear,
        'day_number': item.dayNumber,
        'title': item.title,
        'details': item.details,
        'created_at': nowIso,
      });
    }
    _notifyChanged();
  }

  Future<void> deleteNoteOrEvent(int id, {required bool isEvent}) async {
    await _db.delete(
      isEvent ? 'ramadan_events' : 'ramadan_notes',
      where: 'id = ?',
      whereArgs: [id],
    );
    _notifyChanged();
  }

  // ── 10. Backup Export / Import / Full Delete (ramadan_backup_metadata) ──────

  static const List<String> _exportableTables = [
    'ramadan_settings',
    'ramadan_daily_progress',
    'fasting_records',
    'ramadan_worship_logs',
    'ramadan_goals',
    'ramadan_challenges',
    'ramadan_meal_logs',
    'ramadan_khatma_plans',
    'ramadan_khatma_progress',
    'ramadan_charity_records',
    'ramadan_reminders',
    'ramadan_notes',
    'quran_notes',
    'ramadan_events',
  ];

  Future<String> exportBackupJson() async {
    final payload = <String, dynamic>{
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'tables': <String, dynamic>{},
    };
    int count = 0;
    final tablesMap = payload['tables'] as Map<String, dynamic>;
    for (final table in _exportableTables) {
      final rows = await _db.query(table);
      tablesMap[table] = rows;
      count += rows.length;
    }

    await _db.insert('ramadan_backup_metadata', {
      'action_type': 'export',
      'item_count': count,
      'created_at': DateTime.now().toIso8601String(),
    });
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    final tables = decoded['tables'] as Map<String, dynamic>?;
    if (tables == null) {
      throw const FormatException('صيغة النسخة الاحتياطية غير صالحة');
    }

    int importedCount = 0;
    await _db.transaction((txn) async {
      for (final table in _exportableTables) {
        final rows = tables[table] as List?;
        if (rows == null) continue;
        await txn.delete(table);
        for (final row in rows) {
          if (row is Map<String, dynamic>) {
            await txn.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
            importedCount++;
          }
        }
      }
      await txn.insert('ramadan_backup_metadata', {
        'action_type': 'import',
        'item_count': importedCount,
        'created_at': DateTime.now().toIso8601String(),
      });
    });

    await _seedDefaultsIfNeeded();
    if ((decoded['schemaVersion'] as int? ?? 1) < 2) {
      await _migrateRemindersV2(_db);
    }
    _notifyChanged();
    return importedCount;
  }

  Future<List<Map<String, dynamic>>> getBackupMetadata() async {
    return _db.query(
      'ramadan_backup_metadata',
      orderBy: 'id DESC',
      limit: 10,
    );
  }

  Future<void> deleteAllRamadanData() async {
    await _db.transaction((txn) async {
      for (final table in _exportableTables) {
        await txn.delete(table);
      }
      await txn.delete('ramadan_backup_metadata');
    });
    await _seedDefaultsIfNeeded();
    _notifyChanged();
  }

  // ── 11. Dhul-Hijjah & Year-Round Local Tracking ─────────────────────────────

  Future<Set<int>> getDhulHijjahFastingDays(int hijriYear) async {
    final raw = await getSettingValue('dh_fasting_$hijriYear');
    if (raw == null) return <int>{};
    try {
      return (jsonDecode(raw) as List).map((e) => (e as num).toInt()).toSet();
    } catch (_) {
      return <int>{};
    }
  }

  Future<Set<int>> toggleDhulHijjahFastingDay(int hijriYear, int day) async {
    final current = await getDhulHijjahFastingDays(hijriYear);
    if (current.contains(day)) {
      current.remove(day);
    } else {
      current.add(day);
    }
    final sorted = current.toList()..sort();
    await setSettingValue('dh_fasting_$hijriYear', jsonEncode(sorted));
    return current;
  }

  Future<int> getDhulHijjahTakbeerCount(String dateIso) async {
    final raw = await getSettingValue('dh_takbeer_$dateIso');
    return int.tryParse(raw ?? '') ?? 0;
  }

  Future<int> setDhulHijjahTakbeerCount(String dateIso, int count) async {
    final safe = count < 0 ? 0 : count;
    await setSettingValue('dh_takbeer_$dateIso', '$safe');
    return safe;
  }

  Future<Set<String>> getDailyChecklistDone(String namespace, String dateIso) async {
    final raw = await getSettingValue('${namespace}_$dateIso');
    if (raw == null) return <String>{};
    try {
      return (jsonDecode(raw) as List).cast<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<Set<String>> toggleDailyChecklistItem(
    String namespace,
    String dateIso,
    String itemKey,
  ) async {
    final current = await getDailyChecklistDone(namespace, dateIso);
    if (current.contains(itemKey)) {
      current.remove(itemKey);
    } else {
      current.add(itemKey);
    }
    await setSettingValue('${namespace}_$dateIso', jsonEncode(current.toList()));
    return current;
  }

  Future<Set<String>> getVoluntaryFastingDates(String hijriMonthKey) async {
    final raw = await getSettingValue('vol_fasting_$hijriMonthKey');
    if (raw == null) return <String>{};
    try {
      return (jsonDecode(raw) as List).cast<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<Set<String>> toggleVoluntaryFastingDate(
    String hijriMonthKey,
    String dateIso,
  ) async {
    final current = await getVoluntaryFastingDates(hijriMonthKey);
    if (current.contains(dateIso)) {
      current.remove(dateIso);
    } else {
      current.add(dateIso);
    }
    await setSettingValue('vol_fasting_$hijriMonthKey', jsonEncode(current.toList()));
    return current;
  }
}
