import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../sanaa_mushaf_chrome.dart';

/// Displays full details of a single Ali Al-Nahhas margin note with transparent
/// verification status, semantic color category, and Shatibiyyah/Tayyibah split.
Future<void> showNahhasMarginNoteSheet({
  required BuildContext context,
  required NahhasMarginNote note,
  required String surahName,
  required String fontFamily,
  String mushafTitle = 'مصاحف الشيخ علي النحاس',
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1);
  final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
  final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  final mutedColor =
      isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: mutedColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: note.semanticColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        note.colorLabelAr,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: note.semanticColor,
                        ),
                      ),
                    ),
                    Text(
                      'ص ${toArabicIndicDigits(note.page)}',
                      style: TextStyle(fontSize: 12, color: mutedColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (note.word != null && note.word!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: note.semanticColor.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.word!,
                          style: TextStyle(
                            fontFamily: 'UthmanicHafs',
                            fontSize: 26,
                            height: 1.7,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'سورة $surahName'
                          '${note.ayah != null ? ' • آية ${toArabicIndicDigits(note.ayah!)}' : ''}'
                          '${note.ayahKufiInPdf != null && note.ayahKufiInPdf != note.ayah ? ' (كوفي ${toArabicIndicDigits(note.ayahKufiInPdf!)})' : ''}',
                          style: TextStyle(fontSize: 12, color: mutedColor),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                if (note.noteText.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الشاطبية',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          note.prefix != null && note.prefix!.isNotEmpty
                              ? '${note.prefix} ${note.noteText}'
                              : note.noteText,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.7,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (note.tayyibaText != null &&
                    note.tayyibaText!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00B050).withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF00B050).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'زيادة الطيبة',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF008A3E),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          note.tayyibaText!,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.7,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _buildSourceAttributionFooter(note, isDark, mushafTitle),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _buildSourceAttributionFooter(
  NahhasMarginNote note,
  bool isDark,
  String mushafTitle,
) {
  const accent = AppColors.primary;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: isDark ? 0.2 : 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: accent.withValues(alpha: 0.25)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(CupertinoIcons.book_fill, size: 17, color: accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${note.tariqBadgeAr} • المصدر: $mushafTitle',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF9EE6C8) : accent,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Displays a compact list of all margin notes on the current PDF page.
Future<void> showNahhasPageMarginsListSheet({
  required BuildContext context,
  required int pdfPage,
  required List<NahhasMarginNote> pageNotes,
  required ValueChanged<NahhasMarginNote> onSelectNote,
  String mushafTitle = 'مصاحف الشيخ علي النحاس',
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'هوامش صفحة ${toArabicIndicDigits(pdfPage)} (${toArabicIndicDigits(pageNotes.length)})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'جميع هوامش الصفحة — اضغط على أي هامش لعرض تفاصيله.',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
              const SizedBox(height: 10),
              if (pageNotes.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('لا توجد هوامش مربوطة رقمياً في هذه الصفحة.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: pageNotes.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final n = pageNotes[i];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          backgroundColor: n.semanticColor,
                          radius: 6,
                        ),
                        title: Text(
                          n.word != null && n.word!.isNotEmpty
                              ? '${n.word} — ${n.noteText}'
                              : (n.noteText.isNotEmpty
                                  ? n.noteText
                                  : (n.tayyibaText ?? 'هامش')),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${n.tariqBadgeAr} • $mushafTitle',
                          style: const TextStyle(fontSize: 11),
                        ),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          onSelectNote(n);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Searchable 114-Surah picker for Section 3 Mushafs.
Future<int?> showNahhasSurahPickerSheet({
  required BuildContext context,
  required List<NahhasMushafSurah> surahs,
  required int currentSurah,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1);
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _NahhasSurahPickerBody(
      surahs: surahs,
      currentSurah: currentSurah,
    ),
  );
}

class _NahhasSurahPickerBody extends StatefulWidget {
  const _NahhasSurahPickerBody({
    required this.surahs,
    required this.currentSurah,
  });

  final List<NahhasMushafSurah> surahs;
  final int currentSurah;

  @override
  State<_NahhasSurahPickerBody> createState() => _NahhasSurahPickerBodyState();
}

class _NahhasSurahPickerBodyState extends State<_NahhasSurahPickerBody> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _query.trim().isEmpty
        ? widget.surahs
        : widget.surahs.where((s) {
            final q = _query.trim();
            return s.name.contains(q) || s.number.toString() == q;
          }).toList(growable: false);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, ctrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'فهرس السور (١١٤ سورة)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم السورة أو رقمها...',
                  prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                controller: ctrl,
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final s = filtered[i];
                  final selected = s.number == widget.currentSurah;
                  return ListTile(
                    selected: selected,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: selected
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.12),
                      child: Text(
                        toArabicIndicDigits(s.number),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppColors.primary,
                        ),
                      ),
                    ),
                    title: Text(
                      'سورة ${s.name}',
                      style: TextStyle(
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    trailing: Text(
                      '${toArabicIndicDigits(s.ayahCount)} آية',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    onTap: () => Navigator.of(context).pop(s.number),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
