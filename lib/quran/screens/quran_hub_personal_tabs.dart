import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_storage_service.dart';
import '../services/quran_tafsir_service.dart';
import '../widgets/sanaa_mushaf_chrome.dart';

  class QuranHubBookmarksTab extends StatelessWidget {
  final Color cardColor;
  final Color textColor;
  final Color mutedColor;
  final List<QuranBookmark> bookmarks;
  final void Function({int? page, int? surah, int? highlightSurah, int? highlightAyah}) onOpenMushaf;

  const QuranHubBookmarksTab({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.mutedColor,
    required this.bookmarks,
    required this.onOpenMushaf,
  });

  @override
  Widget build(BuildContext context) {
    if (bookmarks.isEmpty) {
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
      itemCount: bookmarks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final bm = bookmarks[idx];
        return Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.25),
            ),
          ),
          child: ListTile(
            onTap: () => onOpenMushaf(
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
}

class QuranHubSearchTab extends StatelessWidget {
  final Color cardColor;
  final Color textColor;
  final Color mutedColor;
  final TextEditingController quranSearchCtrl;
  final bool exactSearch;
  final int searchOccurrences;
  final List<Map<String, dynamic>> searchResults;
  final ValueChanged<String> onRunSearch;
  final ValueChanged<bool> onExactSearchChanged;
  final void Function({int? page, int? surah, int? highlightSurah, int? highlightAyah}) onOpenMushaf;

  const QuranHubSearchTab({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.mutedColor,
    required this.quranSearchCtrl,
    required this.exactSearch,
    required this.searchOccurrences,
    required this.searchResults,
    required this.onRunSearch,
    required this.onExactSearchChanged,
    required this.onOpenMushaf,
  });

  @override
  Widget build(BuildContext context) {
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
          controller: quranSearchCtrl,
          onChanged: onRunSearch,
          decoration: InputDecoration(
            hintText: 'ابحث في نص القرآن الكريم كاملاً...',
            prefixIcon: const Icon(CupertinoIcons.search),
            suffixIcon: quranSearchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      quranSearchCtrl.clear();
                      onRunSearch('');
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
              selected: exactSearch,
              onSelected: (v) {
                onExactSearchChanged(v);
              },
            ),
            const Spacer(),
            if (quranSearchCtrl.text.trim().length >= 2)
              Text(
                '${toArabicIndicDigits(searchOccurrences)} نتيجة',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (quranSearchCtrl.text.trim().length < 2)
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
                        quranSearchCtrl.text = q;
                        onRunSearch(q);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          )
        else if (searchResults.isEmpty)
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
            itemCount: searchResults.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final r = searchResults[idx];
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
                  onTap: () => onOpenMushaf(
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
