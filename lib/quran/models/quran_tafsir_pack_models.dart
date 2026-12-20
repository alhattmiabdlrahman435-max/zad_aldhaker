import 'quran_tafsir_catalog.dart';

export 'quran_tafsir_catalog.dart' show kDefaultTafsirCatalog;

/// Categories for organizing the offline Tafsir & Classical I'rab Library.
class TafsirCategory {
  static const String all = 'الكل';
  static const String mathur = 'بالمأثور';
  static const String fiqhi = 'فقهي';
  static const String linguistic = 'لغوي وبلاغي';
  static const String concise = 'مختصر';
  static const String educational = 'تربوي وتدبري';
  static const String contemporary = 'معاصر';
  static const String irabAndSciences = 'إعراب وعلوم';

  static const List<String> allCategories = [
    all,
    mathur,
    fiqhi,
    linguistic,
    irabAndSciences,
    concise,
    educational,
    contemporary,
  ];
}

/// Metadata for a built-in or downloadable offline Tafsir / I'rab pack stored
/// in `quran_tafsir_packs` (`RamadanDatabase` v5).
class QuranTafsirPack {
  final String packId;
  final String nameAr;
  final String authorAr;
  final String category;
  final String descriptionAr;
  final String language;
  final bool isBundled;
  final bool isInstalled;
  final bool isEnabled;
  final int sortOrder;
  final String? filePath;
  final int sizeBytes;
  final int expectedAyahCount;
  final String version;
  final String sourceName;
  final String sourceUrl;
  final String originalTextStatus;
  final String licenseId;
  final String? repoSubPath;
  final String? directDumpUrl;
  final int? expectedUniqueBlocks;
  final DateTime? downloadedAt;

  const QuranTafsirPack({
    required this.packId,
    required this.nameAr,
    required this.authorAr,
    this.category = TafsirCategory.concise,
    this.descriptionAr = '',
    this.language = 'ar',
    required this.isBundled,
    required this.isInstalled,
    required this.isEnabled,
    required this.sortOrder,
    this.filePath,
    required this.sizeBytes,
    this.expectedAyahCount = 6236,
    required this.version,
    required this.sourceName,
    this.sourceUrl = '',
    this.originalTextStatus = '',
    this.licenseId = '',
    this.repoSubPath,
    this.directDumpUrl,
    this.expectedUniqueBlocks,
    this.downloadedAt,
  });

  QuranTafsirPack copyWith({
    bool? isInstalled,
    bool? isEnabled,
    int? sortOrder,
    String? filePath,
    bool clearFilePath = false,
    int? sizeBytes,
    DateTime? downloadedAt,
    bool clearDownloadedAt = false,
  }) {
    return QuranTafsirPack(
      packId: packId,
      nameAr: nameAr,
      authorAr: authorAr,
      category: category,
      descriptionAr: descriptionAr,
      language: language,
      isBundled: isBundled,
      isInstalled: isInstalled ?? this.isInstalled,
      isEnabled: isEnabled ?? this.isEnabled,
      sortOrder: sortOrder ?? this.sortOrder,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      sizeBytes: sizeBytes ?? this.sizeBytes,
      expectedAyahCount: expectedAyahCount,
      version: version,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      originalTextStatus: originalTextStatus,
      licenseId: licenseId,
      repoSubPath: repoSubPath,
      directDumpUrl: directDumpUrl,
      expectedUniqueBlocks: expectedUniqueBlocks,
      downloadedAt:
          clearDownloadedAt ? null : (downloadedAt ?? this.downloadedAt),
    );
  }

  Map<String, Object?> toDbRow() => {
        'pack_id': packId,
        'name_ar': nameAr,
        'author_ar': authorAr,
        'language': language,
        'is_bundled': isBundled ? 1 : 0,
        'is_installed': isInstalled ? 1 : 0,
        'is_enabled': isEnabled ? 1 : 0,
        'sort_order': sortOrder,
        'file_path': filePath,
        'size_bytes': sizeBytes,
        'version': version,
        'source_name': sourceName,
        'source_url': sourceUrl,
        'license_id': licenseId,
        'downloaded_at': downloadedAt?.toUtc().toIso8601String(),
      };

  static QuranTafsirPack? catalogMeta(String packId) {
    for (final p in kDefaultTafsirCatalog) {
      if (p.packId == packId) return p;
    }
    return null;
  }

  factory QuranTafsirPack.fromDbRow(Map<String, Object?> row) {
    final id = (row['pack_id'] as String?) ?? '';
    final meta = catalogMeta(id);
    return QuranTafsirPack(
      packId: id,
      nameAr: meta?.nameAr ?? (row['name_ar'] as String?) ?? '',
      authorAr: meta?.authorAr ?? (row['author_ar'] as String?) ?? '',
      category: meta?.category ?? TafsirCategory.concise,
      descriptionAr: meta?.descriptionAr ?? '',
      language: (row['language'] as String?) ?? 'ar',
      isBundled: ((row['is_bundled'] as num?)?.toInt() ?? 0) == 1,
      isInstalled: ((row['is_installed'] as num?)?.toInt() ?? 0) == 1,
      isEnabled: ((row['is_enabled'] as num?)?.toInt() ?? 0) == 1,
      sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
      filePath: row['file_path'] as String?,
      sizeBytes: (row['size_bytes'] as num?)?.toInt() ?? 0,
      expectedAyahCount: meta?.expectedAyahCount ?? 6236,
      version: (row['version'] as String?) ?? '1.0',
      sourceName: meta?.sourceName ?? (row['source_name'] as String?) ?? '',
      sourceUrl: meta?.sourceUrl ?? (row['source_url'] as String?) ?? '',
      originalTextStatus: meta?.originalTextStatus ?? '',
      licenseId: meta?.licenseId ?? (row['license_id'] as String?) ?? '',
      repoSubPath: meta?.repoSubPath,
      directDumpUrl: meta?.directDumpUrl,
      expectedUniqueBlocks: meta?.expectedUniqueBlocks,
      downloadedAt: row['downloaded_at'] is String
          ? DateTime.tryParse(row['downloaded_at'] as String)
          : null,
    );
  }
}

/// Offline full-text search hit inside an installed Tafsir pack.
class TafsirSearchHit {
  final String packId;
  final String packNameAr;
  final int surah;
  final int ayah;
  final int pageNumber;
  final String snippet;

  const TafsirSearchHit({
    required this.packId,
    required this.packNameAr,
    required this.surah,
    required this.ayah,
    required this.pageNumber,
    required this.snippet,
  });
}

/// Resolution status for an ayah inside an installed offline Tafsir/I'rab pack.
enum TafsirEntryStatus {
  standalone,
  merged,
  notCovered,
  corrupt,
}

/// Resolved ayah entry including explicit merged-ayah range metadata when present.
class QuranTafsirEntry {
  final TafsirEntryStatus status;
  final String? text;
  final String? mergedRange; // e.g. '2..3' or '35..36' (surah-local ayahs)
  final bool isLegacyFormat;

  const QuranTafsirEntry({
    required this.status,
    this.text,
    this.mergedRange,
    this.isLegacyFormat = false,
  });

  bool get hasText => text != null && text!.isNotEmpty;
}

/// In-memory & serialized representation of a local offline pack supporting
/// both legacy `v1` (`map`) and deduplicated `quranpedia_v2` (`blocks/refs/ranges`).
class DecodedTafsirPackData {
  final String format; // 'v1' | 'quranpedia_v2'
  final List<String> blocks;
  final Map<String, int> refs;
  final Map<String, String> ranges;
  final Map<String, String> legacyMap;

  const DecodedTafsirPackData({
    required this.format,
    this.blocks = const [],
    this.refs = const {},
    this.ranges = const {},
    this.legacyMap = const {},
  });

  bool get isV2 => format == 'quranpedia_v2';
  int get coveredAyahCount => isV2 ? refs.length : legacyMap.length;
  int get uniqueBlockCount => isV2 ? blocks.length : legacyMap.length;

  QuranTafsirEntry lookup(int surah, int ayah, {bool expectV2 = false}) {
    final key = '$surah:$ayah';
    if (isV2) {
      final idx = refs[key];
      if (idx == null || idx < 0 || idx >= blocks.length) {
        return const QuranTafsirEntry(status: TafsirEntryStatus.notCovered);
      }
      final txt = blocks[idx];
      final range = ranges[key];
      return QuranTafsirEntry(
        status: range != null
            ? TafsirEntryStatus.merged
            : TafsirEntryStatus.standalone,
        text: txt,
        mergedRange: range,
      );
    }
    final txt = legacyMap[key];
    if (txt == null || txt.isEmpty) {
      return QuranTafsirEntry(
        status: TafsirEntryStatus.notCovered,
        isLegacyFormat: expectV2,
      );
    }
    return QuranTafsirEntry(
      status: TafsirEntryStatus.standalone,
      text: txt,
      isLegacyFormat: expectV2,
    );
  }
}
