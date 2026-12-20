import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../../services/quran_qiraat_store.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_riwayah_tasmee_checkpoint.dart';
import '../sanaa_mushaf_chrome.dart'
    show SanaaBasmallahBanner, showSurahInfoSheet, toArabicIndicDigits;
import 'mushaf_riwayah_ayah_bar.dart' show RiwayahSurahHeaderBanner;

/// Renders continuous justified RTL ayahs in the selected Riwayah's Uthmanic
/// font with its exact verse-end marker glyphs, review masking, and tap support.
class RiwayahAyahRunText extends StatefulWidget {
  final List<RiwayahAyah> ayahs;
  final String fontFamily;
  final double fontSize;
  final MushafPaperTheme paper;
  final RiwayahAyah? selectedAyah;
  final ({int surah, int ayah})? activeAudioAyah;
  final ({int surah, int ayah})? activeTasmeeAyah;
  final bool maskForMemorization;
  final Set<String> revealedAyahKeys;
  final int activeVisibleWordCount;
  final int? qiraatRawiId;
  final ValueChanged<RiwayahAyah> onTapAyah;
  final bool useOrnateFontMarker;
  final TextAlign textAlign;
  final double lineHeight;

  const RiwayahAyahRunText({
    super.key,
    required this.ayahs,
    required this.fontFamily,
    required this.fontSize,
    required this.paper,
    required this.selectedAyah,
    this.activeAudioAyah,
    this.activeTasmeeAyah,
    this.maskForMemorization = false,
    this.revealedAyahKeys = const {},
    this.activeVisibleWordCount = 0,
    this.qiraatRawiId,
    required this.onTapAyah,
    this.useOrnateFontMarker = true,
    this.textAlign = TextAlign.justify,
    this.lineHeight = 1.78,
  });

  static final RegExp _spaceBeforeWaqfRe =
      RegExp(r' ([\u06D6-\u06DC\u06DE\u06E9\u08CC])');

  /// Replaces breaking ASCII spaces immediately preceding Quranic waqf/pause
  /// marks with non-breaking spaces for display wrapping without altering text.
  static String bindWaqfMarks(String text) =>
      text.replaceAllMapped(_spaceBeforeWaqfRe, (m) => '\u00A0${m[1]}');

  @override
  State<RiwayahAyahRunText> createState() => _RiwayahAyahRunTextState();
}

class _RiwayahAyahRunTextState extends State<RiwayahAyahRunText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final selBg = widget.paper.accentColor.withValues(
      alpha: widget.paper.isDark ? 0.28 : 0.16,
    );
    final activeBg = AppColors.primary.withValues(
      alpha: widget.paper.isDark ? 0.30 : 0.20,
    );
    final maskBg = widget.paper.bannerBgColor.withValues(alpha: 0.96);

    final spans = <InlineSpan>[];
    for (final a in widget.ayahs) {
      final key = '${a.surah}:${a.number}';
      final isSelected = widget.selectedAyah?.surah == a.surah &&
          widget.selectedAyah?.number == a.number;
      final isTasmee = widget.activeTasmeeAyah?.surah == a.surah &&
          widget.activeTasmeeAyah?.ayah == a.number;
      final isAudio = widget.activeAudioAyah?.surah == a.surah &&
          widget.activeAudioAyah?.ayah == a.number;
      final isMasked =
          widget.maskForMemorization && !widget.revealedAyahKeys.contains(key);
      final rec = TapGestureRecognizer()..onTap = () => widget.onTapAyah(a);
      _recognizers.add(rec);

      final numStr = toArabicIndicDigits(a.number);
      final bg = (isTasmee || isAudio) ? activeBg : (isSelected ? selBg : null);
      final markerSpan = widget.useOrnateFontMarker
          ? TextSpan(
              text: '\u00A0\u06DD$numStr ',
              recognizer: rec,
              style: TextStyle(
                color: widget.paper.accentColor,
                backgroundColor: bg,
              ),
            )
          : TextSpan(
              text: '\u00A0﴿$numStr﴾ ',
              recognizer: rec,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: (widget.fontSize * 0.72).clamp(14.0, 21.0),
                fontWeight: FontWeight.w700,
                color: widget.paper.accentColor,
                backgroundColor: bg,
              ),
            );

      if (isMasked) {
        final words = RiwayahAyahWordAligner.align(a.text).readable;
        final visibleCnt =
            isTasmee ? widget.activeVisibleWordCount.clamp(0, words.length) : 0;
        if (visibleCnt > 0) {
          final shown = RiwayahAyahRunText.bindWaqfMarks(
            words.take(visibleCnt).join(' '),
          );
          spans.add(
            TextSpan(
              text: '$shown ',
              recognizer: rec,
              style: TextStyle(backgroundColor: activeBg),
            ),
          );
        }
        if (visibleCnt < words.length) {
          final hidden = RiwayahAyahRunText.bindWaqfMarks(
            words.skip(visibleCnt).join(' '),
          );
          spans.add(
            TextSpan(
              text: hidden,
              recognizer: rec,
              style: TextStyle(
                color: Colors.transparent,
                backgroundColor: maskBg,
              ),
            ),
          );
        }
        spans.add(markerSpan);
      } else {
        final qStore = QuranQiraatStore.instance;
        final showQiraat = qStore.isInstalled &&
            qStore.highlightOnMushaf &&
            qStore.getAyahSpots(
              a.surah,
              a.primaryHafsAyah,
              rawiId: widget.qiraatRawiId,
            ).isNotEmpty;
        if (showQiraat) {
          final qBg = const Color(0xFF7B2D8E).withValues(
            alpha: widget.paper.isDark ? 0.32 : 0.18,
          );
          final words = RiwayahAyahWordAligner.align(a.text).readable;
          for (int wi = 0; wi < words.length; wi++) {
            final w = RiwayahAyahRunText.bindWaqfMarks(words[wi]);
            final hit = qStore
                .getWordSpots(
                  a.surah,
                  a.primaryHafsAyah,
                  words[wi],
                  rawiId: widget.qiraatRawiId,
                )
                .isNotEmpty;
            spans.add(
              TextSpan(
                text: wi + 1 < words.length ? '$w ' : w,
                recognizer: rec,
                style: (hit || bg != null)
                    ? TextStyle(backgroundColor: hit ? qBg : bg)
                    : null,
              ),
            );
          }
          spans.add(markerSpan);
        } else {
          final boundText = RiwayahAyahRunText.bindWaqfMarks(a.text);
          spans.add(
            TextSpan(
              text: boundText,
              recognizer: rec,
              style: bg != null ? TextStyle(backgroundColor: bg) : null,
              children: [markerSpan],
            ),
          );
        }
      }
    }

    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontFamily: widget.fontFamily,
          fontSize: widget.fontSize,
          height: widget.lineHeight,
          wordSpacing: 0.4,
          color: widget.paper.inkColor,
        ),
        children: spans,
      ),
      strutStyle: StrutStyle(
        fontFamily: widget.fontFamily,
        fontSize: widget.fontSize,
        height: widget.lineHeight,
        forceStrutHeight: false,
      ),
      textDirection: TextDirection.rtl,
      textAlign: widget.textAlign,
    );
  }
}

/// Bottom Surah navigation bar for Surah-list mode inside the Riwayah canvas.
class RiwayahSurahNavStrip extends StatelessWidget {
  final int currentSurah;
  final MushafPaperTheme paper;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onOpenQuickJump;

  const RiwayahSurahNavStrip({
    super.key,
    required this.currentSurah,
    required this.paper,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenQuickJump,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: paper.bannerBgColor.withValues(alpha: 0.92),
        border: Border(
          top: BorderSide(color: paper.borderColor.withValues(alpha: 0.3)),
        ),
      ),
      child: Row(
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: paper.accentColor,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded, size: 19),
            label: const Text('السورة السابقة', style: TextStyle(fontSize: 12)),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onOpenQuickJump,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: paper.paperColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: paper.borderColor.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                '${toArabicIndicDigits(currentSurah)} / ${toArabicIndicDigits(114)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: paper.accentColor,
                ),
              ),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: paper.accentColor,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded, size: 19),
            label: const Text('السورة التالية', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// Text-mode page card for non-SVG Riwayat (Sousi, Bazzi, Qunbul) or offline fallback.
class RiwayahTextPageCard extends StatelessWidget {
  final RiwayahMushafMeta meta;
  final MushafPaperTheme paper;
  final int pageNum;
  final RiwayahAyah? selectedAyah;
  final ({int surah, int ayah})? activeAudioAyah;
  final ({int surah, int ayah})? activeTasmeeAyah;
  final bool maskForMemorization;
  final Set<String> revealedAyahKeys;
  final int activeVisibleWordCount;
  final bool hasBottomOverlay;
  final ValueChanged<RiwayahAyah> onTapAyah;
  final VoidCallback onOpenQuickJump;

  const RiwayahTextPageCard({
    super.key,
    required this.meta,
    required this.paper,
    required this.pageNum,
    required this.selectedAyah,
    this.activeAudioAyah,
    this.activeTasmeeAyah,
    this.maskForMemorization = false,
    this.revealedAyahKeys = const {},
    this.activeVisibleWordCount = 0,
    required this.hasBottomOverlay,
    required this.onTapAyah,
    required this.onOpenQuickJump,
  });

  static bool shouldShowBasmalah(RiwayahAyah first) {
    if (first.surah == 9) return false;
    final clean = first.text.trimLeft();
    return !clean.startsWith('بِسْم') && !clean.startsWith('بِسۡم');
  }

  static List<List<RiwayahAyah>> _groupBySurah(List<RiwayahAyah> ayahs) {
    final out = <List<RiwayahAyah>>[];
    for (final a in ayahs) {
      if (out.isEmpty || out.last.first.surah != a.surah) {
        out.add(<RiwayahAyah>[a]);
      } else {
        out.last.add(a);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final store = QuranRiwayahMushafStore.instance;
    final pageFontSize =
        (MediaQuery.sizeOf(context).width * 0.049).clamp(19.0, 21.2);
    final groups = _groupBySurah(store.getPageAyahs(pageNum));

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        14,
        pageNum <= 2 ? 12 : 4,
        14,
        hasBottomOverlay ? 124 : 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!meta.isPrintedPageMatched)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                meta.layoutNoteAr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: paper.isDark
                      ? Colors.amber.shade200
                      : Colors.amber.shade900,
                ),
              ),
            ),
          for (int gIdx = 0; gIdx < groups.length; gIdx++) ...[
            if (gIdx > 0) const SizedBox(height: 10),
            if (groups[gIdx].first.number == 1) ...[
              RiwayahSurahHeaderBanner(
                surahNumber: groups[gIdx].first.surah,
                riwayahAyahCount:
                    store.getSurahAyahs(groups[gIdx].first.surah).length,
                paperTheme: paper,
                onInfoTap: () =>
                    showSurahInfoSheet(context, groups[gIdx].first.surah),
              ),
              if (shouldShowBasmalah(groups[gIdx].first)) ...[
                SanaaBasmallahBanner(
                  surahNumber: groups[gIdx].first.surah,
                  paperTheme: paper,
                ),
                const SizedBox(height: 6),
              ],
            ],
            RiwayahAyahRunText(
              ayahs: groups[gIdx],
              fontFamily: meta.fontFamily,
              fontSize: pageFontSize,
              lineHeight: pageNum <= 2 ? 1.92 : 1.78,
              textAlign: pageNum <= 2 ? TextAlign.center : TextAlign.justify,
              paper: paper,
              selectedAyah: selectedAyah,
              activeAudioAyah: activeAudioAyah,
              activeTasmeeAyah: activeTasmeeAyah,
              maskForMemorization: maskForMemorization,
              revealedAyahKeys: revealedAyahKeys,
              activeVisibleWordCount: activeVisibleWordCount,
              qiraatRawiId: meta.rawiId,
              onTapAyah: onTapAyah,
              useOrnateFontMarker: meta.fontUrl.contains('-v-3.0'),
            ),
          ],
        ],
      ),
    );
  }
}
