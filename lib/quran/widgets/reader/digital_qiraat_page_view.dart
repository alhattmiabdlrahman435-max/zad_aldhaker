import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../models/quran_digital_qiraat_models.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../services/qiraat_usool_highlighter.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'digital_qiraat_legend_bar.dart';
import 'nahhas_original_page_parts.dart';

/// 100% digital, word-and-letter-interactive Mushaf page matching Sheikh Ali
/// Al-Nahhas's exact 2-column layout with 100% LOCKED page dimensions:
/// - Fixed outer frame height & width across all 604 pages (no growing/shrinking).
/// - Fixed 30% Right Margin Column (with footnotes inside its scroll area) |
///   Fixed 70% Left Quran Text Column (independently scrollable inside fixed box).
/// - Locked font size and Dark Mode support.
class DigitalQiraatPageView extends StatefulWidget {
  const DigitalQiraatPageView({
    super.key,
    required this.page,
    required this.notesById,
    required this.ruleSet,
    required this.fontFamily,
    required this.fontSize,
    required this.isDark,
    required this.enabledCategories,
    required this.activeNoteId,
    required this.includeUnreviewedNotes,
    required this.onToggleCategory,
    required this.onTapFarshWord,
    required this.onTapMarginCard,
    required this.onTapRegularWord,
    required this.onTapAyahNumber,
  });

  final DigitalQiraatPage page;
  final Map<String, NahhasMarginNote> notesById;
  final QiraatUsoolRuleSet ruleSet;
  final String fontFamily;
  final double fontSize;
  final bool isDark;
  final Set<QiraatUsoolCategory> enabledCategories;
  final String? activeNoteId;
  final bool includeUnreviewedNotes;
  final ValueChanged<QiraatUsoolCategory> onToggleCategory;
  final void Function(String noteId, String word) onTapFarshWord;
  final void Function(NahhasMarginNote note, String surahName) onTapMarginCard;
  final void Function(int surah, int ayah, String word) onTapRegularWord;
  final void Function(int surah, int ayah) onTapAyahNumber;

  @override
  State<DigitalQiraatPageView> createState() => _DigitalQiraatPageViewState();
}

class _DigitalQiraatPageViewState extends State<DigitalQiraatPageView> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  List<NahhasMarginNote> _filterNotes(List<String> noteIds) {
    final out = <NahhasMarginNote>[];
    for (final id in noteIds) {
      final n = widget.notesById[id];
      if (n == null) continue;
      if (widget.includeUnreviewedNotes || n.isDefaultDisplayEligible) {
        out.add(n);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final isDark = widget.isDark;
    final sheetBg = isDark ? const Color(0xFF171D24) : Colors.white;
    final borderCol =
        isDark ? const Color(0xFF3A4654) : const Color(0xFF4A5568);
    final theadBg = isDark ? const Color(0xFF22324A) : const Color(0xFFB9CAE6);
    final theadInk = isDark ? const Color(0xFFE2ECFF) : const Color(0xFF10203A);
    final ink = isDark ? const Color(0xFFE8EDF2) : const Color(0xFF111418);
    final muted = isDark ? const Color(0xFF9AA5B1) : const Color(0xFF5A6470);
    final lineCol = isDark ? const Color(0xFF2D3846) : const Color(0xFFCBD5E1);
    final diffCol = QiraatUsoolCategory.diff.color(isDark: isDark);
    final tayCol = QiraatUsoolCategory.tayyibaMadd.color(isDark: isDark);
    final activeBg =
        isDark ? const Color(0xFF4B3D0B) : const Color(0xFFFFF3B0);

    final footnotes = widget.page.footnoteIds
        .map((id) => widget.notesById[id])
        .whereType<NahhasMarginNote>()
        .toList(growable: false);

    final pageNotes = <({NahhasMarginNote note, int ayahNum, String surahName})>[];
    final seenIds = <String>{};
    for (final blk in widget.page.blocks) {
      for (final a in blk.ayahs) {
        for (final n in _filterNotes(a.noteIds)) {
          if (seenIds.add(n.id)) {
            pageNotes.add((note: n, ayahNum: a.number, surahName: blk.name));
          }
        }
      }
    }

    final firstSurahName = widget.page.blocks.isNotEmpty
        ? widget.page.blocks.first.name
        : 'مصحف قالون';

    return Padding(
      key: Key('digital_page_scroll_${widget.page.page}'),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
      child: Container(
        key: Key('digital_page_frame_${widget.page.page}'),
        decoration: BoxDecoration(
          color: sheetBg,
          border: Border.all(color: borderCol, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(2.5),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: borderCol, width: 0.8),
          ),
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 28,
                child: DigitalQiraatLegendBar(
                  categories: widget.ruleSet.legendCategories,
                  enabledCategories: widget.enabledCategories,
                  onToggleCategory: widget.onToggleCategory,
                ),
              ),
              const SizedBox(height: 5),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: borderCol, width: 1.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLockedHeader(
                        surahName: firstSurahName,
                        theadBg: theadBg,
                        theadInk: theadInk,
                        borderCol: borderCol,
                      ),
                      Container(height: 1.0, color: borderCol),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 25,
                              child: NahhasDigitalMarginColumn(
                                pageNumber: widget.page.page,
                                pageNotes: pageNotes,
                                footnotes: footnotes,
                                activeNoteId: widget.activeNoteId,
                                fontFamily: widget.fontFamily,
                                fontSize: widget.fontSize,
                                ink: ink,
                                muted: muted,
                                lineCol: lineCol,
                                diffCol: diffCol,
                                tayCol: tayCol,
                                activeBg: activeBg,
                                onTapMarginCard: widget.onTapMarginCard,
                              ),
                            ),
                            Container(width: 1.0, color: borderCol),
                            Expanded(
                              flex: 75,
                              child: _buildQuranTextColumn(
                                borderCol: borderCol,
                                theadBg: theadBg,
                                theadInk: theadInk,
                                ink: ink,
                                muted: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: 24,
                child: Center(
                  child: Text(
                    toArabicIndicDigits(widget.page.page),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLockedHeader({
    required String surahName,
    required Color theadBg,
    required Color theadInk,
    required Color borderCol,
  }) {
    return SizedBox(
      height: 30,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 25,
            child: Container(
              color: theadBg,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              child: Text(
                'سورة $surahName',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: theadInk,
                ),
              ),
            ),
          ),
          Container(width: 1.0, color: borderCol),
          Expanded(
            flex: 75,
            child: Container(
              color: theadBg,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              child: Text(
                'سُورَةُ $surahName',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: theadInk,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuranTextColumn({
    required Color borderCol,
    required Color theadBg,
    required Color theadInk,
    required Color ink,
    required Color muted,
  }) {
    final blocks = widget.page.blocks;
    final totalChars = blocks.fold<int>(
      0,
      (s, b) => s + b.ayahs.fold<int>(0, (s2, a) => s2 + a.text.length),
    );
    final isShortPage = blocks.length == 1 && totalChars < 340;

    return LayoutBuilder(
      builder: (_, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 9),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - 16).clamp(0.0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment:
                isShortPage ? MainAxisAlignment.center : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var bIdx = 0; bIdx < blocks.length; bIdx++) ...[
                if (bIdx > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    height: 28,
                    decoration: BoxDecoration(
                      color: theadBg,
                      border: Border.symmetric(
                        horizontal: BorderSide(color: borderCol, width: 0.8),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'سُورَةُ ${blocks[bIdx].name}',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: theadInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                _buildBlockBody(blocks[bIdx], ink, muted),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBlockBody(DigitalQiraatSurahBlock blk, Color ink, Color muted) {
    final bodySpans = <InlineSpan>[];
    for (var idx = 0; idx < blk.ayahs.length; idx++) {
      final a = blk.ayahs[idx];
      final ayahNotes = _filterNotes(a.noteIds);
      if (idx > 0) bodySpans.add(const TextSpan(text: ' '));
      bodySpans.addAll(
        widget.ruleSet.buildAyahSpans(
          surah: blk.surah,
          ayah: a.number,
          ayahText: a.text,
          ayahNotes: ayahNotes,
          enabledCategories: widget.enabledCategories,
          isDark: widget.isDark,
          activeNoteId: widget.activeNoteId,
          recognizers: _recognizers,
          onTapFarshWord: widget.onTapFarshWord,
          onTapRegularWord: widget.onTapRegularWord,
        ),
      );
      final numRec = TapGestureRecognizer()
        ..onTap = () => widget.onTapAyahNumber(blk.surah, a.number);
      _recognizers.add(numRec);
      bodySpans.add(
        TextSpan(
          text: ' ${toArabicIndicDigits(a.number)}',
          recognizer: numRec,
          style: TextStyle(
            fontFamily: widget.fontFamily,
            fontSize: (widget.fontSize * 0.94).clamp(15, 32),
            color: muted,
          ),
        ),
      );
    }

    final totalChars = blk.ayahs.fold<int>(0, (s, a) => s + a.text.length);
    final useCenterAlign =
        blk.surah == 1 || (blk.ayahs.length <= 5 && totalChars < 340);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (blk.isStart && blk.surah != 9)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              'بِسْمِ اِ۬للهِ اِ۬لرَّحْمَٰنِ اِ۬لرَّحِيمِ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: widget.fontFamily,
                fontSize: (widget.fontSize * 0.92).clamp(15, 34),
                height: 1.72,
                color: ink,
              ),
            ),
          ),
        RichText(
          textDirection: TextDirection.rtl,
          textAlign: useCenterAlign ? TextAlign.center : TextAlign.justify,
          text: TextSpan(
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontSize: widget.fontSize,
              height: 1.58,
              color: ink,
            ),
            children: bodySpans,
          ),
        ),
      ],
    );
  }
}
