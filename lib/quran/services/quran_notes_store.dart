import 'package:flutter/foundation.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber;
import 'package:sqflite/sqflite.dart';
import '../../ramadan/services/ramadan_database.dart';
import '../models/quran_notes_models.dart';

/// Offline SQLite store for personal Quranic notes (`quran_notes` table inside
/// `RamadanDatabase` v4). Supports ayah-level and word-level notes, tags,
/// pinning, search, and automatic backup/restore inclusion.
class QuranNotesStore {
  QuranNotesStore._();

  static final QuranNotesStore instance = QuranNotesStore._();

  /// Incremented on every create/update/delete so UI badges and browsers refresh.
  final ValueNotifier<int> notesChangedNotifier = ValueNotifier<int>(0);

  final Map<String, int> _ayahCounts = {};
  final Map<String, int> _wordCounts = {};

  int cachedNoteCountForAyah(int surah, int ayah) =>
      _ayahCounts['$surah:$ayah'] ?? 0;

  int cachedNoteCountForWord(int surah, int ayah, int wordIndex) =>
      _wordCounts['$surah:$ayah:$wordIndex'] ?? 0;

  /// Loads note counts into memory so UI badges read synchronously without
  /// firing SQLite queries inside widget `build()` methods.
  Future<void> refreshCountsCache() async {
    try {
      final db = await _db();
      final rows = await db.query(
        'quran_notes',
        columns: ['surah', 'ayah', 'word_index'],
      );
      _ayahCounts.clear();
      _wordCounts.clear();
      for (final r in rows) {
        final s = (r['surah'] as num).toInt();
        final a = (r['ayah'] as num).toInt();
        final w = (r['word_index'] as num?)?.toInt();
        final ak = '$s:$a';
        _ayahCounts[ak] = (_ayahCounts[ak] ?? 0) + 1;
        if (w != null) {
          final wk = '$s:$a:$w';
          _wordCounts[wk] = (_wordCounts[wk] ?? 0) + 1;
        }
      }
      _notify();
    } catch (_) {}
  }

  Future<Database> _db() async => (await RamadanDatabase.getInstance()).rawDatabase;

  void _notify() => notesChangedNotifier.value = notesChangedNotifier.value + 1;

  /// Creates a new note or updates an existing one (when [note.id] != null).
  Future<QuranNote> saveNote(QuranNote note) async {
    final trimmedBody = note.body.trim();
    if (trimmedBody.isEmpty) {
      throw ArgumentError('QuranNote body cannot be empty.');
    }
    final db = await _db();
    final now = DateTime.now();
    final page = note.pageNumber > 0
        ? note.pageNumber
        : getPageNumber(note.surah, note.ayah).clamp(1, 604);

    if (note.id == null) {
      final toInsert = note.copyWith(
        pageNumber: page,
        body: trimmedBody,
        createdAt: now,
        updatedAt: now,
      );
      final id = await db.insert('quran_notes', toInsert.toDbRow());
      final ak = '${toInsert.surah}:${toInsert.ayah}';
      _ayahCounts[ak] = (_ayahCounts[ak] ?? 0) + 1;
      if (toInsert.wordIndex != null) {
        final wk = '$ak:${toInsert.wordIndex}';
        _wordCounts[wk] = (_wordCounts[wk] ?? 0) + 1;
      }
      _notify();
      return toInsert.copyWith(id: id);
    }

    final toUpdate = note.copyWith(
      pageNumber: page,
      body: trimmedBody,
      updatedAt: now,
    );
    await db.update(
      'quran_notes',
      toUpdate.toDbRow(),
      where: 'id = ?',
      whereArgs: [note.id],
    );
    _notify();
    return toUpdate;
  }

  Future<void> deleteNote(int id) async {
    final db = await _db();
    await db.delete('quran_notes', where: 'id = ?', whereArgs: [id]);
    await refreshCountsCache();
  }

  Future<QuranNote?> togglePin(QuranNote note) async {
    if (note.id == null) return null;
    return saveNote(note.copyWith(isPinned: !note.isPinned));
  }

  Future<List<QuranNote>> notesForAyah(int surah, int ayah) async {
    final db = await _db();
    final rows = await db.query(
      'quran_notes',
      where: 'surah = ? AND ayah = ?',
      whereArgs: [surah, ayah],
      orderBy: 'is_pinned DESC, updated_at DESC',
    );
    return rows.map(QuranNote.fromDbRow).toList(growable: false);
  }

  Future<List<QuranNote>> notesForWord(int surah, int ayah, int wordIndex) async {
    final db = await _db();
    final rows = await db.query(
      'quran_notes',
      where: 'surah = ? AND ayah = ? AND word_index = ?',
      whereArgs: [surah, ayah, wordIndex],
      orderBy: 'is_pinned DESC, updated_at DESC',
    );
    return rows.map(QuranNote.fromDbRow).toList(growable: false);
  }

  Future<int> noteCountForAyah(int surah, int ayah) async {
    final db = await _db();
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM quran_notes WHERE surah = ? AND ayah = ?',
            [surah, ayah],
          ),
        ) ??
        0;
  }

  Future<int> totalNotesCount() async {
    final db = await _db();
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM quran_notes'),
        ) ??
        0;
  }

  Future<List<QuranNote>> allNotes({int limit = 200}) async {
    final db = await _db();
    final rows = await db.query(
      'quran_notes',
      orderBy: 'is_pinned DESC, updated_at DESC',
      limit: limit,
    );
    return rows.map(QuranNote.fromDbRow).toList(growable: false);
  }

  /// Offline search by text (title/body/tags), optional [tag], and optional [surah].
  Future<List<QuranNote>> searchNotes({
    String query = '',
    String? tag,
    int? surah,
    int limit = 200,
  }) async {
    final db = await _db();
    final whereParts = <String>[];
    final args = <Object?>[];

    final q = query.trim();
    if (q.isNotEmpty) {
      final like = '%$q%';
      whereParts.add('(title LIKE ? OR body LIKE ? OR tags_csv LIKE ?)');
      args.addAll([like, like, like]);
    }
    if (tag != null && tag.trim().isNotEmpty) {
      whereParts.add('(tags_csv = ? OR tags_csv LIKE ? OR tags_csv LIKE ? OR tags_csv LIKE ?)');
      final t = tag.trim();
      args.addAll([t, '$t,%', '%,$t', '%,$t,%']);
    }
    if (surah != null && surah > 0) {
      whereParts.add('surah = ?');
      args.add(surah);
    }

    final rows = await db.query(
      'quran_notes',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'is_pinned DESC, updated_at DESC',
      limit: limit,
    );
    return rows.map(QuranNote.fromDbRow).toList(growable: false);
  }

  /// Returns all unique tags currently used across saved notes (plus defaults).
  Future<List<String>> allUsedTags() async {
    final db = await _db();
    final rows = await db.rawQuery(
      'SELECT DISTINCT tags_csv FROM quran_notes WHERE tags_csv != ""',
    );
    final set = <String>{...kDefaultQuranNoteTags};
    for (final r in rows) {
      final csv = (r['tags_csv'] as String?) ?? '';
      for (final part in csv.split(',')) {
        final t = part.trim();
        if (t.isNotEmpty) set.add(t);
      }
    }
    return set.toList(growable: false);
  }
}
