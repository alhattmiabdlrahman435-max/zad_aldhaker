import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../ramadan/models/ramadan_models.dart';
import '../../ramadan/screens/ramadan_khatma_screen.dart';
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_storage_service.dart';
import '../widgets/sanaa_mushaf_chrome.dart';
import '../widgets/sheets/mushaf_mastery_and_results_sheet.dart';
import '../widgets/sheets/mushaf_notes_browser_sheet.dart';
import 'mushaf_reader_screen.dart';
import 'nahhas_mushafs_library_screen.dart';
import 'quran_hub_index_tabs.dart';
import 'quran_hub_personal_tabs.dart';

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
              tooltip: 'ملاحظاتي القرآنية',
              onPressed: () => showMushafNotesBrowserSheet(
                context: context,
                onJumpToAyah: (page, surah, ayah) => _openMushaf(
                  page: page,
                  highlightSurah: surah,
                  highlightAyah: ayah,
                ),
              ),
              icon: const Icon(CupertinoIcons.pencil_ellipsis_rectangle),
            ),
            IconButton(
              tooltip: 'سجل إتقان الصفحات %',
              onPressed: () => showQuranMasteryLogSheet(
                context: context,
                onJumpToPage: (p) => _openMushaf(page: p),
              ),
              icon: const Icon(CupertinoIcons.chart_bar_alt_fill),
            ),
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
                      const SizedBox(height: 12),
                      NahhasSectionEntryCard(
                        cardColor: cardColor,
                        textColor: textColor,
                        mutedColor: mutedColor,
                      ),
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
                        0 => QuranHubSurahsTab(
                          cardColor: cardColor,
                          textColor: textColor,
                          mutedColor: mutedColor,
                          surahQuery: _surahQuery,
                          lastSurah: _settings.lastSurah,
                          surahSearchCtrl: _surahSearchCtrl,
                          onQueryChanged: (v) => setState(() => _surahQuery = v),
                          onOpenMushaf: _openMushaf,
                        ),
                        1 => QuranHubJuzsTab(
                          cardColor: cardColor,
                          textColor: textColor,
                          mutedColor: mutedColor,
                          onOpenMushaf: _openMushaf,
                        ),
                        2 => QuranHubBookmarksTab(
                          cardColor: cardColor,
                          textColor: textColor,
                          mutedColor: mutedColor,
                          bookmarks: _bookmarks,
                          onOpenMushaf: _openMushaf,
                        ),
                        _ => QuranHubSearchTab(
                          cardColor: cardColor,
                          textColor: textColor,
                          mutedColor: mutedColor,
                          quranSearchCtrl: _quranSearchCtrl,
                          exactSearch: _exactSearch,
                          searchOccurrences: _searchOccurrences,
                          searchResults: _searchResults,
                          onRunSearch: _runQuranSearch,
                          onExactSearchChanged: (v) {
                            setState(() => _exactSearch = v);
                            _runQuranSearch(_quranSearchCtrl.text);
                          },
                          onOpenMushaf: _openMushaf,
                        ),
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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'متابعة القراءة: سورة $lastSurahName',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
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
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  '${toArabicIndicDigits((progress * 100).round())}%',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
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

}
