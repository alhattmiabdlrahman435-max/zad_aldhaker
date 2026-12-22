import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_audio_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'nahhas_hifz_loop_sheet.dart';

part 'nahhas_audio_sheet_cards.dart';

/// Polished Section 3 Audio Sheet: live playback card, 3 structured playback
/// mode cards (Ayah / Page / Surah), repeat & Hifz loop card, reciters list,
/// and offline audio download manager.
Future<void> showNahhasAudioSheet({
  required BuildContext context,
  required int currentPage,
  required int currentSurah,
  required NahhasAyahRectsData ayahRects,
  NahhasAyahObject? selectedAyah,
  String rawiLabel = 'قالون عن نافع',
  List<NahhasQaloonReciter>? availableReciters,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFF7F4EC),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _NahhasAudioSheetBody(
      currentPage: currentPage,
      currentSurah: currentSurah,
      ayahRects: ayahRects,
      selectedAyah: selectedAyah,
      rawiLabel: rawiLabel,
      availableReciters:
          availableReciters ?? NahhasAudioController.instance.allowedReciters,
    ),
  );
}

class _NahhasAudioSheetBody extends StatefulWidget {
  const _NahhasAudioSheetBody({
    required this.currentPage,
    required this.currentSurah,
    required this.ayahRects,
    required this.rawiLabel,
    required this.availableReciters,
    this.selectedAyah,
  });

  final int currentPage;
  final int currentSurah;
  final NahhasAyahRectsData ayahRects;
  final String rawiLabel;
  final List<NahhasQaloonReciter> availableReciters;
  final NahhasAyahObject? selectedAyah;

  @override
  State<_NahhasAudioSheetBody> createState() => _NahhasAudioSheetBodyState();
}

class _NahhasAudioSheetBodyState extends State<_NahhasAudioSheetBody> {
  static const _emerald = Color(0xFF174C3C);
  static const _gold = Color(0xFFB4842E);
  int _cachedBytes = 0;

  @override
  void initState() {
    super.initState();
    _refreshSize();
  }

  Future<void> _refreshSize() async {
    final ctrl = NahhasAudioController.instance;
    final b = await ctrl.downloadedBytes(ctrl.reciter.id);
    if (mounted) setState(() => _cachedBytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = NahhasAudioController.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1A221E) : Colors.white;
    final borderColor = (isDark ? Colors.white : Colors.black)
        .withValues(alpha: isDark ? 0.08 : 0.07);
    final surahName = QuranSurahMetadata.nameAr(widget.currentSurah);
    final pageAyahs = widget.ayahRects.ayahsOnPage(widget.currentPage);
    final targetAyah =
        widget.selectedAyah ?? (pageAyahs.isNotEmpty ? pageAyahs.first : null);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: ctrl,
          builder: (_, _) {
            final mb = (_cachedBytes / 1048576).toStringAsFixed(1);
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.88,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _emerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            CupertinoIcons.speaker_2_fill,
                            color: _emerald,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'التلاوة والاستماع',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                '${widget.rawiLabel} • ص ${toArabicIndicDigits(widget.currentPage)} • سورة $surahName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.3, color: muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            CupertinoIcons.xmark_circle_fill,
                            color: muted,
                            size: 23,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: borderColor),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (ctrl.hasActiveSession) ...[
                            _buildNowPlayingCard(ctrl, textColor, muted),
                            const SizedBox(height: 14),
                          ],
                          _sectionTitle(
                            'اختر نطاق التلاوة',
                            CupertinoIcons.play_circle_fill,
                            _emerald,
                            textColor,
                          ),
                          Row(
                            children: [
                              _modeCard(
                                key: const Key('nahhas_play_ayah_mode_btn'),
                                icon: CupertinoIcons.play_circle_fill,
                                title: 'الآية',
                                subtitle: targetAyah != null
                                    ? 'آية ${toArabicIndicDigits(targetAyah.ayahMadani)}'
                                    : 'الآية الحالية',
                                active: ctrl.hasActiveSession &&
                                    ctrl.mode == NahhasPlayMode.ayahOnly,
                                cardBg: cardBg,
                                textColor: textColor,
                                muted: muted,
                                borderColor: borderColor,
                                onTap: targetAyah == null
                                    ? null
                                    : () {
                                        Navigator.of(context).pop();
                                        unawaited(
                                          ctrl.playAyah(
                                            pageNumber: widget.currentPage,
                                            ayah: targetAyah,
                                          ),
                                        );
                                      },
                              ),
                              const SizedBox(width: 8),
                              _modeCard(
                                key: const Key('nahhas_play_page_mode_btn'),
                                icon: CupertinoIcons.doc_text_fill,
                                title: 'الصفحة',
                                subtitle:
                                    'ص ${toArabicIndicDigits(widget.currentPage)}',
                                active: ctrl.hasActiveSession &&
                                    ctrl.mode == NahhasPlayMode.currentPage,
                                cardBg: cardBg,
                                textColor: textColor,
                                muted: muted,
                                borderColor: borderColor,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  unawaited(
                                    ctrl.playPage(
                                      pageNumber: widget.currentPage,
                                      rects: widget.ayahRects,
                                      startAtMadaniAyah: targetAyah?.ayahMadani,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 8),
                              _modeCard(
                                key: const Key('nahhas_play_surah_mode_btn'),
                                icon: CupertinoIcons.book_fill,
                                title: 'السورة',
                                subtitle: surahName,
                                active: ctrl.hasActiveSession &&
                                    ctrl.mode == NahhasPlayMode.fullSurah,
                                cardBg: cardBg,
                                textColor: textColor,
                                muted: muted,
                                borderColor: borderColor,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  unawaited(
                                    ctrl.playSurah(
                                      surah: widget.currentSurah,
                                      rects: widget.ayahRects,
                                      startAtMadaniAyah: targetAyah?.ayahMadani,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        CupertinoIcons.repeat_1,
                                        size: 18,
                                        color: _emerald,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'تكرار الآية تلقائياً',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                      CupertinoSwitch(
                                        key: const Key(
                                          'nahhas_repeat_ayah_switch',
                                        ),
                                        value: ctrl.repeatAyah,
                                        activeTrackColor: _emerald,
                                        onChanged: (_) =>
                                            ctrl.toggleRepeatAyah(),
                                      ),
                                    ],
                                  ),
                                ),
                                Divider(height: 1, color: borderColor),
                                InkWell(
                                  key: const Key('nahhas_open_hifz_loop_btn'),
                                  borderRadius: const BorderRadius.vertical(
                                    bottom: Radius.circular(15),
                                  ),
                                  onTap: () {
                                    final nav = Navigator.of(context);
                                    final initAyah =
                                        targetAyah?.ayahMadani ?? 1;
                                    final initSurah = targetAyah?.surah ??
                                        widget.currentSurah;
                                    nav.pop();
                                    unawaited(
                                      showNahhasHifzLoopSheet(
                                        context: nav.context,
                                        initialSurah: initSurah,
                                        initialAyah: initAyah,
                                        ayahRects: widget.ayahRects,
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 11,
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          CupertinoIcons.repeat,
                                          size: 18,
                                          color: _gold,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            ctrl.hifzBadge != null
                                                ? 'مُكرّر الحفظ والنطاق (${ctrl.hifzBadge})'
                                                : 'مُكرّر الحفظ والنطاق الصوتي (آية ← آية)',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: textColor,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          CupertinoIcons.chevron_left,
                                          size: 15,
                                          color: muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          _sectionTitle(
                            'قراء ${widget.rawiLabel} (${toArabicIndicDigits(widget.availableReciters.length)})',
                            CupertinoIcons.person_2_fill,
                            _gold,
                            textColor,
                          ),
                          if (widget.availableReciters.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                'لا تتوفر حالياً تلاوة صوتية كاملة موثّقة برواية ${widget.rawiLabel} على خوادم التلاوة العامة، ولم يتم استبدالها برواية أخرى حفاظاً على دقة القراءة.',
                                style: TextStyle(
                                  fontSize: 12.2,
                                  height: 1.55,
                                  color: muted,
                                ),
                              ),
                            )
                          else
                            for (final r in widget.availableReciters)
                              _buildReciterTile(
                                r,
                                ctrl,
                                cardBg,
                                textColor,
                                muted,
                                borderColor,
                              ),
                          const SizedBox(height: 14),
                          _sectionTitle(
                            'التحميل أوفلاين (المحفوظ: $mb م.ب)',
                            CupertinoIcons.cloud_download,
                            _emerald,
                            textColor,
                          ),
                          _buildDownloadCard(
                            ctrl,
                            mb,
                            cardBg,
                            muted,
                            borderColor,
                          ),
                          if (ctrl.error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                ctrl.error!,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFFDC0000),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
