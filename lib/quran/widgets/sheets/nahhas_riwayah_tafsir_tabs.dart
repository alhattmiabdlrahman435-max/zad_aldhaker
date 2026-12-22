import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getVerse;

import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_scholarly_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

enum NahhasTafsirSource {
  moyasar('الميسّر'),
  mokhtasar('المختصر'),
  jalalayn('الجلالين'),
  saady('السعدي'),
  kather('ابن كثير'),
  tabary('الطبري'),
  asbab('أسباب النزول'),
  mutashabihat('المتشابهات'),
  english('English');

  const NahhasTafsirSource(this.labelAr);
  final String labelAr;
}

class NahhasRiwayahDiffItem {
  const NahhasRiwayahDiffItem({
    required this.word,
    required this.tawjeeh,
    required this.differsFromHafs,
    required this.isGrammatical,
  });

  final String word;
  final String tawjeeh;
  final bool differsFromHafs;
  final bool isGrammatical;
}

/// Tab body builders for `NahhasRiwayahTafsirSheet` (strictly Section 3).
class NahhasRiwayahTafsirTabs {
  const NahhasRiwayahTafsirTabs._();

  static Widget buildTawjeehTab({
    required String rawiLabel,
    required List<NahhasRiwayahDiffItem> items,
    required Color cardBg,
    required Color accent,
    required Color diffCol,
    required Color textColor,
    required Color muted,
  }) {
    if (items.isEmpty) {
      return _emptyCard(
        cardBg,
        muted,
        'توافق رواية $rawiLabel رواية حفص في ألفاظ هذه الآية دون خلافٍ فرشيّ أو أصوليّ.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (item.isGrammatical ? diffCol : accent)
                    .withValues(alpha: 0.26),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '﴿${item.word}﴾',
                      style: TextStyle(
                        fontFamily: 'UthmanicHafs',
                        fontSize: 19,
                        color: item.isGrammatical ? diffCol : accent,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (item.isGrammatical ? diffCol : accent)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.isGrammatical
                            ? 'خلاف نحوي / صرفي'
                            : (item.differsFromHafs
                                ? 'أصل صوتي وأدائي'
                                : 'موافق لحفص'),
                        style: TextStyle(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w800,
                          color: item.isGrammatical ? diffCol : accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  item.tawjeeh,
                  style: TextStyle(
                    fontSize: 13.8,
                    height: 1.65,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static Widget buildIrabTab({
    required String rawiLabel,
    required List<NahhasRiwayahDiffItem> items,
    required String? irabText,
    required Color cardBg,
    required Color accent,
    required Color diffCol,
    required Color textColor,
    required Color muted,
  }) {
    final gramDiffs = items.where((e) => e.isGrammatical).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gramDiffs.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: diffCol.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: diffCol.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(CupertinoIcons.exclamationmark_triangle_fill,
                        color: diffCol, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'تنبيه اختلاف الإعراب والصرف في رواية $rawiLabel',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: diffCol,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final g in gramDiffs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• ﴿${g.word}﴾: ${g.tawjeeh}',
                      style: TextStyle(
                        fontSize: 12.8,
                        height: 1.55,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (irabText == null || irabText.isEmpty)
          _emptyCard(cardBg, muted, 'لا يتوفر إعراب مسجّل لهذه الآية.')
        else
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
                  'الإعراب والنحو والصرف للآية',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  irabText,
                  textAlign: TextAlign.justify,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.85,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static Widget buildTafsirTab({
    required List<NahhasWordMeaning> wordsMeanings,
    required String? tafsirText,
    required NahhasTafsirSource activeSource,
    required ValueChanged<NahhasTafsirSource> onSelectSource,
    required bool isLoadingSource,
    required List<String> mutashabihatKeys,
    required String rawiLabel,
    required List<NahhasRiwayahDiffItem> riwayahItems,
    required Color cardBg,
    required Color accent,
    required Color diffCol,
    required Color textColor,
    required Color muted,
  }) {
    final gramDiffs = riwayahItems.where((e) => e.isGrammatical).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final src in NahhasTafsirSource.values) ...[
                ChoiceChip(
                  key: Key('nahhas_tafsir_src_${src.name}'),
                  label: Text(
                    src.labelAr,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  selected: activeSource == src,
                  onSelected: (_) => onSelectSource(src),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (gramDiffs.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: diffCol.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: diffCol.withValues(alpha: 0.3)),
            ),
            child: Text(
              'تنبيه فروق الرواية ($rawiLabel): توجد فروق فرشيّة/نحوية في هذه الآية — راجع تبويب «توجيه الرواية» لأثرها في المعنى.',
              style: TextStyle(fontSize: 11.8, height: 1.45, color: diffCol, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (isLoadingSource)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
          )
        else if (activeSource == NahhasTafsirSource.mutashabihat)
          _buildMutashabihatCard(mutashabihatKeys, cardBg, accent, textColor, muted)
        else if (tafsirText == null || tafsirText.isEmpty)
          _emptyCard(cardBg, muted, 'لا يتوفر نص مسجّل في «${activeSource.labelAr}» لهذه الآية.')
        else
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
                  activeSource == NahhasTafsirSource.english
                      ? 'English Translation'
                      : activeSource.labelAr,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: accent),
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: activeSource == NahhasTafsirSource.english
                      ? TextDirection.ltr
                      : TextDirection.rtl,
                  child: SelectableText(
                    tafsirText,
                    textAlign: activeSource == NahhasTafsirSource.english
                        ? TextAlign.left
                        : TextAlign.justify,
                    style: TextStyle(
                      fontSize: activeSource == NahhasTafsirSource.english
                          ? 14.5
                          : 14.2,
                      height: 1.85,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (wordsMeanings.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'معاني الكلمات',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: accent),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < wordsMeanings.length; i++) ...[
                  if (i > 0) Divider(height: 14, thickness: 0.6, color: muted.withValues(alpha: 0.2)),
                  Text(
                    '﴿${wordsMeanings[i].word}﴾',
                    style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 17.5, color: accent),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    wordsMeanings[i].meaning,
                    style: TextStyle(fontSize: 13.5, height: 1.6, color: textColor),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  static Widget _buildMutashabihatCard(
    List<String> keys,
    Color cardBg,
    Color accent,
    Color textColor,
    Color muted,
  ) {
    if (keys.isEmpty) {
      return _emptyCard(cardBg, muted, 'لا توجد متشابهات لفظية مسجّلة لهذه الآية.');
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'المتشابهات اللفظية (${toArabicIndicDigits(keys.length)})',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: accent),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < keys.length; i++) ...[
            if (i > 0) Divider(height: 14, thickness: 0.6, color: muted.withValues(alpha: 0.2)),
            Builder(builder: (_) {
              final parts = keys[i].split(':');
              final s = int.tryParse(parts[0]) ?? 1;
              final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'سورة ${QuranSurahMetadata.nameAr(s)} • آية ${toArabicIndicDigits(a)}',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: accent),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    getVerse(s, a),
                    style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 16.5, height: 1.75, color: textColor),
                  ),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }

  static Widget _emptyCard(Color cardBg, Color muted, String message) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, height: 1.6, color: muted),
        ),
      );
}
