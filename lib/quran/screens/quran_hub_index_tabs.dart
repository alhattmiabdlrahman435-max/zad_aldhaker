import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../theme/app_colors.dart';
import '../models/quran_surah_metadata.dart';
import '../widgets/sanaa_mushaf_chrome.dart';

  class QuranHubSurahsTab extends StatelessWidget {
  final Color cardColor;
  final Color textColor;
  final Color mutedColor;
  final String surahQuery;
  final int lastSurah;
  final TextEditingController surahSearchCtrl;
  final ValueChanged<String> onQueryChanged;
  final void Function({int? page, int? surah, int? highlightSurah, int? highlightAyah}) onOpenMushaf;

  const QuranHubSurahsTab({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.mutedColor,
    required this.surahQuery,
    required this.lastSurah,
    required this.surahSearchCtrl,
    required this.onQueryChanged,
    required this.onOpenMushaf,
  });

  @override
  Widget build(BuildContext context) {
    final q = QuranSurahMetadata.normalizeArabicForSearch(surahQuery);
    final filtered = surah.where((s) {
      if (q.isEmpty) return true;
      final id = s['id'] as int;
      final idStr = '$id';
      final ar = QuranSurahMetadata.normalizeArabicForSearch(QuranSurahMetadata.nameAr(id));
      final rawAr = QuranSurahMetadata.normalizeArabicForSearch(s['arabic'] as String? ?? '');
      final en = (s['name'] as String? ?? '').toLowerCase();
      return ar.contains(q) ||
          rawAr.contains(q) ||
          idStr == q ||
          en.contains(q.toLowerCase());
    }).toList();

    return Column(
      children: [
        TextField(
          controller: surahSearchCtrl,
          onChanged: (v) => onQueryChanged(v),
          decoration: InputDecoration(
            hintText: 'ابحث باسم السورة أو رقمها (١ - ١١٤)...',
            prefixIcon: const Icon(CupertinoIcons.search),
            suffixIcon: surahQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      surahSearchCtrl.clear();
                      onQueryChanged('');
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
            final isCurrent = id == lastSurah;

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
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                onTap: () => onOpenMushaf(surah: id, page: startPage),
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
}

class QuranHubJuzsTab extends StatelessWidget {
  final Color cardColor;
  final Color textColor;
  final Color mutedColor;
  final void Function({int? page, int? surah, int? highlightSurah, int? highlightAyah}) onOpenMushaf;

  const QuranHubJuzsTab({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.mutedColor,
    required this.onOpenMushaf,
  });

  @override
  Widget build(BuildContext context) {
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
                  onPressed: () => onOpenMushaf(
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
                  onTap: () => onOpenMushaf(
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
}
