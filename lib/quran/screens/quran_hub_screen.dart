import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../ramadan/models/ramadan_models.dart';
import '../../ramadan/screens/ramadan_khatma_screen.dart';
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_storage_service.dart';
import '../services/quran_tafsir_service.dart';
import '../widgets/sanaa_mushaf_chrome.dart';
import 'mushaf_reader_screen.dart';

/// Complete offline Quran entry hub providing direct resume into the 604-page
/// Madinah Mushaf, full 114-Surah index with revelation & Tafsir metadata,
/// 30-Juz & 240-Quarter navigation, saved bookmarks, and full-Quran search.
class QuranHubScreen extends StatefulWidget {
  final int initialTab;

  const QuranHubScreen({super.key, this.initialTab = 0});

  @override
  State<QuranHubScreen> createState() => _QuranHubScreenState();
}

class _QuranHubScreenState extends State<QuranHubScreen> {
  late int _tabIndex;
  QuranReaderSettings _settings = const QuranReaderSettings();
  List<QuranBookmark> _bookmarks = const [];
  KhatmaPlan? _activeKhatma;
  bool _loading = true;

  String _surahQuery = '';
  final TextEditingController _surahSearchCtrl = TextEditingController();
  final TextEditingController _quranSearchCtrl = TextEditingController();
  bool _exactSearch = false;
  int _searchOccurrences = 0;
  List<Map<String, dynamic>> _searchResults = const [];

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 3);
    QuranStorageService.quranDataChangedNotifier.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    QuranStorageService.quranDataChangedNotifier.removeListener(_reload);
    _surahSearchCtrl.dispose();
    _quranSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final results = await Future.wait<dynamic>([
      QuranStorageService.loadSettings(),
      QuranStorageService.loadBookmarks(),
      QuranStorageService.getActiveKhatma(),
    ]);
    final settings = results[0] as QuranReaderSettings;
    final bookmarks = results[1] as List<QuranBookmark>;
    final khatma = results[2] as KhatmaPlan?;
    try {
      setMushafEdition(settings.edition);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _bookmarks = bookmarks;
      _activeKhatma = khatma;
      _loading = false;
    });
  }

  Future<void> _openMushaf({
    int? page,
    int? surah,
    int? highlightSurah,
    int? highlightAyah,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MushafReaderScreen(
          initialPage: page,
          initialSurah: surah,
          highlightSurah: highlightSurah,
          highlightAyah: highlightAyah,
        ),
      ),
    );
    _reload();
  }

  Future<void> _openKhatma() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RamadanKhatmaScreen()),
    );
    _reload();
  }

  static String _stripAr(String input) =>
      QuranSurahMetadata.normalizeArabicForSearch(input);

  void _runQuranSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _searchOccurrences = 0;
        _searchResults = const [];
      });
      return;
    }
    final res = searchWords(trimmed, limit: 80, exactMatch: _exactSearch);
    final raw = (res['result'] as List?) ?? const [];
    setState(() {
      _searchOccurrences = (res['occurences'] as int?) ?? raw.length;
      _searchResults =
          raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final cardColor = isDark ? AppColors.darkSurface : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: const Text(
            'القرآن الكريم',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          centerTitle: true,
          backgroundColor: bg,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'دليل التجويد',
              onPressed: () => showTajweedGuideSheet(context),
              icon: const Icon(CupertinoIcons.info_circle),
            ),
            IconButton(
              tooltip: 'فتح المصحف',
              onPressed: () => _openMushaf(page: _settings.lastPage),
              icon: const Icon(CupertinoIcons.book_fill),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CupertinoActivityIndicator())
            : RefreshIndicator(
                onRefresh: _reload,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeroResumeCard(isDark),
                      const SizedBox(height: 14),
                      CupertinoSlidingSegmentedControl<int>(
                        groupValue: _tabIndex,
                        thumbColor: isDark
                            ? const Color(0xFF212E29)
                            : Colors.white,
                        backgroundColor: isDark
                            ? AppColors.darkSurface
                            : AppColors.accent.withValues(alpha: 0.14),
                        children: {
                          0: _buildTabLabel('السور', _tabIndex == 0),
                          1: _buildTabLabel('الأجزاء', _tabIndex == 1),
                          2: _buildTabLabel(
                            'العلامات (${toArabicIndicDigits(_bookmarks.length)})',
                            _tabIndex == 2,
                          ),
                          3: _buildTabLabel('البحث', _tabIndex == 3),
                        },
                        onValueChanged: (val) {
                          if (val != null) setState(() => _tabIndex = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      switch (_tabIndex) {
                        0 => _buildSurahsTab(cardColor, textColor, mutedColor),
                        1 => _buildJuzsTab(cardColor, textColor, mutedColor),
                        2 => _buildBookmarksTab(
                          cardColor,
                          textColor,
                          mutedColor,
                        ),
                        _ => _buildSearchTab(cardColor, textColor, mutedColor),
                      },
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTabLabel(String text, bool selected) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildHeroResumeCard(bool isDark) {
    final lastSurahName = QuranSurahMetadata.nameAr(_settings.lastSurah);
    final lastJuz = getCurrentJuzNumberForPage(_settings.lastPage);
    final progress = (_settings.lastPage / totalPagesCount).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: isDark
              ? [const Color(0xFF173D31), const Color(0xFF0E261E)]
              : [AppColors.primary, AppColors.secondary],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.45),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'مصحف المدينة النبوية • بدون إنترنت',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                _settings.edition == MushafEdition.edition2003
                    ? 'طبعة ١٤٢٣هـ'
                    : 'طبعة ١٤٠٥هـ',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'متابعة القراءة: سورة $lastSurahName',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'صفحة ${toArabicIndicDigits(_settings.lastPage)} من ${toArabicIndicDigits(totalPagesCount)} • الجزء ${toArabicIndicDigits(lastJuz)}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: const Color(0xFF19140E),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _openMushaf(page: _settings.lastPage),
                  icon: const Icon(CupertinoIcons.book_fill, size: 18),
                  label: const Text(
                    'فتح المصحف الكامل',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.42),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _openKhatma,
                  icon: const Icon(CupertinoIcons.bookmark_fill, size: 16),
                  label: Text(
                    _activeKhatma != null
                        ? '${(_activeKhatma!.completionPercent * 100).round()}% ختمة'
                        : 'الختمة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSurahsTab(Color cardColor, Color textColor, Color mutedColor) {
    final q = _stripAr(_surahQuery);
    final filtered = surah.where((s) {
      if (q.isEmpty) return true;
      final id = s['id'] as int;
      final idStr = '$id';
      final ar = _stripAr(QuranSurahMetadata.nameAr(id));
      final rawAr = _stripAr(s['arabic'] as String? ?? '');
      final en = (s['name'] as String? ?? '').toLowerCase();
      return ar.contains(q) ||
          rawAr.contains(q) ||
          idStr == q ||
          en.contains(q.toLowerCase());
    }).toList();

    return Column(
      children: [
        TextField(
          controller: _surahSearchCtrl,
          onChanged: (v) => setState(() => _surahQuery = v),
          decoration: InputDecoration(
            hintText: 'ابحث باسم السورة أو رقمها (١ - ١١٤)...',
            prefixIcon: const Icon(CupertinoIcons.search),
            suffixIcon: _surahQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _surahSearchCtrl.clear();
                      setState(() => _surahQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: cardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.accent.withValues(alpha: 0.25),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.accent.withValues(alpha: 0.22),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, idx) {
            final s = filtered[idx];
            final id = s['id'] as int;
            final ayahCount = s['aya'] as int;
            final isMakkah = QuranSurahMetadata.isMakkah(id);
            final startPage = getPageNumber(id, 1);
            final startJuz = getJuzNumber(id, 1);
            final isCurrent = id == _settings.lastSurah;

            return Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isCurrent
                      ? AppColors.primary
                      : AppColors.accent.withValues(alpha: 0.22),
                  width: isCurrent ? 1.4 : 1,
                ),
              ),
              child: ListTile(
                onTap: () => _openMushaf(surah: id, page: startPage),
                leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? AppColors.primary
                        : AppColors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    toArabicIndicDigits(id),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: isCurrent ? Colors.white : AppColors.accent,
                    ),
                  ),
                ),
                title: Text(
                  'سورة ${QuranSurahMetadata.nameAr(id)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: textColor,
                  ),
                ),
                subtitle: Text(
                  '${isMakkah ? 'مكية' : 'مدنية'} • ${toArabicIndicDigits(ayahCount)} ${QuranSurahMetadata.ayahUnit(ayahCount)} • الجزء ${toArabicIndicDigits(startJuz)}',
                  style: TextStyle(fontSize: 12, color: mutedColor),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'ص ${toArabicIndicDigits(startPage)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'تعريف السورة وفضلها',
                      icon: const Icon(
                        CupertinoIcons.info_circle,
                        size: 20,
                        color: AppColors.accent,
                      ),
                      onPressed: () => showSurahInfoSheet(context, id),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildJuzsTab(Color cardColor, Color textColor, Color mutedColor) {
    const quarterNames = ['بداية الحزب', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع الحزب'];

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: juz.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final j = juz[idx];
        final juzId = j['id'] as int;
        final verses = j['verses'] as Map<dynamic, dynamic>;
        final firstSurah = verses.keys.first as int;
        final firstRange = verses[firstSurah] as List<dynamic>;
        final firstAyah = firstRange.first as int;
        final startPage = getPageNumber(firstSurah, firstAyah);
        final startQuarterIdx = (juzId - 1) * 8;

        return Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.24),
            ),
          ),
          child: ExpansionTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            collapsedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.14),
              child: Text(
                toArabicIndicDigits(juzId),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
            title: Text(
              'الجزء ${toArabicIndicDigits(juzId)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            subtitle: Text(
              'يبدأ بسورة ${QuranSurahMetadata.nameAr(firstSurah)} (${toArabicIndicDigits(firstAyah)}) • ص ${toArabicIndicDigits(startPage)}',
              style: TextStyle(fontSize: 12, color: mutedColor),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  onPressed: () => _openMushaf(
                    page: startPage,
                    highlightSurah: firstSurah,
                    highlightAyah: firstAyah,
                  ),
                  icon: const Icon(CupertinoIcons.book_fill, size: 17),
                  label: Text('فتح بداية الجزء ${toArabicIndicDigits(juzId)}'),
                ),
              ),
              const SizedBox(height: 8),
              ...List.generate(8, (offset) {
                final qIdx = startQuarterIdx + offset;
                if (qIdx < 0 || qIdx >= quarters.length) {
                  return const SizedBox.shrink();
                }
                final q = quarters[qIdx];
                final qs = (q['surah'] as int?) ?? 1;
                final qa = (q['ayah'] as int?) ?? 1;
                final qPage = getPageNumber(qs, qa);
                final hizbNum = (juzId - 1) * 2 + (offset ~/ 4) + 1;
                final rubLabel = quarterNames[offset % 4];

                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  onTap: () => _openMushaf(
                    page: qPage,
                    highlightSurah: qs,
                    highlightAyah: qa,
                  ),
                  title: Text(
                    'الحزب ${toArabicIndicDigits(hizbNum)} • $rubLabel',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  subtitle: Text(
                    'سورة ${QuranSurahMetadata.nameAr(qs)} • الآية ${toArabicIndicDigits(qa)}',
                    style: TextStyle(fontSize: 11.5, color: mutedColor),
                  ),
                  trailing: Text(
                    'ص ${toArabicIndicDigits(qPage)}',
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBookmarksTab(Color cardColor, Color textColor, Color mutedColor) {
    if (_bookmarks.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.22)),
        ),
        child: Column(
          children: [
            const Icon(
              CupertinoIcons.bookmark,
              size: 40,
              color: AppColors.accent,
            ),
            const SizedBox(height: 10),
            Text(
              'لا توجد علامات مرجعية محفوظة بعد',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'أثناء تصفح المصحف، اضغط مطولاً على أي آية أو على رقم الآية لحفظ علامة مرجعية والعودة إليها في أي وقت.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: mutedColor, height: 1.6),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _bookmarks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final bm = _bookmarks[idx];
        return Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.25),
            ),
          ),
          child: ListTile(
            onTap: () => _openMushaf(
              page: bm.pageNumber,
              highlightSurah: bm.surahNumber,
              highlightAyah: bm.ayahNumber,
            ),
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.14),
              child: Text(
                toArabicIndicDigits(bm.pageNumber),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
            title: Text(
              'سورة ${bm.surahNameAr} • الآية ${toArabicIndicDigits(bm.ayahNumber)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            subtitle: bm.excerpt.isNotEmpty
                ? Text(
                    bm.excerpt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: mutedColor),
                  )
                : Text('صفحة ${bm.pageNumber}'),
            trailing: IconButton(
              tooltip: 'حذف العلامة',
              icon: const Icon(
                CupertinoIcons.trash,
                color: Colors.redAccent,
                size: 19,
              ),
              onPressed: () => QuranStorageService.removeBookmark(bm.key),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchTab(Color cardColor, Color textColor, Color mutedColor) {
    const quickQueries = [
      'الرحمن',
      'الحي القيوم',
      'إن مع العسر',
      'الله لا إله إلا هو',
      'ربنا آتنا',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _quranSearchCtrl,
          onChanged: _runQuranSearch,
          decoration: InputDecoration(
            hintText: 'ابحث في نص القرآن الكريم كاملاً...',
            prefixIcon: const Icon(CupertinoIcons.search),
            suffixIcon: _quranSearchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _quranSearchCtrl.clear();
                      _runQuranSearch('');
                    },
                  )
                : null,
            filled: true,
            fillColor: cardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.accent.withValues(alpha: 0.25),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.accent.withValues(alpha: 0.22),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            FilterChip(
              label: const Text('مطابقة بالتشكيل'),
              selected: _exactSearch,
              onSelected: (v) {
                setState(() => _exactSearch = v);
                _runQuranSearch(_quranSearchCtrl.text);
              },
            ),
            const Spacer(),
            if (_quranSearchCtrl.text.trim().length >= 2)
              Text(
                '${toArabicIndicDigits(_searchOccurrences)} نتيجة',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_quranSearchCtrl.text.trim().length < 2)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'بحث سريع بدون إنترنت (٦٬٢٣٦ آية)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'اكتب كلمتين أو أكثر من الآية أو جرب أحد هذه المقترحات:',
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: quickQueries.map((q) {
                    return ActionChip(
                      label: Text(q),
                      onPressed: () {
                        _quranSearchCtrl.text = q;
                        _runQuranSearch(q);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          )
        else if (_searchResults.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'لا توجد آيات مطابقة لبحثك.',
              textAlign: TextAlign.center,
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _searchResults.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final r = _searchResults[idx];
              final s = (r['sora'] as num).toInt();
              final a = (r['aya_no'] as num).toInt();
              final page = getPageNumber(s, a);
              final juzNum = getJuzNumber(s, a);
              final text = (r['text_emlaey'] as String?) ??
                  QuranTafsirService.getArabicAyahText(s, a) ??
                  '';

              return Container(
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.22),
                  ),
                ),
                child: ListTile(
                  onTap: () => _openMushaf(
                    page: page,
                    highlightSurah: s,
                    highlightAyah: a,
                  ),
                  title: Text(
                    text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.7,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'سورة ${QuranSurahMetadata.nameAr(s)} • آية ${toArabicIndicDigits(a)} • ص ${toArabicIndicDigits(page)} • جزء ${toArabicIndicDigits(juzNum)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
