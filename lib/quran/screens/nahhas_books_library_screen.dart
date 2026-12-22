import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../models/nahhas_books_models.dart';
import '../services/nahhas_books_store.dart';
import '../widgets/nahhas_book_card.dart';
import '../widgets/sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'nahhas_matn_reader_screen.dart';
import 'nahhas_pdf_reader_screen.dart';

enum _BooksFilter { all, mutoon, performance, usool, qiraat, favorites }

/// Section 3 — «مكتبة الكتب والمتون العلمية»
/// Hosts 3 bundled offline classical Mutoon + 17 on-demand PDF books by Sheikh Ali Al-Nahhas.
class NahhasBooksLibraryScreen extends StatefulWidget {
  const NahhasBooksLibraryScreen({super.key});

  @override
  State<NahhasBooksLibraryScreen> createState() =>
      _NahhasBooksLibraryScreenState();
}

class _NahhasBooksLibraryScreenState extends State<NahhasBooksLibraryScreen> {
  _BooksFilter _filter = _BooksFilter.all;
  String _query = '';
  Set<String> _downloaded = {};
  Set<String> _favorites = {};
  final Map<String, double> _progress = {};
  final Map<String, String> _progressLabel = {};

  @override
  void initState() {
    super.initState();
    unawaited(_refreshState());
  }

  Future<void> _refreshState() async {
    final dl = await NahhasBooksStore.instance.downloadedBookIds();
    final fav = await NahhasBooksStore.instance.loadFavorites();
    if (!mounted) return;
    setState(() {
      _downloaded = dl;
      _favorites = fav;
    });
  }

  List<NahhasBookEntry> get _items {
    final normQ = NahhasBooksStore.normalizeArabic(_query);
    return NahhasBookEntry.catalog.where((e) {
      switch (_filter) {
        case _BooksFilter.all:
          break;
        case _BooksFilter.mutoon:
          if (e.category != NahhasBookCategory.mutoon) return false;
        case _BooksFilter.performance:
          if (e.category != NahhasBookCategory.performance) return false;
        case _BooksFilter.usool:
          if (e.category != NahhasBookCategory.usool) return false;
        case _BooksFilter.qiraat:
          if (e.category != NahhasBookCategory.qiraat) return false;
        case _BooksFilter.favorites:
          if (!_favorites.contains(e.id)) return false;
      }
      if (normQ.isEmpty) return true;
      return NahhasBooksStore.normalizeArabic(e.title).contains(normQ) ||
          NahhasBooksStore.normalizeArabic(e.author).contains(normQ) ||
          NahhasBooksStore.normalizeArabic(e.description).contains(normQ);
    }).toList(growable: false);
  }

  Future<void> _openBook(NahhasBookEntry entry) async {
    if (entry.kind == NahhasBookKind.matn) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NahhasMatnReaderScreen(entry: entry),
        ),
      );
      return;
    }
    final isReady = _downloaded.contains(entry.id) ||
        await NahhasBooksStore.instance.isPdfDownloaded(entry);
    if (!isReady) {
      await _downloadBook(entry, openWhenDone: true);
      return;
    }
    final file = await NahhasBooksStore.instance.localPdfFile(entry);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NahhasPdfReaderScreen(entry: entry, filePath: file.path),
      ),
    );
  }

  Future<void> _downloadBook(
    NahhasBookEntry entry, {
    bool openWhenDone = false,
  }) async {
    if (_progress.containsKey(entry.id)) return;
    setState(() {
      _progress[entry.id] = 0.02;
      _progressLabel[entry.id] = 'جاري بدء التنزيل...';
    });
    try {
      final file = await NahhasBooksStore.instance.downloadPdf(
        entry: entry,
        onProgress: (p, label) {
          if (!mounted) return;
          setState(() {
            _progress[entry.id] = p;
            _progressLabel[entry.id] = label;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloaded.add(entry.id);
        _progress.remove(entry.id);
        _progressLabel.remove(entry.id);
      });
      if (openWhenDone && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                NahhasPdfReaderScreen(entry: entry, filePath: file.path),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _progress.remove(entry.id);
        _progressLabel.remove(entry.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تنزيل الكتاب: $e')),
      );
    }
  }

  Future<void> _confirmDelete(NahhasBookEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف النسخة المحلية'),
          content: Text('هل تريد حذف «${entry.title}» من ذاكرة الجهاز؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await NahhasBooksStore.instance.deletePdf(entry);
    if (!mounted) return;
    setState(() => _downloaded.remove(entry.id));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final cardBg = isDark ? AppColors.darkSurface : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final items = _items;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: const Text(
            'مكتبة الكتب والمتون العلمية',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          centerTitle: true,
          backgroundColor: bg,
          elevation: 0,
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            _buildHeader(isDark),
            const SizedBox(height: 12),
            TextField(
              key: const Key('nahhas_books_search_field'),
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث بعنوان الكتاب أو المتن أو المؤلف...',
                hintStyle: TextStyle(fontSize: 12.5, color: muted),
                prefixIcon: Icon(CupertinoIcons.search, size: 18, color: muted),
                filled: true,
                fillColor: cardBg,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('الكل', _BooksFilter.all),
                  _chip('المتون العلمية (٥)', _BooksFilter.mutoon),
                  _chip('المنظومات والأداء (٣)', _BooksFilter.performance),
                  _chip('كتب الأصول (٦)', _BooksFilter.usool),
                  _chip('شروح القراءات (٨)', _BooksFilter.qiraat),
                  _chip(
                    'المفضلة (${toArabicIndicDigits(_favorites.length)})',
                    _BooksFilter.favorites,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 42),
                child: Center(
                  child: Text(
                    'لا توجد نتائج مطابقة.',
                    style: TextStyle(color: muted, fontSize: 14),
                  ),
                ),
              )
            else
              for (final entry in items)
                NahhasBookItemCard(
                  entry: entry,
                  isReady: entry.kind == NahhasBookKind.matn ||
                      _downloaded.contains(entry.id),
                  isFav: _favorites.contains(entry.id),
                  downloadProgress: _progress[entry.id],
                  downloadLabel: _progressLabel[entry.id] ?? '',
                  cardBg: cardBg,
                  textColor: textColor,
                  mutedColor: muted,
                  onToggleFavorite: () async {
                    final next =
                        await NahhasBooksStore.instance.toggleFavorite(entry.id);
                    if (mounted) setState(() => _favorites = next);
                  },
                  onOpen: () => _openBook(entry),
                  onCancelDownload: () {
                    NahhasBooksStore.instance.cancelDownload(entry.id);
                    setState(() {
                      _progress.remove(entry.id);
                      _progressLabel.remove(entry.id);
                    });
                  },
                  onDelete: () => _confirmDelete(entry),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final dlCount = _downloaded.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF3E2D12), Color(0xFF1F190D)]
              : const [Color(0xFF174C3C), Color(0xFF285F4B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'متون القراءات والتجويد وكتب الشيخ علي النحاس',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '٥ متون كلاسيكية نصية تعمل أوفلاين فوراً (الشاطبية، الدرة، الطيبة، الجزرية، تحفة الأطفال) '
            'بالإضافة إلى ١٧ كتاباً بصيغة PDF تُنزَّل عند الطلب (محمّل منها: ${toArabicIndicDigits(dlCount)}).',
            style: const TextStyle(
              color: Color(0xFFE6EFEA),
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, _BooksFilter filter) {
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.8,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : const Color(0xFF174C3C),
          ),
        ),
        selected: selected,
        selectedColor: const Color(0xFF174C3C),
        checkmarkColor: Colors.white,
        backgroundColor: const Color(0xFF174C3C).withValues(alpha: 0.08),
        onSelected: (_) => setState(() => _filter = filter),
      ),
    );
  }
}
