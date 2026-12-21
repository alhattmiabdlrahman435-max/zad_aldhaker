import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A colored tag attached to Section 3 personal ayah notes.
class NahhasNoteTag {
  const NahhasNoteTag({
    required this.id,
    required this.nameAr,
    required this.colorValue,
    this.isDefault = false,
  });

  final String id;
  final String nameAr;
  final int colorValue;
  final bool isDefault;

  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': nameAr,
        'c': colorValue,
        'd': isDefault,
      };

  static NahhasNoteTag fromJson(Map<String, dynamic> j) => NahhasNoteTag(
        id: j['id']?.toString() ?? '',
        nameAr: j['n']?.toString() ?? '',
        colorValue: (j['c'] as num?)?.toInt() ?? 0xFF0F766E,
        isDefault: j['d'] == true,
      );

  static const List<NahhasNoteTag> defaults = [
    NahhasNoteTag(id: 'hifz', nameAr: 'حفظ', colorValue: 0xFF10B981, isDefault: true),
    NahhasNoteTag(id: 'tadabor', nameAr: 'تدبر', colorValue: 0xFF3B82F6, isDefault: true),
    NahhasNoteTag(id: 'revise', nameAr: 'مراجعة', colorValue: 0xFFF59E0B, isDefault: true),
  ];
}

/// A personal note attached to an ayah in Section 3 (with colored tags).
class NahhasAyahNote {
  const NahhasAyahNote({
    required this.id,
    required this.surah,
    required this.ayahKufi,
    required this.ayahMadani,
    required this.pageNumber,
    required this.text,
    required this.tagIds,
    required this.updatedAtMs,
  });

  final String id;
  final int surah;
  final int ayahKufi;
  final int ayahMadani;
  final int pageNumber;
  final String text;
  final List<String> tagIds;
  final int updatedAtMs;

  Map<String, dynamic> toJson() => {
        'id': id,
        's': surah,
        'ak': ayahKufi,
        'am': ayahMadani,
        'p': pageNumber,
        't': text,
        'tags': tagIds,
        'ts': updatedAtMs,
      };

  static NahhasAyahNote fromJson(Map<String, dynamic> j) => NahhasAyahNote(
        id: j['id']?.toString() ?? '',
        surah: (j['s'] as num).toInt(),
        ayahKufi: (j['ak'] as num).toInt(),
        ayahMadani: (j['am'] as num?)?.toInt() ?? (j['ak'] as num).toInt(),
        pageNumber: (j['p'] as num).toInt(),
        text: j['t']?.toString() ?? '',
        tagIds: ((j['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        updatedAtMs: (j['ts'] as num?)?.toInt() ?? 0,
      );
}

/// Persistent local store for Section 3 `[2.2]` Personal Notes & Colored Tags.
class NahhasNotesStore extends ChangeNotifier {
  NahhasNotesStore._();
  static final NahhasNotesStore instance = NahhasNotesStore._();

  static const _kNotesKey = 'nahhas_personal_notes_v1';
  static const _kTagsKey = 'nahhas_note_tags_v1';

  bool _loaded = false;
  List<NahhasNoteTag> _tags = List.of(NahhasNoteTag.defaults);
  List<NahhasAyahNote> _notes = [];

  List<NahhasNoteTag> get tags => List.unmodifiable(_tags);
  List<NahhasAyahNote> get notes => List.unmodifiable(_notes);

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final tagsRaw = prefs.getString(_kTagsKey);
      if (tagsRaw != null) {
        final decoded = (jsonDecode(tagsRaw) as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(NahhasNoteTag.fromJson)
            .where((t) => t.id.isNotEmpty)
            .toList();
        if (decoded.isNotEmpty) _tags = decoded;
      }
      final notesRaw = prefs.getString(_kNotesKey);
      if (notesRaw != null) {
        _notes = (jsonDecode(notesRaw) as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(NahhasAyahNote.fromJson)
            .toList();
      }
      notifyListeners();
    } catch (_) {}
  }

  NahhasNoteTag? tagById(String id) {
    for (final t in _tags) {
      if (t.id == id) return t;
    }
    return null;
  }

  NahhasAyahNote? noteForAyah(int surah, int ayahKufi) {
    for (final n in _notes) {
      if (n.surah == surah && n.ayahKufi == ayahKufi) return n;
    }
    return null;
  }

  List<NahhasAyahNote> filterNotes({String query = '', String? tagId}) {
    final q = query.trim().toLowerCase();
    return _notes.where((n) {
      if (tagId != null && !n.tagIds.contains(tagId)) return false;
      if (q.isNotEmpty && !n.text.toLowerCase().contains(q)) return false;
      return true;
    }).toList(growable: false)
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
  }

  Future<void> saveNote(NahhasAyahNote note) async {
    await ensureLoaded();
    _notes.removeWhere((n) => n.id == note.id || (n.surah == note.surah && n.ayahKufi == note.ayahKufi));
    _notes.add(note);
    notifyListeners();
    await _persistNotes();
  }

  Future<void> deleteNote(String id) async {
    await ensureLoaded();
    _notes.removeWhere((n) => n.id == id);
    notifyListeners();
    await _persistNotes();
  }

  Future<NahhasNoteTag> addCustomTag(String nameAr, int colorValue) async {
    await ensureLoaded();
    final tag = NahhasNoteTag(
      id: 'tag_${DateTime.now().millisecondsSinceEpoch}',
      nameAr: nameAr.trim(),
      colorValue: colorValue,
    );
    _tags = [..._tags, tag];
    notifyListeners();
    await _persistTags();
    return tag;
  }

  Future<void> deleteTag(String tagId) async {
    await ensureLoaded();
    _tags = _tags.where((t) => t.id != tagId || t.isDefault).toList();
    _notes = _notes
        .map((n) => NahhasAyahNote(
              id: n.id,
              surah: n.surah,
              ayahKufi: n.ayahKufi,
              ayahMadani: n.ayahMadani,
              pageNumber: n.pageNumber,
              text: n.text,
              tagIds: n.tagIds.where((id) => id != tagId).toList(),
              updatedAtMs: n.updatedAtMs,
            ))
        .toList();
    notifyListeners();
    await _persistTags();
    await _persistNotes();
  }

  Future<void> _persistNotes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kNotesKey, jsonEncode(_notes.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> _persistTags() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kTagsKey, jsonEncode(_tags.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }
}
