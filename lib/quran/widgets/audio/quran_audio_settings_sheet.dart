import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_audio_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'quran_custom_ayah_range_card.dart';
import 'quran_reciter_downloads_card.dart';

Future<void> showQuranAudioSettingsSheet({
  required BuildContext context,
  required QuranReaderSettings settings,
  required int currentSurah,
  required int currentPage,
  required int currentAyah,
  required ValueChanged<QuranReaderSettings> onUpdateSettings,
  required void Function(QuranAyahRange? customRange) onStartPlayback,
}) async {
  final audio = QuranAudioService.instance;
  QuranReaderSettings draft = settings;
  final maxAyahInSurah = getVerseCount(currentSurah);
  int rangeStartAyah = 1;
  int rangeEndAyah = maxAyahInSurah;

  bool surahDownloaded = await audio.isSurahDownloaded(
    currentSurah,
    reciterId: draft.reciterId,
  );
  bool pageDownloaded = await audio.isPageDownloaded(
    currentPage,
    reciterId: draft.reciterId,
  );

  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surahName = QuranSurahMetadata.nameAr(currentSurah);

      return StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> refreshDownloadFlags() async {
            final sDl = await audio.isSurahDownloaded(
              currentSurah,
              reciterId: draft.reciterId,
            );
            final pDl = await audio.isPageDownloaded(
              currentPage,
              reciterId: draft.reciterId,
            );
            if (ctx.mounted) {
              setModalState(() {
                surahDownloaded = sDl;
                pageDownloaded = pDl;
              });
            }
          }

          void commitDraft(QuranReaderSettings next) {
            draft = next;
            onUpdateSettings(next);
            setModalState(() {});
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.86,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.speaker_2_fill,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'التلاوة الصوتية والحفظ والتحميل',
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(CupertinoIcons.xmark_circle_fill),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        children: [
                          /// Offline Download Card for Current Surah & Page
                          QuranOfflineReciterDownloadsCard(
                            audio: audio,
                            draft: draft,
                            currentSurah: currentSurah,
                            currentPage: currentPage,
                            surahName: surahName,
                            surahDownloaded: surahDownloaded,
                            pageDownloaded: pageDownloaded,
                            isDark: isDark,
                            onRefreshDownloadFlags: refreshDownloadFlags,
                          ),

                          const SizedBox(height: 16),

                          /// Repeat Scope & Hifz Loop Controls
                          const Text(
                            'نطاق التلاوة والتكرار للحفظ',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: QuranRepeatScope.values.map((scope) {
                              final selected = draft.repeatScope == scope;
                              return ChoiceChip(
                                label: Text(scope.labelAr),
                                selected: selected,
                                onSelected: (_) => commitDraft(
                                  draft.copyWith(repeatScope: scope),
                                ),
                              );
                            }).toList(),
                          ),

                          if (draft.repeatScope ==
                              QuranRepeatScope.customRange) ...[
                            const SizedBox(height: 10),
                            QuranCustomAyahRangeCard(
                              surahName: surahName,
                              maxAyahInSurah: maxAyahInSurah,
                              rangeStartAyah: rangeStartAyah,
                              rangeEndAyah: rangeEndAyah,
                              isDark: isDark,
                              onStartChanged: (v) {
                                setModalState(() {
                                  rangeStartAyah = v;
                                  if (rangeEndAyah < v) rangeEndAyah = v;
                                });
                              },
                              onEndChanged: (v) =>
                                  setModalState(() => rangeEndAyah = v),
                            ),
                          ],

                          const SizedBox(height: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'تكرار كل آية:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [1, 2, 3, 5, 10].map((cnt) {
                                  final sel = draft.ayahRepeatCount == cnt;
                                  return ChoiceChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('${toArabicIndicDigits(cnt)}×'),
                                    selected: sel,
                                    onSelected: (_) => commitDraft(
                                      draft.copyWith(ayahRepeatCount: cnt),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),

                          if (draft.repeatScope !=
                              QuranRepeatScope.continuous) ...[
                            const SizedBox(height: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'تكرار المقطع:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [1, 2, 3, 5, 0].map((cnt) {
                                    final sel = draft.rangeRepeatCount == cnt;
                                    return ChoiceChip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        cnt == 0
                                            ? '∞'
                                            : '${toArabicIndicDigits(cnt)}×',
                                      ),
                                      selected: sel,
                                      onSelected: (_) => commitDraft(
                                        draft.copyWith(rangeRepeatCount: cnt),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'سرعة التلاوة:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [0.75, 1.0, 1.25, 1.5].map((spd) {
                                  final sel =
                                      (draft.playbackSpeed - spd).abs() < 0.05;
                                  return ChoiceChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('${spd}x'),
                                    selected: sel,
                                    onSelected: (_) => commitDraft(
                                      draft.copyWith(playbackSpeed: spd),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'وقفة الترديد بين الآيات (للحافظ):',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [0, 2, 4, 6, 10].map((sec) {
                                  final sel = draft.interAyahPauseSeconds == sec;
                                  return ChoiceChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      sec == 0
                                          ? 'بدون'
                                          : '${toArabicIndicDigits(sec)} ث',
                                    ),
                                    selected: sel,
                                    onSelected: (_) => commitDraft(
                                      draft.copyWith(interAyahPauseSeconds: sec),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'قلب الصفحة تلقائياً مع القارئ',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            value: draft.autoTurnPage,
                            onChanged: (v) =>
                                commitDraft(draft.copyWith(autoTurnPage: v)),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'نطق الكلمة صوتياً عند لمسها',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: const Text(
                              'تشغيل النطق الفردي للكلمة القرآنية مع بطاقة التجويد والمعنى',
                              style: TextStyle(fontSize: 12),
                            ),
                            value: draft.playWordOnTap,
                            onChanged: (v) =>
                                commitDraft(draft.copyWith(playWordOnTap: v)),
                          ),

                          const Divider(height: 22),

                          /// Reciters List (Grouped with Riwayah & Educational badges)
                          QuranReciterPickerList(
                            draft: draft,
                            isDark: isDark,
                            onSelectReciter: (reciterId) async {
                              commitDraft(
                                draft.copyWith(reciterId: reciterId),
                              );
                              await refreshDownloadFlags();
                            },
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            final custom =
                                draft.repeatScope ==
                                    QuranRepeatScope.customRange
                                ? QuranAyahRange(
                                    startSurah: currentSurah,
                                    startAyah: rangeStartAyah,
                                    endSurah: currentSurah,
                                    endAyah: rangeEndAyah,
                                  )
                                : null;
                            onStartPlayback(custom);
                          },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            draft.repeatScope == QuranRepeatScope.customRange
                                ? 'بدء التلاوة (آية ${toArabicIndicDigits(rangeStartAyah)} - ${toArabicIndicDigits(rangeEndAyah)})'
                                : 'بدء التلاوة الآن (سورة $surahName • آية ${toArabicIndicDigits(currentAyah)})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
