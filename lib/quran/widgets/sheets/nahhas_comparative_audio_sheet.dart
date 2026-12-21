import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_comparative_audio_player.dart';
import '../../services/nahhas_qiraat_decoder.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Modal sheet for `[1.3]` 20-Riwayah Comparative Ayah Audio.
Future<void> showNahhasComparativeAudioSheet({
  required BuildContext context,
  required NahhasAyahObject ayahObject,
  required String verseText,
}) async {
  await NahhasQiraatDecoder.instance.ensureLoaded();
  if (!context.mounted) return;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasComparativeAudioBody(
      ayahObject: ayahObject,
      verseText: verseText,
    ),
  );
}

class _NahhasComparativeAudioBody extends StatefulWidget {
  const _NahhasComparativeAudioBody({
    required this.ayahObject,
    required this.verseText,
  });

  final NahhasAyahObject ayahObject;
  final String verseText;

  @override
  State<_NahhasComparativeAudioBody> createState() =>
      _NahhasComparativeAudioBodyState();
}

class _NahhasComparativeAudioBodyState
    extends State<_NahhasComparativeAudioBody> {
  final NahhasComparativeAudioPlayer _player = NahhasComparativeAudioPlayer();
  NahhasComparativeFilter _filter = NahhasComparativeFilter.all;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
    final diffCol = isDark ? const Color(0xFFFF6B6B) : const Color(0xFFC62828);
    final surahName = QuranSurahMetadata.nameAr(widget.ayahObject.surah);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: _player,
          builder: (_, _) {
            final allItems = _player.buildItems(
              widget.ayahObject.surah,
              widget.ayahObject.ayahKufi,
            );
            final filtered = _player.filterItems(allItems, _filter);
            final ayahAvailFiltered = filtered
                .where((e) => e.hasAyahByAyah)
                .toList(growable: false);

            int countAyah(NahhasComparativeFilter f) => _player
                .filterItems(allItems, f)
                .where((e) => e.hasAyahByAyah)
                .length;

            final allAyahCnt = countAyah(NahhasComparativeFilter.all);
            final sevenAyahCnt = countAyah(NahhasComparativeFilter.seven);
            final threeAyahCnt = countAyah(NahhasComparativeFilter.three);
            final diffItems = _player.filterItems(
              allItems,
              NahhasComparativeFilter.differing,
            );
            final diffAyahCnt = diffItems.where((e) => e.hasAyahByAyah).length;

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.88,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.waveform_path_ecg,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الاستماع المقارن بالروايات العشرين',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'سورة $surahName • الآية ${toArabicIndicDigits(widget.ayahObject.ayahMadani)}',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            CupertinoIcons.xmark_circle_fill,
                            color: muted,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip(
                            NahhasComparativeFilter.all,
                            'الكل (${toArabicIndicDigits(allAyahCnt)} بالآية)',
                          ),
                          const SizedBox(width: 6),
                          _filterChip(
                            NahhasComparativeFilter.ayahOnly,
                            'الآية متاح فقط (${toArabicIndicDigits(allAyahCnt)})',
                          ),
                          const SizedBox(width: 6),
                          _filterChip(
                            NahhasComparativeFilter.differing,
                            'المخالفة لحفص (${toArabicIndicDigits(diffAyahCnt)}/${toArabicIndicDigits(diffItems.length)})',
                          ),
                          const SizedBox(width: 6),
                          _filterChip(
                            NahhasComparativeFilter.seven,
                            'السبعة ١٤ (${toArabicIndicDigits(sevenAyahCnt)} بالآية)',
                          ),
                          const SizedBox(width: 6),
                          _filterChip(
                            NahhasComparativeFilter.three,
                            'الثلاثة ٦ (${toArabicIndicDigits(threeAyahCnt)} بالآية)',
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('nahhas_compare_play_all_btn'),
                            onPressed: ayahAvailFiltered.isEmpty
                                ? null
                                : () => unawaited(
                                    _player.playAllAyahSequential(
                                      filtered,
                                      widget.ayahObject,
                                    ),
                                  ),
                            icon: const Icon(
                              CupertinoIcons.play_fill,
                              size: 16,
                            ),
                            label: Text(
                              'تشغيل الكل تتابعياً — آية بآية (${toArabicIndicDigits(ayahAvailFiltered.length)})',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (_player.isPlaying || _player.isLoading) ...[
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: () => unawaited(_player.stop()),
                            icon: const Icon(
                              CupertinoIcons.stop_fill,
                              size: 18,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_player.error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Text(
                        _player.error!,
                        style: TextStyle(fontSize: 11.5, color: diffCol),
                      ),
                    ),
                  Flexible(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) => _buildRawiCard(
                        item: filtered[idx],
                        cardBg: cardBg,
                        textColor: textColor,
                        muted: muted,
                        diffCol: diffCol,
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

  Widget _filterChip(NahhasComparativeFilter f, String label) {
    return ChoiceChip(
      key: Key('nahhas_compare_filter_${f.name}'),
      label: Text(
        label,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
      selected: _filter == f,
      onSelected: (_) => setState(() => _filter = f),
    );
  }

  Widget _buildRawiCard({
    required NahhasComparativeRawiItem item,
    required Color cardBg,
    required Color textColor,
    required Color muted,
    required Color diffCol,
  }) {
    final isCurrent = _player.playingRawiIndex == item.rawiIndex;
    final rec = item.selectedReciter;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isCurrent ? AppColors.primary.withValues(alpha: 0.08) : cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent
              ? AppColors.primary
              : item.differsFromHafs
              ? diffCol.withValues(alpha: 0.35)
              : muted.withValues(alpha: 0.18),
          width: isCurrent ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.rawiName,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isCurrent ? AppColors.primary : textColor,
                            ),
                          ),
                        ),
                        if (item.differsFromHafs) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: diffCol.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'مخالف لحفص',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: diffCol,
                              ),
                            ),
                          ),
                        ],
                        if (!item.hasAyahByAyah) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: muted.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'سورة كاملة',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: muted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (rec != null)
                      Text(
                        rec.nameAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                key: Key('nahhas_compare_play_rawi_${item.rawiIndex}'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed: rec == null
                    ? null
                    : () {
                        if (isCurrent && _player.isPlaying) {
                          unawaited(_player.stop());
                        } else {
                          unawaited(
                            _player.playSingle(item, widget.ayahObject),
                          );
                        }
                      },
                icon: isCurrent && _player.isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        isCurrent && _player.isPlaying
                            ? CupertinoIcons.stop_fill
                            : CupertinoIcons.play_arrow_solid,
                        size: 15,
                      ),
                label: Text(
                  isCurrent && _player.isPlaying
                      ? 'إيقاف'
                      : (item.hasAyahByAyah ? 'تشغيل الآية' : 'تشغيل السورة'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (item.diffSummary != null && item.diffSummary!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.diffSummary!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: diffCol, height: 1.4),
            ),
          ],
          if (item.reciters.length > 1) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final r in item.reciters)
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      r.nameAr.split('—').first.trim(),
                      style: const TextStyle(fontSize: 10.5),
                    ),
                    selected: rec?.id == r.id,
                    onSelected: (_) =>
                        _player.selectReciterForRawi(item.rawiIndex, r),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
