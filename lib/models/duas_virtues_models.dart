class HisnDuaItem {
  final int index;
  final String text;
  final int count;
  final String reference;

  const HisnDuaItem({
    required this.index,
    required this.text,
    required this.count,
    required this.reference,
  });

  String favKey(int chapterId) => '$chapterId:$index';

  factory HisnDuaItem.fromJson(Map<String, dynamic> j) => HisnDuaItem(
        index: j['i'] as int,
        text: (j['t'] ?? '') as String,
        count: (j['c'] as int?) ?? 1,
        reference: (j['r'] ?? '') as String,
      );
}

class HisnChapter {
  final int id;
  final String title;
  final String category;
  final List<HisnDuaItem> items;

  const HisnChapter({
    required this.id,
    required this.title,
    required this.category,
    required this.items,
  });

  factory HisnChapter.fromJson(Map<String, dynamic> j) => HisnChapter(
        id: j['id'] as int,
        title: (j['title'] ?? '') as String,
        category: (j['cat'] ?? 'dhikr_general') as String,
        items: [
          for (final x in (j['items'] as List? ?? const []))
            HisnDuaItem.fromJson(x as Map<String, dynamic>),
        ],
      );
}

class HisnData {
  final String source;
  final String dataset;
  final List<HisnChapter> chapters;

  const HisnData({
    required this.source,
    required this.dataset,
    required this.chapters,
  });

  int get totalItems => chapters.fold(0, (s, c) => s + c.items.length);
}

class VirtueHadithItem {
  final String number;
  final String text;
  final String source;
  final String grade;

  const VirtueHadithItem({
    required this.number,
    required this.text,
    required this.source,
    required this.grade,
  });

  String favKey(String collectionId) => '$collectionId:$number';

  factory VirtueHadithItem.fromJson(Map<String, dynamic> j) => VirtueHadithItem(
        number: '${j['n'] ?? ''}',
        text: (j['t'] ?? '') as String,
        source: (j['s'] ?? '') as String,
        grade: (j['g'] ?? '') as String,
      );
}

class VirtueCollection {
  final String id;
  final String title;
  final String subtitle;
  final String source;
  final List<VirtueHadithItem> items;

  const VirtueCollection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.source,
    required this.items,
  });

  factory VirtueCollection.fromJson(Map<String, dynamic> j) => VirtueCollection(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '') as String,
        source: (j['source'] ?? '') as String,
        items: [
          for (final x in (j['items'] as List? ?? const []))
            VirtueHadithItem.fromJson(x as Map<String, dynamic>),
        ],
      );
}

class VirtuesData {
  final String dataset;
  final List<VirtueCollection> collections;

  const VirtuesData({
    required this.dataset,
    required this.collections,
  });

  int get totalHadiths => collections.fold(0, (s, c) => s + c.items.length);
}
