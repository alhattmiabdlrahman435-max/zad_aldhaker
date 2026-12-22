import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../services/nahhas_qiraat_decoder.dart';

/// Adjacent ayah result for in-sheet Prev/Next navigation (`[1.4]`).
class NahhasAdjacentAyah {
  const NahhasAdjacentAyah({
    required this.pageNumber,
    required this.ayahObject,
  });

  final int pageNumber;
  final NahhasAyahObject ayahObject;
}

/// Finds the previous (`delta == -1`) or next (`delta == 1`) unique ayah
/// across the 604-page Mushaf index without closing the Ayah Action Sheet.
NahhasAdjacentAyah? findNahhasAdjacentAyah({
  required NahhasAyahRectsData? rects,
  required int surah,
  required int ayahKufi,
  required int delta,
}) {
  if (rects == null || delta == 0) return null;
  final ordered = <NahhasAdjacentAyah>[];
  final seen = <String>{};
  for (var p = 1; p <= rects.totalPages; p++) {
    for (final o in rects.ayahsOnPage(p)) {
      if (seen.add('${o.surah}:${o.ayahKufi}')) {
        ordered.add(NahhasAdjacentAyah(pageNumber: p, ayahObject: o));
      }
    }
  }
  final idx = ordered.indexWhere(
    (e) => e.ayahObject.surah == surah && e.ayahObject.ayahKufi == ayahKufi,
  );
  if (idx < 0) return null;
  final target = idx + delta;
  if (target < 0 || target >= ordered.length) return null;
  return ordered[target];
}

Widget buildNahhasMarginsBox({
  required List<NahhasMarginNote> notes,
  required String ayahText,
  required String mushafTitle,
  required String rawiLabel,
  required Color cardBg,
  required Color textColor,
  required Color mutedColor,
  required bool isDark,
}) {
  final diffCol = isDark ? const Color(0xFFFF5C5C) : const Color(0xFFDC0000);
  final tayCol = isDark ? const Color(0xFF34D399) : const Color(0xFF009944);
  return Container(
    key: const Key('nahhas_sheet_margins_box'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: diffCol.withValues(alpha: 0.25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'هوامش $rawiLabel',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: diffCol,
          ),
        ),
        const SizedBox(height: 6),
        for (final n in notes) ...[
          if (n.word != null && n.word!.isNotEmpty)
            Text(
              '﴿${NahhasQiraatDecoder.vocalizePhraseFromAyah(n.word!, ayahText)}﴾',
              style: TextStyle(
                fontFamily: 'UthmanicHafs',
                fontSize: 18,
                color: diffCol,
              ),
            ),
          if (n.noteText.isNotEmpty)
            Text(
              n.noteText,
              style: TextStyle(fontSize: 13.5, height: 1.55, color: textColor),
            ),
          if (n.tayyibaText != null && n.tayyibaText!.isNotEmpty)
            Text(
              'الطيبة: ${n.tayyibaText}',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: tayCol,
              ),
            ),
          Text(
            '${n.tariqBadgeAr} • $mushafTitle',
            style: TextStyle(fontSize: 10.5, color: mutedColor),
          ),
          const SizedBox(height: 6),
        ],
      ],
    ),
  );
}

Widget buildNahhasQiraatComparisonBox({
  required List<NahhasQiraatPhraseDiff> diffs,
  required String ayahText,
  required String rawiLabel,
  required List<int> rawiIndices,
  required Color cardBg,
  required Color textColor,
  required Color mutedColor,
}) {
  return Container(
    key: const Key('nahhas_sheet_qiraat_box'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'مقارنة أوجه القراءات العشر (إبراز وجه $rawiLabel)',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 6),
        for (final d in diffs) ...[
          Text(
            '﴿${NahhasQiraatDecoder.vocalizePhraseFromAyah(d.phrase, ayahText)}﴾',
            style: TextStyle(
              fontFamily: 'UthmanicHafs',
              fontSize: 17.5,
              color: textColor,
            ),
          ),
          for (final r in d.readings) ...[
            Builder(
              builder: (_) {
                final isCurrentRawi =
                    rawiIndices.any((idx) => (r.bitmask & (1 << idx)) != 0);
                return Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isCurrentRawi)
                        Container(
                          margin: const EdgeInsets.only(left: 6, top: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            rawiLabel.split(' ').first,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          '${r.tawjeeh} — ${r.isAllRawis ? "الجميع" : r.rawiNames.take(4).join("، ")}${!r.isAllRawis && r.rawiNames.length > 4 ? " (+${r.rawiNames.length - 4})" : ""}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            fontWeight: isCurrentRawi
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: isCurrentRawi ? textColor : mutedColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ],
    ),
  );
}

Widget buildNahhasAyahActionTile({
  required Key key,
  required IconData icon,
  required Color iconColor,
  required String label,
  required Color cardBg,
  required Color textColor,
  required VoidCallback onTap,
}) {
  return Material(
    color: cardBg,
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: iconColor.withValues(alpha: 0.20)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
