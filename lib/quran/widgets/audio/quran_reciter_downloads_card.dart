import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../services/quran_audio_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

class QuranOfflineReciterDownloadsCard extends StatelessWidget {
  final QuranAudioService audio;
  final QuranReaderSettings draft;
  final int currentSurah;
  final int currentPage;
  final String surahName;
  final bool surahDownloaded;
  final bool pageDownloaded;
  final bool isDark;
  final Future<void> Function() onRefreshDownloadFlags;

  const QuranOfflineReciterDownloadsCard({
    super.key,
    required this.audio,
    required this.draft,
    required this.currentSurah,
    required this.currentPage,
    required this.surahName,
    required this.surahDownloaded,
    required this.pageDownloaded,
    required this.isDark,
    required this.onRefreshDownloadFlags,
  });

  @override
  Widget build(BuildContext context) {
    Future<void> refreshDownloadFlags() => onRefreshDownloadFlags();
    return ListenableBuilder(
                            listenable: audio,
                            builder: (ctx, _) {
                              final dl = audio.downloadProgress;
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF212E29)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          CupertinoIcons.arrow_down_circle_fill,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'الاستماع بدون إنترنت (${draft.reciter.nameAr})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    if (dl != null && dl.isDownloading) ...[
                                      Text(
                                        'جاري تحميل ${dl.labelAr}: ${toArabicIndicDigits(dl.completedFiles)} / ${toArabicIndicDigits(dl.totalFiles)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      LinearProgressIndicator(
                                        value: dl.fraction,
                                        backgroundColor: AppColors.accent
                                            .withValues(alpha: 0.18),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                              AppColors.primary,
                                            ),
                                      ),
                                      Align(
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: TextButton(
                                          onPressed: audio.cancelDownload,
                                          child: const Text('إلغاء التحميل'),
                                        ),
                                      ),
                                    ] else ...[
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: surahDownloaded
                                                  ? null
                                                  : () async {
                                                      await audio.downloadSurah(
                                                        currentSurah,
                                                        reciterOverride:
                                                            draft.reciter,
                                                        surahNameAr: surahName,
                                                      );
                                                      await refreshDownloadFlags();
                                                    },
                                              icon: Icon(
                                                surahDownloaded
                                                    ? CupertinoIcons
                                                          .checkmark_seal_fill
                                                    : CupertinoIcons
                                                          .cloud_download,
                                                size: 16,
                                              ),
                                              label: Text(
                                                surahDownloaded
                                                    ? 'سورة $surahName محمّلة'
                                                    : 'تحميل سورة $surahName',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: pageDownloaded
                                                  ? null
                                                  : () async {
                                                      await audio.downloadPage(
                                                        currentPage,
                                                        reciterOverride:
                                                            draft.reciter,
                                                      );
                                                      await refreshDownloadFlags();
                                                    },
                                              icon: Icon(
                                                pageDownloaded
                                                    ? CupertinoIcons
                                                          .checkmark_seal_fill
                                                    : CupertinoIcons
                                                          .doc_on_clipboard,
                                                size: 16,
                                              ),
                                              label: Text(
                                                pageDownloaded
                                                    ? 'صفحة ${toArabicIndicDigits(currentPage)} محمّلة'
                                                    : 'تحميل صفحة ${toArabicIndicDigits(currentPage)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (dl?.error != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            dl!.error!,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          );
  }
}

class QuranReciterPickerList extends StatelessWidget {
  final QuranReaderSettings draft;
  final bool isDark;
  final Future<void> Function(String reciterId) onSelectReciter;

  const QuranReciterPickerList({
    super.key,
    required this.draft,
    required this.isDark,
    required this.onSelectReciter,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                          const Text(
                            'اختر القارئ والرواية',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...QuranReciter.all.map((rec) {
                            final selected = draft.reciterId == rec.id;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  await onSelectReciter(rec.id);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.primary.withValues(
                                            alpha: 0.12,
                                          )
                                        : (isDark
                                              ? const Color(0xFF212E29)
                                              : Colors.white),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.primary
                                          : AppColors.accent.withValues(
                                              alpha: 0.22,
                                            ),
                                      width: selected ? 1.8 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        selected
                                            ? CupertinoIcons
                                                  .checkmark_circle_fill
                                            : CupertinoIcons.mic_circle,
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.accent,
                                        size: 21,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              rec.nameAr,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${rec.riwayahAr} • ${rec.styleAr}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: isDark
                                                    ? AppColors
                                                          .darkTextSecondary
                                                    : AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (rec.isEducational)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.accent.withValues(
                                              alpha: 0.18,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Text(
                                            'للحفظ',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.accent,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),

      ],
    );
  }
}
