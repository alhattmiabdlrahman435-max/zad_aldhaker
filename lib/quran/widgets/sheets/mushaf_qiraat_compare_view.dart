import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_qiraat_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_qiraat_audio_service.dart';
import '../../services/quran_qiraat_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_qiraat_spot_card.dart' show kQiraatAccentColor;

/// Side-by-side verified comparison of two selected Rawis for `(surah, ayah)`.
/// Never fabricates differences: displays only verified `QiraatWordSpot` data
/// from `QuranQiraatStore` with direct per-Rawi offline-cached audio playback.
class MushafQiraatCompareView extends StatelessWidget {
  final int surahNumber;
  final int ayahNumber;
  final int rawiAId;
  final int rawiBId;
  final ValueChanged<int> onChangeRawiA;
  final ValueChanged<int> onChangeRawiB;
  final Color cardBg;
  final Color secondary;

  const MushafQiraatCompareView({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.rawiAId,
    required this.rawiBId,
    required this.onChangeRawiA,
    required this.onChangeRawiB,
    required this.cardBg,
    required this.secondary,
  });

  static QiraatReadingVariant? _variantFor(QiraatWordSpot spot, int rawiId) {
    for (final v in spot.variants) {
      if (v.rawiIds.contains(rawiId)) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = QuranQiraatStore.instance;
    final audio = QuranQiraatAudioService.instance;
    final spots = store.getAyahSpots(surahNumber, ayahNumber);
    final rawiA = qiraatRawiById(rawiAId);
    final rawiB = qiraatRawiById(rawiBId);

    final relevant = spots.where((sp) {
      return _variantFor(sp, rawiAId) != null || _variantFor(sp, rawiBId) != null;
    }).toList(growable: false);

    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: kQiraatAccentColor.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مقارنة راويين — سورة ${QuranSurahMetadata.nameAr(surahNumber)} • آية ${toArabicIndicDigits(ayahNumber)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: kQiraatAccentColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _RawiDropdown(
                          label: 'الراوي الأول',
                          value: rawiAId,
                          onChanged: onChangeRawiA,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _RawiDropdown(
                          label: 'الراوي الثاني',
                          value: rawiBId,
                          onChanged: onChangeRawiB,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (relevant.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'لا توجد مواضع خلاف مسجلة بين ${rawiA?.nameAr ?? ''} و${rawiB?.nameAr ?? ''} في هذه الآية.',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              for (final sp in relevant)
                _buildComparisonCard(
                  sp: sp,
                  rawiA: rawiA,
                  rawiB: rawiB,
                  audio: audio,
                ),
          ],
        );
      },
    );
  }

  Widget _buildComparisonCard({
    required QiraatWordSpot sp,
    required QiraatRawiMeta? rawiA,
    required QiraatRawiMeta? rawiB,
    required QuranQiraatAudioService audio,
  }) {
    final varA = _variantFor(sp, rawiAId);
    final varB = _variantFor(sp, rawiBId);
    final differs = varA != null &&
        varB != null &&
        varA.readingText.trim() != varB.readingText.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (differs ? kQiraatAccentColor : AppColors.primary)
              .withValues(alpha: 0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '﴿${sp.ayahWord}﴾',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: kQiraatAccentColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (differs ? kQiraatAccentColor : AppColors.primary)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  differs ? 'موضع خلاف' : 'متفقان في هذا الموضع',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: differs ? kQiraatAccentColor : AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildSideColumn(
                  title: rawiA?.nameAr ?? '$rawiAId',
                  variant: varA,
                  rawiId: rawiAId,
                  accent: kQiraatAccentColor,
                  audio: audio,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSideColumn(
                  title: rawiB?.nameAr ?? '$rawiBId',
                  variant: varB,
                  rawiId: rawiBId,
                  accent: AppColors.primary,
                  audio: audio,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSideColumn({
    required String title,
    required QiraatReadingVariant? variant,
    required int rawiId,
    required Color accent,
    required QuranQiraatAudioService audio,
  }) {
    final url = variant?.audioUrlsByRawi[rawiId];
    final isPlaying = url != null && audio.playingUrl == url;
    final progress = url != null ? audio.downloadProgressFor(url) : null;
    final isCached = url != null && audio.isCachedInMemory(url);

    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              if (url != null) ...[
                InkWell(
                  onTap: () => unawaited(audio.togglePlay(url)),
                  child: Icon(
                    isPlaying
                        ? CupertinoIcons.stop_circle_fill
                        : CupertinoIcons.play_circle_fill,
                    size: 20,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: progress != null
                      ? null
                      : () => unawaited(audio.ensureCached(url)),
                  child: progress != null
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          isCached
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.cloud_download,
                          size: 16,
                          color: isCached ? AppColors.primary : secondary,
                        ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Text(
            variant?.readingText ?? 'غير مسجل في هذا الموضع',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.45,
              color: variant == null ? secondary : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _RawiDropdown extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  const _RawiDropdown({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value,
          isExpanded: true,
          isDense: true,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).textTheme.bodyMedium?.color,
          ),
          items: [
            for (final r in kTwentyRawis)
              DropdownMenuItem<int>(
                value: r.id,
                child: Text(r.nameAr, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}
