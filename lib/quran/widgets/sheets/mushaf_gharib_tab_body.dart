import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_gharib_store.dart';
import '../../services/quran_tafsir_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_mutashabihat_tab_body.dart' show GharibMutashabihatDownloadBanner;

/// Tab 0 body inside `غريب ومتشابهات`: combines on-demand offline Gharib
/// Al-Quran books (4 verified sources, book selector, local search) with
/// bundled Tadabbur word meanings.
class MushafGharibTabBody extends StatefulWidget {
  final int surahNumber;
  final int ayahNumber;
  final bool isDark;
  final Future<AyahScholarlyBundle> bundleFuture;

  const MushafGharibTabBody({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.isDark,
    required this.bundleFuture,
  });

  @override
  State<MushafGharibTabBody> createState() => _MushafGharibTabBodyState();
}

class _MushafGharibTabBodyState extends State<MushafGharibTabBody> {
  final _store = QuranGharibStore.instance;
  int? _selectedBookId;
  String _searchQuery = '';
  bool _downloadFailed = false;

  @override
  void initState() {
    super.initState();
    _store.ensureLoaded();
  }

  Future<void> _download() async {
    setState(() => _downloadFailed = false);
    final ok = await _store.downloadAndInstall();
    if (!mounted) return;
    if (!ok) setState(() => _downloadFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    final secondary =
        widget.isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = widget.isDark ? const Color(0xFF212E29) : Colors.white;

    return ValueListenableBuilder<bool>(
      valueListenable: _store.installedNotifier,
      builder: (_, isInstalled, _) => ValueListenableBuilder<double?>(
        valueListenable: _store.downloadProgressNotifier,
        builder: (_, progress, _) {
          final ayahEntries = isInstalled
              ? _store.getAyahEntries(
                  widget.surahNumber,
                  widget.ayahNumber,
                  bookId: _selectedBookId,
                )
              : const <GharibWordEntry>[];
          final searchHits = (isInstalled && _searchQuery.trim().length >= 2)
              ? _store.searchOffline(
                  _searchQuery,
                  bookId: _selectedBookId,
                  limit: 25,
                )
              : const <GharibSearchHit>[];

          return FutureBuilder<AyahScholarlyBundle>(
            future: widget.bundleFuture,
            builder: (_, snap) {
              final bundle = snap.data;
              final tadabburMeanings =
                  bundle?.tadabbur?.wordMeanings ?? const <String>[];

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  if (!isInstalled)
                    GharibMutashabihatDownloadBanner(
                      title: 'موسوعة غريب القرآن (٤ كتب معتمدة)',
                      subtitle:
                          'السراج للخضيري • مخلوف • ابن الجوزي • ابن الهائم (0.7 MB • دون إنترنت)',
                      progress: progress,
                      failed: _downloadFailed,
                      isDark: widget.isDark,
                      onDownload: _download,
                      onCancel: _store.cancelDownload,
                    )
                  else ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: const Text(
                                'الكل',
                                style: TextStyle(fontSize: 11.5),
                              ),
                              selected: _selectedBookId == null,
                              onSelected: (_) =>
                                  setState(() => _selectedBookId = null),
                            ),
                          ),
                          for (final b in QuranGharibStore.knownBooks)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: ChoiceChip(
                                label: Text(
                                  b.shortNameAr,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                selected: _selectedBookId == b.id,
                                onSelected: (_) =>
                                    setState(() => _selectedBookId = b.id),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      textDirection: TextDirection.rtl,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'ابحث في غريب القرآن (دون إنترنت)...',
                        prefixIcon: const Icon(CupertinoIcons.search, size: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_searchQuery.trim().length >= 2 && isInstalled) ...[
                    Text(
                      'نتائج البحث المحلي (${toArabicIndicDigits(searchHits.length)})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (searchHits.isEmpty)
                      Text(
                        'لا توجد نتائج مطابقة لـ «${_searchQuery.trim()}».',
                        style: TextStyle(fontSize: 13, color: secondary),
                      )
                    else
                      ...searchHits.map(
                        (h) => _GharibEntryCard(
                          word: h.entry.word,
                          meaning: h.entry.meaning,
                          book: QuranGharibStore.bookMeta(h.entry.bookId),
                          ayahRef:
                              'سورة ${QuranSurahMetadata.nameAr(h.surah)} • آية ${toArabicIndicDigits(h.ayah)}',
                          cardBg: cardBg,
                          secondary: secondary,
                        ),
                      ),
                  ] else ...[
                    if (ayahEntries.isNotEmpty) ...[
                      const Text(
                        'غريب ألفاظ الآية (مصادر معتمدة)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...ayahEntries.map(
                        (e) => _GharibEntryCard(
                          word: e.word,
                          meaning: e.meaning,
                          book: QuranGharibStore.bookMeta(e.bookId),
                          cardBg: cardBg,
                          secondary: secondary,
                        ),
                      ),
                    ] else if (isInstalled && _selectedBookId != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          'لا توجد ألفاظ مسجلة لهذه الآية في كتاب «${QuranGharibStore.bookMeta(_selectedBookId!).nameAr}».',
                          style: TextStyle(
                            fontSize: 13,
                            color: secondary,
                            height: 1.55,
                          ),
                        ),
                      ),
                    ],
                    if (tadabburMeanings.isNotEmpty) ...[
                      if (ayahEntries.isNotEmpty) const SizedBox(height: 8),
                      const Text(
                        'معاني الكلمات (تدبر وعمل — مدمج)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...tadabburMeanings.map(
                        (m) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            m,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.6,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ] else if (ayahEntries.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          bundle?.tafsirMuyassar ??
                              'كلمات هذه الآية واضحة الدلالة — لا توجد ألفاظ غريبة مسجّلة لها.',
                          style: const TextStyle(fontSize: 14, height: 1.7),
                        ),
                      ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _GharibEntryCard extends StatelessWidget {
  final String word;
  final String meaning;
  final GharibBookMeta book;
  final String? ayahRef;
  final Color cardBg;
  final Color secondary;

  const _GharibEntryCard({
    required this.word,
    required this.meaning,
    required this.book,
    this.ayahRef,
    required this.cardBg,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '﴿$word﴾',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              if (ayahRef != null)
                Text(
                  ayahRef!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            meaning,
            style: const TextStyle(fontSize: 13.5, height: 1.6),
          ),
          const SizedBox(height: 4),
          Text(
            'المصدر: ${book.nameAr} — ${book.authorAr}',
            style: TextStyle(fontSize: 10.5, color: secondary),
          ),
        ],
      ),
    );
  }
}
