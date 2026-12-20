import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getPageNumber, getVerse;
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_mutashabihat_pack_store.dart';
import '../../services/quran_similarity_service.dart';
import '../../services/quran_tafsir_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Tab 1 body inside `غريب ومتشابهات`: combines verified on-demand scholarly
/// Mutashabihat rules (`similar.json.gz`) with instant local n-gram matches.
class MushafMutashabihatTabBody extends StatefulWidget {
  final int surahNumber;
  final int ayahNumber;
  final bool isDark;
  final List<SimilarAyahMatch> localMatches;
  final void Function(int surah, int ayah) onJumpToAyah;

  const MushafMutashabihatTabBody({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.isDark,
    required this.localMatches,
    required this.onJumpToAyah,
  });

  @override
  State<MushafMutashabihatTabBody> createState() =>
      _MushafMutashabihatTabBodyState();
}

class _MushafMutashabihatTabBodyState extends State<MushafMutashabihatTabBody> {
  final _packStore = QuranMutashabihatPackStore.instance;
  bool _downloadFailed = false;

  @override
  void initState() {
    super.initState();
    _packStore.ensureLoaded();
  }

  Future<void> _download() async {
    setState(() => _downloadFailed = false);
    final ok = await _packStore.downloadAndInstall();
    if (!mounted) return;
    if (!ok) setState(() => _downloadFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    final secondary =
        widget.isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = widget.isDark ? const Color(0xFF212E29) : Colors.white;

    return ValueListenableBuilder<bool>(
      valueListenable: _packStore.installedNotifier,
      builder: (_, isInstalled, _) => ValueListenableBuilder<double?>(
        valueListenable: _packStore.downloadProgressNotifier,
        builder: (_, progress, _) {
          final rules = isInstalled
              ? _packStore.getAyahRules(widget.surahNumber, widget.ayahNumber)
              : const <MutashabihatRuleGroup>[];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            children: [
              if (!isInstalled)
                GharibMutashabihatDownloadBanner(
                  title: 'ضوابط المتشابهات العلمية (٤٬٣٠٧ ضابطاً)',
                  subtitle:
                      'ضوابط الحفاظ ومواضع الآيات المتشابهة من Quranpedia (دون إنترنت)',
                  progress: progress,
                  failed: _downloadFailed,
                  isDark: widget.isDark,
                  onDownload: _download,
                  onCancel: _packStore.cancelDownload,
                ),
              if (rules.isNotEmpty) ...[
                const Text(
                  'ضوابط المتشابهات (الموسوعة القرآنية)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                ...rules.map(
                  (r) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.note,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final ref in r.ayahs) ...[
                          _SimilarRuleAyahTile(
                            surah: ref.surah,
                            ayah: ref.ayah,
                            isCurrent: ref.surah == widget.surahNumber &&
                                ref.ayah == widget.ayahNumber,
                            isDark: widget.isDark,
                            onTap: () {
                              Navigator.pop(context);
                              widget.onJumpToAyah(ref.surah, ref.ayah);
                            },
                          ),
                          const SizedBox(height: 6),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          'المصدر: ${QuranMutashabihatPackStore.sourceName}',
                          style: TextStyle(fontSize: 10.5, color: secondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (widget.localMatches.isNotEmpty) ...[
                if (rules.isNotEmpty) const SizedBox(height: 6),
                const Text(
                  'المتشابهات اللفظية المباشرة (محلي)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                ...widget.localMatches.map(
                  (m) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.25),
                      ),
                    ),
                    child: ListTile(
                      onTap: () {
                        Navigator.pop(context);
                        widget.onJumpToAyah(m.surah, m.ayah);
                      },
                      title: Text(
                        m.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.65,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'سورة ${QuranSurahMetadata.nameAr(m.surah)} • آية ${toArabicIndicDigits(m.ayah)} • ص ${toArabicIndicDigits(m.page)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                            if (m.sharedPhrase.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  m.sharedPhrase,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ] else if (rules.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'لم يُرصد موضع متشابه لفظياً مميزاً لهذه الآية.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: secondary),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SimilarRuleAyahTile extends StatelessWidget {
  final int surah;
  final int ayah;
  final bool isCurrent;
  final bool isDark;
  final VoidCallback onTap;

  const _SimilarRuleAyahTile({
    required this.surah,
    required this.ayah,
    required this.isCurrent,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final verseText = QuranTafsirService.getArabicAyahText(surah, ayah) ??
        getVerse(surah, ayah, verseEndSymbol: false);
    final page = getPageNumber(surah, ayah);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isCurrent
              ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.1)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : AppColors.background.withValues(alpha: 0.7)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isCurrent
                ? AppColors.primary.withValues(alpha: 0.45)
                : AppColors.accent.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '﴿$verseText﴾',
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontSize: 14,
                height: 1.7,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'سورة ${QuranSurahMetadata.nameAr(surah)} • آية ${toArabicIndicDigits(ayah)} • ص ${toArabicIndicDigits(page)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ),
                if (isCurrent)
                  const Text(
                    'الآية الحالية',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared compact on-demand download banner for Gharib & Mutashabihat packs.
class GharibMutashabihatDownloadBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final double? progress;
  final bool failed;
  final bool isDark;
  final VoidCallback onDownload;
  final VoidCallback onCancel;

  const GharibMutashabihatDownloadBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.failed,
    required this.isDark,
    required this.onDownload,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: secondary, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (progress != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 2.5,
                  ),
                ),
                IconButton(
                  tooltip: 'إلغاء التنزيل',
                  onPressed: onCancel,
                  icon: const Icon(CupertinoIcons.xmark_circle, size: 20),
                ),
              ],
            )
          else
            FilledButton.tonalIcon(
              onPressed: onDownload,
              icon: Icon(
                failed
                    ? CupertinoIcons.refresh
                    : CupertinoIcons.cloud_download,
                size: 16,
              ),
              label: Text(
                failed ? 'إعادة' : 'تنزيل',
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
