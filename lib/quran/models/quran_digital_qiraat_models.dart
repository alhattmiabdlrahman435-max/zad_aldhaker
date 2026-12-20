/// Digital 604-page Mushaf data models for Section 3 (extensible across KFGQPC
/// Riwayat: Qaloon, Warsh, Shubah, Douri, Sousi, Bazzi, Qunbul).
class DigitalQiraatAyah {
  const DigitalQiraatAyah({
    required this.number,
    required this.text,
    required this.noteIds,
  });

  final int number;
  final String text;
  final List<String> noteIds;

  factory DigitalQiraatAyah.fromJson(Map<String, dynamic> j) =>
      DigitalQiraatAyah(
        number: (j['n'] as num).toInt(),
        text: (j['t'] as String?) ?? '',
        noteIds: ((j['note_ids'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
      );
}

class DigitalQiraatSurahBlock {
  const DigitalQiraatSurahBlock({
    required this.surah,
    required this.name,
    required this.isStart,
    required this.ayahs,
  });

  final int surah;
  final String name;
  final bool isStart;
  final List<DigitalQiraatAyah> ayahs;

  factory DigitalQiraatSurahBlock.fromJson(Map<String, dynamic> j) =>
      DigitalQiraatSurahBlock(
        surah: (j['surah'] as num).toInt(),
        name: (j['name'] as String?) ?? '',
        isStart: (j['is_start'] as bool?) ?? false,
        ayahs: ((j['ayahs'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => DigitalQiraatAyah.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false),
      );
}

class DigitalQiraatPage {
  const DigitalQiraatPage({
    required this.page,
    required this.jozz,
    required this.blocks,
    required this.footnoteIds,
  });

  final int page;
  final int jozz;
  final List<DigitalQiraatSurahBlock> blocks;
  final List<String> footnoteIds;

  factory DigitalQiraatPage.fromJson(Map<String, dynamic> j) =>
      DigitalQiraatPage(
        page: (j['page'] as num).toInt(),
        jozz: (j['jozz'] as num?)?.toInt() ?? 1,
        blocks: ((j['blocks'] as List?) ?? const [])
            .whereType<Map>()
            .map(
              (e) =>
                  DigitalQiraatSurahBlock.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false),
        footnoteIds: ((j['footnote_ids'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
      );
}

class DigitalQiraatSurahEntry {
  const DigitalQiraatSurahEntry({
    required this.number,
    required this.name,
    required this.ayahCount,
    required this.firstPage,
    required this.ayahPages,
  });

  final int number;
  final String name;
  final int ayahCount;
  final int firstPage;
  final Map<int, int> ayahPages;

  int pageForAyah(int ayah) {
    final direct = ayahPages[ayah];
    if (direct != null) return direct;
    if (ayahPages.isEmpty) return firstPage;
    int bestAyah = -1;
    int bestPage = firstPage;
    for (final e in ayahPages.entries) {
      if (e.key <= ayah && e.key > bestAyah) {
        bestAyah = e.key;
        bestPage = e.value;
      }
    }
    return bestPage;
  }

  factory DigitalQiraatSurahEntry.fromJson(Map<String, dynamic> j) {
    final rawMap = (j['ayah_pages'] as Map?) ?? const {};
    final map = <int, int>{};
    rawMap.forEach((k, v) {
      final key = int.tryParse(k.toString());
      if (key != null && v is num) map[key] = v.toInt();
    });
    return DigitalQiraatSurahEntry(
      number: (j['n'] as num).toInt(),
      name: (j['name'] as String?) ?? '',
      ayahCount: (j['ayah_count'] as num?)?.toInt() ?? 0,
      firstPage: (j['page'] as num?)?.toInt() ?? 1,
      ayahPages: map,
    );
  }
}

class DigitalQiraatMushafData {
  DigitalQiraatMushafData({
    required this.title,
    required this.riwaya,
    required this.totalPages,
    required this.pages,
    required this.surahs,
  });

  final String title;
  final String riwaya;
  final int totalPages;
  final List<DigitalQiraatPage> pages;
  final List<DigitalQiraatSurahEntry> surahs;

  DigitalQiraatPage pageByNumber(int pageNumber) {
    final idx = (pageNumber - 1).clamp(0, pages.length - 1);
    return pages[idx];
  }

  DigitalQiraatSurahEntry? surahByNumber(int surah) {
    if (surah < 1 || surah > surahs.length) return null;
    final direct = surahs[surah - 1];
    if (direct.number == surah) return direct;
    for (final s in surahs) {
      if (s.number == surah) return s;
    }
    return null;
  }

  int pageForSurahAyah(int surah, int ayah) {
    final s = surahByNumber(surah);
    if (s == null) return 1;
    return s.pageForAyah(ayah).clamp(1, totalPages);
  }

  factory DigitalQiraatMushafData.fromJson(Map<String, dynamic> j) =>
      DigitalQiraatMushafData(
        title: (j['title'] as String?) ?? 'مصحف قالون من الشاطبية والطيبة',
        riwaya: (j['riwaya'] as String?) ?? 'قالون عن نافع',
        totalPages: (j['total_pages'] as num?)?.toInt() ?? 604,
        pages: ((j['pages'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => DigitalQiraatPage.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false),
        surahs: ((j['surahs'] as List?) ?? const [])
            .whereType<Map>()
            .map(
              (e) => DigitalQiraatSurahEntry.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false),
      );
}
