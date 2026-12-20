import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_tafsir_pack_models.dart';
import '../../services/quran_tafsir_manager_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'tafsir_text_formatter.dart';

/// Scenario C: Optional Classical Quranic I'rab Books layer inside `AyahIrabTab`.
///
/// Reuses [QuranTafsirManagerService] for on-demand offline download & local
/// caching of the three verified classical I'rab books (Al-Ukbari, Al-Samin
/// Al-Halabi, Al-Nahhas) — never bundled into APK assets, collapsed by default
/// for long texts, with in-book search and explicit missing-ayah notices.
class ClassicalIrabBooksSection extends StatefulWidget {
  final int surah;
  final int ayah;
  final bool isDark;
  final Color primary;

  const ClassicalIrabBooksSection({
    super.key,
    required this.surah,
    required this.ayah,
    required this.isDark,
    required this.primary,
  });

  static const List<String> classicalIrabPackIds = <String>[
    'quranpedia-e3rab-309', // التبيان في إعراب القرآن — العكبري
    'al-dur-al-masun-lil-samin-al-halabi', // الدر المصون — السمين الحلبي
    'quranpedia-e3rab-318', // إعراب القرآن — أبو جعفر النحاس
  ];

  @override
  State<ClassicalIrabBooksSection> createState() =>
      _ClassicalIrabBooksSectionState();
}

class _ClassicalIrabBooksSectionState extends State<ClassicalIrabBooksSection> {
  final _mgr = QuranTafsirManagerService.instance;
  List<QuranTafsirPack> _books = const [];
  final Map<String, QuranTafsirEntry> _entries = {};
  final Set<String> _expanded = {};
  final Map<String, String> _searchQueries = {};
  final Set<String> _failedDownloads = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _mgr.packsChangedNotifier.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(covariant ClassicalIrabBooksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surah != widget.surah || oldWidget.ayah != widget.ayah) {
      _expanded.clear();
      _searchQueries.clear();
      _load();
    }
  }

  @override
  void dispose() {
    _mgr.packsChangedNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final all = await _mgr.getAllPacks();
      final byId = {for (final p in all) p.packId: p};
      final books = ClassicalIrabBooksSection.classicalIrabPackIds
          .map((id) => byId[id])
          .whereType<QuranTafsirPack>()
          .toList(growable: false);
      final entries = <String, QuranTafsirEntry>{};
      for (final b in books) {
        if (b.isInstalled) {
          entries[b.packId] = await _mgr.getTafsirEntry(
            b.packId,
            widget.surah,
            widget.ayah,
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _books = books;
        _entries
          ..clear()
          ..addAll(entries);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download(String packId) async {
    setState(() => _failedDownloads.remove(packId));
    final ok = await _mgr.downloadPack(packId);
    if (!mounted) return;
    if (!ok) {
      setState(() => _failedDownloads.add(packId));
    } else {
      await _load();
    }
  }

  String _filteredBody(String raw, String query) {
    final cleaned = TafsirTextFormatter.formatForDisplay(raw);
    final q = query.trim();
    if (q.length < 2) return cleaned;
    final paras = cleaned
        .split('\n')
        .where((line) => line.contains(q))
        .toList(growable: false);
    if (paras.isEmpty) {
      return 'لم يُعثر على «$q» داخل نص هذه الآية في هذا الكتاب.';
    }
    return paras.join('\n\n');
  }

  @override
  Widget build(BuildContext context) {
    final secondary =
        widget.isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    if (_loading && _books.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    return ValueListenableBuilder<Map<String, double>>(
      valueListenable: _mgr.downloadProgressNotifier,
      builder: (ctx, progressMap, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: widget.primary.withValues(alpha: widget.isDark ? 0.14 : 0.07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(CupertinoIcons.book_circle, size: 16, color: widget.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'كتب الإعراب التراثية مرتبطة بالآية كاملة لعرض الأوجه النحوية والتعليلات وخلاف العلماء.',
                    style: TextStyle(fontSize: 11.5, color: secondary, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final book in _books)
            _buildBookCard(
              book: book,
              progress: progressMap[book.packId],
              secondary: secondary,
            ),
        ],
      ),
    );
  }

  String _formatMergedRangeAr(String rawRange) {
    if (rawRange.contains('..')) {
      final parts = rawRange.split('..');
      if (parts.length == 2) {
        final a = int.tryParse(parts[0]);
        final b = int.tryParse(parts[1]);
        if (a != null && b != null) {
          return '${toArabicIndicDigits(a)}–${toArabicIndicDigits(b)}';
        }
      }
    }
    return rawRange
        .split(',')
        .map((s) {
          final n = int.tryParse(s.trim());
          return n != null ? toArabicIndicDigits(n) : s.trim();
        })
        .join('، ');
  }

  ({String label, Color color}) _statusMeta({
    required QuranTafsirPack book,
    required QuranTafsirEntry? entry,
    required double? progress,
    required String sizeMb,
    required Color secondary,
  }) {
    if (progress != null) {
      final pct = (progress * 100).round().clamp(1, 99);
      return (
        label: 'جارٍ التنزيل والتحقق (${toArabicIndicDigits(pct)}%)...',
        color: widget.primary,
      );
    }
    if (!book.isInstalled) {
      return (
        label: 'غير مثبّت • قابل للتنزيل ($sizeMb MB) • ${book.licenseId}',
        color: secondary,
      );
    }
    final status = entry?.status ?? TafsirEntryStatus.notCovered;
    switch (status) {
      case TafsirEntryStatus.standalone:
        return (
          label:
              'مثبّت (دون إنترنت) • إعراب مستقل (${toArabicIndicDigits(entry!.text!.length)} حرفاً)',
          color: AppColors.success,
        );
      case TafsirEntryStatus.merged:
        final rng = _formatMergedRangeAr(entry!.mergedRange ?? '');
        return (
          label: 'مثبّت (دون إنترنت) • نص مشترك للآيات ($rng)',
          color: Colors.teal,
        );
      case TafsirEntryStatus.notCovered:
        return (
          label: 'مثبّت (دون إنترنت) • الآية غير مشمولة في هذا الكتاب',
          color: secondary,
        );
      case TafsirEntryStatus.corrupt:
        return (
          label: 'ملف الحزمة تالف أو غير صالح • يرجى إعادة التنزيل',
          color: Colors.redAccent,
        );
    }
  }

  Widget _buildBookCard({
    required QuranTafsirPack book,
    required double? progress,
    required Color secondary,
  }) {
    final isInstalled = book.isInstalled;
    final isExpanded = _expanded.contains(book.packId);
    final entry = _entries[book.packId];
    final rawText = entry?.text;
    final isCorrupt = entry?.status == TafsirEntryStatus.corrupt;
    final isMerged = entry?.status == TafsirEntryStatus.merged;
    final needsUpgrade = isInstalled && (entry?.isLegacyFormat ?? false);
    final hasFailed = _failedDownloads.contains(book.packId);
    final query = _searchQueries[book.packId] ?? '';
    final sizeMb = (book.sizeBytes / (1024 * 1024)).toStringAsFixed(1);
    final statusMeta = _statusMeta(
      book: book,
      entry: entry,
      progress: progress,
      sizeMb: sizeMb,
      secondary: secondary,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: isInstalled && !isCorrupt
                  ? () => setState(() {
                        if (isExpanded) {
                          _expanded.remove(book.packId);
                        } else {
                          _expanded.add(book.packId);
                        }
                      })
                  : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.nameAr,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: widget.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${book.authorAr} • ${book.sourceName}',
                          style: TextStyle(fontSize: 11.5, color: secondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusMeta.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusMeta.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (progress != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 2.5,
                          ),
                        ),
                        IconButton(
                          tooltip: 'إلغاء التنزيل',
                          onPressed: () => _mgr.cancelDownload(book.packId),
                          icon: const Icon(CupertinoIcons.xmark_circle, size: 20),
                        ),
                      ],
                    )
                  else if (!isInstalled || isCorrupt)
                    FilledButton.tonalIcon(
                      onPressed: () => _download(book.packId),
                      icon: Icon(
                        (hasFailed || isCorrupt)
                            ? CupertinoIcons.refresh
                            : CupertinoIcons.cloud_download,
                        size: 16,
                      ),
                      label: Text(
                        isCorrupt
                            ? 'إعادة التنزيل'
                            : (hasFailed ? 'إعادة المحاولة' : 'تنزيل'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    )
                  else
                    Icon(
                      isExpanded
                          ? CupertinoIcons.chevron_up
                          : CupertinoIcons.chevron_down,
                      size: 18,
                      color: widget.primary,
                    ),
                ],
              ),
            ),
            if (needsUpgrade && progress == null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () => _download(book.packId),
                  icon: const Icon(CupertinoIcons.arrow_2_circlepath, size: 15),
                  label: const Text(
                    'تحديث للنسخة الكاملة (مع الآيات المدمجة)',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ),
            ],
            if (isInstalled && !isCorrupt && isExpanded) ...[
              const Divider(height: 16),
              if (rawText == null || rawText.trim().isEmpty)
                Text(
                  'لا يوجد نص لهذه الآية في الطبعة الأصلية من هذا الكتاب.',
                  style: TextStyle(fontSize: 13, color: secondary, height: 1.6),
                )
              else ...[
                if (isMerged && entry?.mergedRange != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.teal.withValues(
                        alpha: widget.isDark ? 0.18 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.teal.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.link,
                          size: 14,
                          color: Colors.teal,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'تنبيه علمي: هذا النص مشترك ويشمل الآيات (${_formatMergedRangeAr(entry!.mergedRange!)}) في المصدر الأصلي، ويُعرض كاملاً دون اقتطاع.',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.teal,
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (rawText.length > 600) ...[
                  TextField(
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'ابحث داخل نص الإعراب...',
                      prefixIcon: const Icon(CupertinoIcons.search, size: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    onChanged: (v) =>
                        setState(() => _searchQueries[book.packId] = v),
                  ),
                  const SizedBox(height: 10),
                ],
                SelectableText.rich(
                  TafsirTextFormatter.buildRichSpan(
                    _filteredBody(rawText, query),
                    isDark: widget.isDark,
                    accentColor: widget.primary,
                  ),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 8),
                Text(
                  'المصدر: ${book.sourceName} (${book.sourceUrl}) • ${book.licenseId}',
                  style: TextStyle(fontSize: 10.5, color: secondary),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
