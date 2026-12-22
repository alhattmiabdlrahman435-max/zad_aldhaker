import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../services/nahhas_qiraat_decoder.dart';
import '../../services/nahhas_scholarly_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'nahhas_riwayah_tafsir_tabs.dart';

/// 100% independent Section 3 scholarly sheet with 3 clean tabs:
/// 0: توجيه الرواية (strictly filtered to the opened Mushaf's rawiIndices)
/// 1: الإعراب والنحو (with automatic grammatical-difference callout for this riwayah)
/// 2: التفسير والمعاني (Al-Muyassar + Words Meaning, isolated from Sections 1 & 2)
Future<void> showNahhasRiwayahTafsirSheet({
  required BuildContext context,
  required int surah,
  required String surahName,
  required int ayahKufi,
  required int ayahDisplay,
  required String verseText,
  required String mushafTitle,
  required String rawiLabel,
  required List<int> rawiIndices,
  required List<NahhasMarginNote> marginNotes,
  required List<NahhasQiraatPhraseDiff> qiraatDiffs,
  int initialTab = 0,
}) async {
  final results = await Future.wait<dynamic>([
    NahhasScholarlyStore.instance.irabForAyah(surah, ayahKufi),
    NahhasScholarlyStore.instance.tafsirForAyah(surah, ayahKufi),
    NahhasScholarlyStore.instance.wordsMeaningForAyah(surah, ayahKufi),
  ]);
  if (!context.mounted) return;

  final irabText = results[0] as String?;
  final tafsirText = results[1] as String?;
  final wordsMeanings = results[2] as List<NahhasWordMeaning>;

  final riwayahItems = <NahhasRiwayahDiffItem>[];
  for (final d in qiraatDiffs) {
    final vocalWord =
        NahhasQiraatDecoder.vocalizePhraseFromAyah(d.phrase, verseText);
    NahhasQiraatReading? hafsReading;
    for (final r in d.readings) {
      if ((r.bitmask & 1) != 0) {
        hafsReading = r;
        break;
      }
    }
    for (final r in d.readings) {
      final matches = rawiIndices.any((idx) => (r.bitmask & (1 << idx)) != 0);
      if (!matches) continue;
      final differs = hafsReading == null || r.tawjeeh != hafsReading.tawjeeh;
      if (differs || rawiIndices.length == 1) {
        riwayahItems.add(
          NahhasRiwayahDiffItem(
            word: vocalWord,
            tawjeeh: r.tawjeeh,
            differsFromHafs: differs,
            isGrammatical:
                differs && NahhasScholarlyStore.isGrammaticalOrFarsh(r.tawjeeh),
          ),
        );
      }
    }
  }

  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasScholarlySheetBody(
      surah: surah,
      surahName: surahName,
      ayahDisplay: ayahDisplay,
      ayahKufi: ayahKufi,
      verseText: verseText,
      mushafTitle: mushafTitle,
      rawiLabel: rawiLabel,
      riwayahItems: riwayahItems,
      irabText: irabText,
      tafsirText: tafsirText,
      wordsMeanings: wordsMeanings,
      initialTab: initialTab.clamp(0, 2),
    ),
  );
}

class _NahhasScholarlySheetBody extends StatefulWidget {
  const _NahhasScholarlySheetBody({
    required this.surah,
    required this.surahName,
    required this.ayahDisplay,
    required this.ayahKufi,
    required this.verseText,
    required this.mushafTitle,
    required this.rawiLabel,
    required this.riwayahItems,
    required this.irabText,
    required this.tafsirText,
    required this.wordsMeanings,
    required this.initialTab,
  });

  final int surah;
  final String surahName;
  final int ayahDisplay;
  final int ayahKufi;
  final String verseText;
  final String mushafTitle;
  final String rawiLabel;
  final List<NahhasRiwayahDiffItem> riwayahItems;
  final String? irabText;
  final String? tafsirText;
  final List<NahhasWordMeaning> wordsMeanings;
  final int initialTab;

  @override
  State<_NahhasScholarlySheetBody> createState() =>
      _NahhasScholarlySheetBodyState();
}

class _NahhasScholarlySheetBodyState extends State<_NahhasScholarlySheetBody> {
  late int _tab = widget.initialTab;
  NahhasTafsirSource _tafsirSource = NahhasTafsirSource.moyasar;
  bool _loadingExtra = false;
  final Map<NahhasTafsirSource, String?> _extraTexts = {};
  List<String>? _mutashabihatKeys;

  Future<void> _selectTafsirSource(NahhasTafsirSource src) async {
    setState(() => _tafsirSource = src);
    if (src == NahhasTafsirSource.moyasar) return;
    if (src == NahhasTafsirSource.mutashabihat && _mutashabihatKeys != null) return;
    if (src != NahhasTafsirSource.mutashabihat && _extraTexts.containsKey(src)) return;
    setState(() => _loadingExtra = true);
    final store = NahhasScholarlyStore.instance;
    if (src == NahhasTafsirSource.mutashabihat) {
      _mutashabihatKeys = await store.mutashabihatForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.saady) {
      _extraTexts[src] = await store.saadyForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.mokhtasar) {
      _extraTexts[src] = await store.mokhtasarForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.jalalayn) {
      _extraTexts[src] = await store.jalalaynForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.kather) {
      _extraTexts[src] = await store.katherForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.tabary) {
      _extraTexts[src] = await store.tabaryForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.english) {
      _extraTexts[src] = await store.englishForAyah(widget.surah, widget.ayahKufi);
    } else if (src == NahhasTafsirSource.asbab) {
      _extraTexts[src] = await store.asbabForAyah(widget.surah, widget.ayahKufi);
    }
    if (mounted) setState(() => _loadingExtra = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1C2329) : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? const Color(0xFF34D399) : AppColors.primary;
    final diffCol = isDark ? const Color(0xFFFF6B6B) : const Color(0xFFDC0000);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.86,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(CupertinoIcons.book_fill,
                          color: accent, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'سورة ${widget.surahName} • الآية ${toArabicIndicDigits(widget.ayahDisplay)}'
                            '${widget.ayahDisplay != widget.ayahKufi ? ' (كوفي ${toArabicIndicDigits(widget.ayahKufi)})' : ''}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          Text(
                            '${widget.mushafTitle} • ${widget.rawiLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.2, color: muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(CupertinoIcons.xmark_circle_fill,
                          color: muted, size: 22),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: _buildTabBar(cardBg, accent, textColor, muted),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildAyahCard(cardBg, accent, textColor),
                      const SizedBox(height: 12),
                      if (_tab == 0)
                        NahhasRiwayahTafsirTabs.buildTawjeehTab(
                          rawiLabel: widget.rawiLabel,
                          items: widget.riwayahItems,
                          cardBg: cardBg,
                          accent: accent,
                          diffCol: diffCol,
                          textColor: textColor,
                          muted: muted,
                        )
                      else if (_tab == 1)
                        NahhasRiwayahTafsirTabs.buildIrabTab(
                          rawiLabel: widget.rawiLabel,
                          items: widget.riwayahItems,
                          irabText: widget.irabText,
                          cardBg: cardBg,
                          accent: accent,
                          diffCol: diffCol,
                          textColor: textColor,
                          muted: muted,
                        )
                      else
                        NahhasRiwayahTafsirTabs.buildTafsirTab(
                          wordsMeanings: widget.wordsMeanings,
                          tafsirText: _tafsirSource == NahhasTafsirSource.moyasar
                              ? widget.tafsirText
                              : _extraTexts[_tafsirSource],
                          activeSource: _tafsirSource,
                          onSelectSource: _selectTafsirSource,
                          isLoadingSource: _loadingExtra,
                          mutashabihatKeys: _mutashabihatKeys ?? const [],
                          rawiLabel: widget.rawiLabel,
                          riwayahItems: widget.riwayahItems,
                          cardBg: cardBg,
                          accent: accent,
                          diffCol: diffCol,
                          textColor: textColor,
                          muted: muted,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar(Color cardBg, Color accent, Color textColor, Color muted) {
    const labels = ['توجيه الرواية', 'الإعراب والنحو', 'التفسير والمعاني'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: muted.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                key: Key('nahhas_scholarly_tab_$i'),
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: _tab == i ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: _tab == i ? Colors.white : textColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAyahCard(Color cardBg, Color accent, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Text(
        widget.verseText,
        textAlign: TextAlign.justify,
        style: TextStyle(
          fontFamily: 'UthmanicHafs',
          fontSize: 19,
          height: 1.85,
          color: textColor,
        ),
      ),
    );
  }
}
