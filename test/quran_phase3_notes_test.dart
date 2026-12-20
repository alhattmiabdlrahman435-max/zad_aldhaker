import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/models/quran_notes_models.dart';
import 'package:zad_aldhaker/quran/services/quran_notes_store.dart';
import 'package:zad_aldhaker/ramadan/services/ramadan_database.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  late RamadanDatabase db;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('zad_phase3_notes_');
    db = await RamadanDatabase.openInMemoryForTest(factory);
    RamadanDatabase.setInstanceForTest(db);
  });

  tearDown(() async {
    RamadanDatabase.setInstanceForTest(null);
    await db.rawDatabase.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Stage 3.1: Ayah-level & word-level CRUD, pinning, tag filter, and text search', () async {
    final store = QuranNotesStore.instance;
    final now = DateTime.now();

    final n1 = await store.saveNote(
      QuranNote(
        surah: 2,
        ayah: 255,
        pageNumber: 42,
        title: 'آية الكرسي',
        body: 'أعظم آية في كتاب الله وفيها أسماء الله الحسنى.',
        tags: const ['تدبر', 'فائدة'],
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(n1.id, isNotNull);
    expect(n1.isWordLevel, isFalse);

    final n2 = await store.saveNote(
      QuranNote(
        surah: 2,
        ayah: 255,
        wordIndex: 4,
        pageNumber: 42,
        title: 'القيوم',
        body: 'القائم بنفسه المقيم لغيره.',
        tags: const ['حفظ', 'تدبر'],
        isPinned: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(n2.id, isNotNull);
    expect(n2.isWordLevel, isTrue);

    // Pinned note appears first
    final ayahNotes = await store.notesForAyah(2, 255);
    expect(ayahNotes.length, 2);
    expect(ayahNotes.first.id, n2.id);

    // Word-level lookup
    final wordNotes = await store.notesForWord(2, 255, 4);
    expect(wordNotes.length, 1);
    expect(wordNotes.first.title, 'القيوم');

    // Tag & text search
    final hifzNotes = await store.searchNotes(tag: 'حفظ');
    expect(hifzNotes.length, 1);
    expect(hifzNotes.first.id, n2.id);

    final queryNotes = await store.searchNotes(query: 'أسماء الله');
    expect(queryNotes.length, 1);
    expect(queryNotes.first.id, n1.id);

    // Update & delete
    final updated = await store.saveNote(n1.copyWith(body: 'تحديث التدبر'));
    expect(updated.body, 'تحديث التدبر');
    await store.deleteNote(n2.id!);
    expect(await store.noteCountForAyah(2, 255), 1);
  });

  test('Stage 3.1: Notes persist across SQLite restart and export into backup JSON', () async {
    final dbPath = '${tempDir.path}/notes_restart.db';
    final fileDb1 = await RamadanDatabase.openFileForTest(factory, dbPath);
    RamadanDatabase.setInstanceForTest(fileDb1);

    final now = DateTime.now();
    await QuranNotesStore.instance.saveNote(
      QuranNote(
        surah: 1,
        ayah: 1,
        pageNumber: 1,
        title: 'البسملة',
        body: 'الاستعانة بالله في كل أمر.',
        tags: const ['تدبر'],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final backupJson = await fileDb1.exportBackupJson();
    final decoded = jsonDecode(backupJson) as Map<String, dynamic>;
    final tables = decoded['tables'] as Map<String, dynamic>;
    expect((tables['quran_notes'] as List).length, 1);

    await fileDb1.rawDatabase.close();

    // Reopen same SQLite file -> note persists
    final fileDb2 = await RamadanDatabase.openFileForTest(factory, dbPath);
    RamadanDatabase.setInstanceForTest(fileDb2);
    final persisted = await QuranNotesStore.instance.allNotes();
    expect(persisted.length, 1);
    expect(persisted.first.title, 'البسملة');
    await fileDb2.rawDatabase.close();
  });
}
