/// Preset Arabic categories for personal Quranic notes.
const List<String> kDefaultQuranNoteTags = <String>[
  'تدبر',
  'حفظ',
  'فائدة',
  'تجويد',
  'سؤال',
];

/// Personal Quranic note anchored to a stable Mushaf coordinate:
/// - Ayah-level note: [wordIndex] is `null`.
/// - Word-level note: [wordIndex] is a 0-based Uthmani word index.
class QuranNote {
  final int? id;
  final int riwayahId;
  final int surah;
  final int ayah;
  final int? wordIndex;
  final int pageNumber;
  final String title;
  final String body;
  final List<String> tags;
  final String? colorHex;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  const QuranNote({
    this.id,
    this.riwayahId = 0,
    required this.surah,
    required this.ayah,
    this.wordIndex,
    required this.pageNumber,
    this.title = '',
    required this.body,
    this.tags = const [],
    this.colorHex,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isWordLevel => wordIndex != null;
  String get ayahKey => '$surah:$ayah';
  String get locationKey =>
      wordIndex == null ? '$surah:$ayah' : '$surah:$ayah:$wordIndex';

  QuranNote copyWith({
    int? id,
    int? riwayahId,
    int? surah,
    int? ayah,
    int? wordIndex,
    bool clearWordIndex = false,
    int? pageNumber,
    String? title,
    String? body,
    List<String>? tags,
    String? colorHex,
    bool? isPinned,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return QuranNote(
      id: id ?? this.id,
      riwayahId: riwayahId ?? this.riwayahId,
      surah: surah ?? this.surah,
      ayah: ayah ?? this.ayah,
      wordIndex: clearWordIndex ? null : (wordIndex ?? this.wordIndex),
      pageNumber: pageNumber ?? this.pageNumber,
      title: title ?? this.title,
      body: body ?? this.body,
      tags: tags ?? this.tags,
      colorHex: colorHex ?? this.colorHex,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toDbRow() => {
        if (id != null) 'id': id,
        'riwayah_id': riwayahId,
        'surah': surah,
        'ayah': ayah,
        'word_index': wordIndex,
        'page_number': pageNumber,
        'title': title.trim(),
        'body': body.trim(),
        'tags_csv': _encodeTags(tags),
        'color_hex': colorHex,
        'is_pinned': isPinned ? 1 : 0,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory QuranNote.fromDbRow(Map<String, Object?> row) {
    final createdRaw = (row['created_at'] as String?) ?? '';
    final updatedRaw = (row['updated_at'] as String?) ?? createdRaw;
    return QuranNote(
      id: (row['id'] as num?)?.toInt(),
      riwayahId: (row['riwayah_id'] as num?)?.toInt() ?? 0,
      surah: (row['surah'] as num).toInt(),
      ayah: (row['ayah'] as num).toInt(),
      wordIndex: (row['word_index'] as num?)?.toInt(),
      pageNumber: (row['page_number'] as num).toInt(),
      title: (row['title'] as String?) ?? '',
      body: (row['body'] as String?) ?? '',
      tags: _decodeTags((row['tags_csv'] as String?) ?? ''),
      colorHex: row['color_hex'] as String?,
      isPinned: ((row['is_pinned'] as num?)?.toInt() ?? 0) == 1,
      createdAt: DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now(),
      updatedAt: DateTime.tryParse(updatedRaw)?.toLocal() ?? DateTime.now(),
    );
  }

  static String _encodeTags(List<String> tags) {
    final cleaned = <String>{};
    for (final t in tags) {
      final v = t.trim().replaceAll(',', '');
      if (v.isNotEmpty) cleaned.add(v);
    }
    return cleaned.join(',');
  }

  static List<String> _decodeTags(String csv) {
    if (csv.trim().isEmpty) return const [];
    return csv
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}
