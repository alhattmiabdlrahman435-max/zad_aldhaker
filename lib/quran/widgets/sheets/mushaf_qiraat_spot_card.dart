import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_qiraat_models.dart';
import '../../services/quran_qiraat_audio_service.dart';
import '../../services/quran_qiraat_store.dart';

const Color kQiraatAccentColor = Color(0xFF7B2D8E);

/// Renders one divergence word spot inside `MushafQiraatSheet`, showing
/// every reading variant, attributed Rawis, inline audio playback, and source.
class QiraatSpotCard extends StatelessWidget {
  final QiraatWordSpot spot;
  final int? selectedRawiId;
  final Color cardBg;
  final Color secondary;
  final String? playingUrl;
  final bool isLoadingAudio;
  final ValueChanged<String> onToggleAudio;

  const QiraatSpotCard({
    super.key,
    required this.spot,
    required this.selectedRawiId,
    required this.cardBg,
    required this.secondary,
    required this.playingUrl,
    required this.isLoadingAudio,
    required this.onToggleAudio,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kQiraatAccentColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '﴿${spot.ayahWord}﴾',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: kQiraatAccentColor,
            ),
          ),
          const SizedBox(height: 8),
          for (final v in spot.variants) _buildVariantTile(v),
          Text(
            'المصدر: ${QuranQiraatStore.sourceName}',
            style: TextStyle(fontSize: 10.5, color: secondary),
          ),
        ],
      ),
    );
  }

  Widget _buildVariantTile(QiraatReadingVariant v) {
    final audioRid = selectedRawiId != null &&
            v.audioUrlsByRawi.containsKey(selectedRawiId)
        ? selectedRawiId
        : v.audioUrlsByRawi.keys.firstOrNull;
    final audioUrl = audioRid != null ? v.audioUrlsByRawi[audioRid] : null;
    final isThisPlaying = audioUrl != null && playingUrl == audioUrl;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kQiraatAccentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  v.readingText,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.55,
                  ),
                ),
              ),
              if (audioUrl != null) ...[
                IconButton(
                  tooltip: isThisPlaying ? 'إيقاف الصوت' : 'استماع للقراءة',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onToggleAudio(audioUrl),
                  icon: (isThisPlaying && isLoadingAudio)
                      ? const CupertinoActivityIndicator(radius: 9)
                      : Icon(
                          isThisPlaying
                              ? CupertinoIcons.stop_circle_fill
                              : CupertinoIcons.play_circle_fill,
                          color: kQiraatAccentColor,
                          size: 24,
                        ),
                ),
                _OfflineCacheAudioButton(url: audioUrl, secondary: secondary),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              for (final rid in v.rawiIds)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    qiraatRawiById(rid)?.nameAr ?? '$rid',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfflineCacheAudioButton extends StatelessWidget {
  final String url;
  final Color secondary;

  const _OfflineCacheAudioButton({required this.url, required this.secondary});

  @override
  Widget build(BuildContext context) {
    final audio = QuranQiraatAudioService.instance;
    final prog = audio.downloadProgressFor(url);
    final cached = audio.isCachedInMemory(url);
    return IconButton(
      tooltip: cached ? 'محفوظ دون إنترنت' : 'حفظ للاستماع دون إنترنت',
      visualDensity: VisualDensity.compact,
      onPressed: prog != null ? null : () => unawaited(audio.ensureCached(url)),
      icon: prog != null
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(value: prog, strokeWidth: 2),
            )
          : Icon(
              cached
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.cloud_download,
              size: 18,
              color: cached ? AppColors.primary : secondary,
            ),
    );
  }
}
