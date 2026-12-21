import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_audio_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Section 3 Hifz Loop / Range Repeat picker sheet (supports background MediaSession).
Future<void> showNahhasHifzLoopSheet({
  required BuildContext context,
  required int initialSurah,
  required int initialAyah,
  required NahhasAyahRectsData ayahRects,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasHifzLoopBody(
      initialSurah: initialSurah,
      initialAyah: initialAyah,
      ayahRects: ayahRects,
    ),
  );
}

class _NahhasHifzLoopBody extends StatefulWidget {
  const _NahhasHifzLoopBody({
    required this.initialSurah,
    required this.initialAyah,
    required this.ayahRects,
  });

  final int initialSurah;
  final int initialAyah;
  final NahhasAyahRectsData ayahRects;

  @override
  State<_NahhasHifzLoopBody> createState() => _NahhasHifzLoopBodyState();
}

class _NahhasHifzLoopBodyState extends State<_NahhasHifzLoopBody> {
  late int _startSurah;
  late int _startAyah;
  late int _endSurah;
  late int _endAyah;
  int _ayahRepeats = 3;
  int _rangeRepeats = 3; // 0 = infinity

  static const _ayahOptions = [1, 2, 3, 5, 7, 10];
  static const _rangeOptions = [1, 2, 3, 5, 10, 0];

  @override
  void initState() {
    super.initState();
    final existing = NahhasAudioController.instance.hifzConfig;
    if (existing != null) {
      _startSurah = existing.startSurah;
      _startAyah = existing.startAyah;
      _endSurah = existing.endSurah;
      _endAyah = existing.endAyah;
      _ayahRepeats = existing.ayahRepeatCount;
      _rangeRepeats = existing.rangeRepeatCount;
    } else {
      _startSurah = widget.initialSurah.clamp(1, 114);
      final maxA = _maxAyah(_startSurah);
      _startAyah = widget.initialAyah.clamp(1, maxA);
      _endSurah = _startSurah;
      _endAyah = (_startAyah + 4).clamp(1, maxA);
    }
  }

  final Map<int, int> _maxAyahCache = {};

  int _maxAyah(int surah) {
    return _maxAyahCache.putIfAbsent(surah, () {
      var maxA = 1;
      for (var p = 1; p <= widget.ayahRects.totalPages; p++) {
        for (final o in widget.ayahRects.ayahsOnPage(p)) {
          if (o.surah == surah && o.ayahMadani > maxA) maxA = o.ayahMadani;
        }
      }
      return maxA;
    });
  }

  void _ensureValidRange() {
    if (_endSurah < _startSurah) _endSurah = _startSurah;
    _startAyah = _startAyah.clamp(1, _maxAyah(_startSurah));
    _endAyah = _endAyah.clamp(1, _maxAyah(_endSurah));
    if (_startSurah == _endSurah && _endAyah < _startAyah) {
      _endAyah = _startAyah;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
    final ctrl = NahhasAudioController.instance;
    final config = NahhasHifzLoopConfig(
      startSurah: _startSurah,
      startAyah: _startAyah,
      endSurah: _endSurah,
      endAyah: _endAyah,
      ayahRepeatCount: _ayahRepeats,
      rangeRepeatCount: _rangeRepeats,
    );
    final previewCount = config.buildRangeQueue(widget.ayahRects).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.86),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(CupertinoIcons.repeat, color: AppColors.primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'مُكرّر الحفظ والنطاق الصوتي',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildBoundRow(
                  label: 'بداية النطاق',
                  surah: _startSurah,
                  ayah: _startAyah,
                  cardBg: cardBg,
                  textColor: textColor,
                  muted: muted,
                  onSurahChanged: (s) => setState(() {
                    _startSurah = s;
                    _startAyah = 1;
                    _ensureValidRange();
                  }),
                  onAyahChanged: (a) => setState(() {
                    _startAyah = a;
                    _ensureValidRange();
                  }),
                ),
                const SizedBox(height: 8),
                _buildBoundRow(
                  label: 'نهاية النطاق',
                  surah: _endSurah,
                  ayah: _endAyah,
                  cardBg: cardBg,
                  textColor: textColor,
                  muted: muted,
                  onSurahChanged: (s) => setState(() {
                    _endSurah = s;
                    _endAyah = _maxAyah(s).clamp(1, 10);
                    _ensureValidRange();
                  }),
                  onAyahChanged: (a) => setState(() {
                    _endAyah = a;
                    _ensureValidRange();
                  }),
                ),
                const SizedBox(height: 12),
                Text(
                  'تكرار الآية الواحدة',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final n in _ayahOptions)
                      ChoiceChip(
                        label: Text('${toArabicIndicDigits(n)}×'),
                        selected: _ayahRepeats == n,
                        onSelected: (_) => setState(() => _ayahRepeats = n),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'تكرار النطاق الكامل',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final n in _rangeOptions)
                      ChoiceChip(
                        key: Key('nahhas_hifz_range_rep_$n'),
                        label: Text(n == 0 ? '∞ لا نهائي' : '${toArabicIndicDigits(n)}×'),
                        selected: _rangeRepeats == n,
                        onSelected: (_) => setState(() => _rangeRepeats = n),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'النطاق: ${config.summaryLabel()} • ${toArabicIndicDigits(previewCount)} آية • يعمل في الخلفية',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const Key('nahhas_hifz_start_btn'),
                  onPressed: previewCount == 0
                      ? null
                      : () {
                          unawaited(ctrl.playHifzRange(config: config, rects: widget.ayahRects));
                          Navigator.of(context).pop();
                        },
                  icon: const Icon(CupertinoIcons.play_fill, size: 18),
                  label: const Text('بدء التكرار والحفظ'),
                ),
                if (ctrl.mode == NahhasPlayMode.hifzRange && ctrl.hasActiveSession) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      unawaited(ctrl.stop());
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(CupertinoIcons.stop_fill, size: 16),
                    label: const Text('إيقاف جلسة الحفظ الحالية'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBoundRow({
    required String label,
    required int surah,
    required int ayah,
    required Color cardBg,
    required Color textColor,
    required Color muted,
    required ValueChanged<int> onSurahChanged,
    required ValueChanged<int> onAyahChanged,
  }) {
    final maxA = _maxAyah(surah);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: muted.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: surah,
                    isExpanded: true,
                    items: [
                      for (var s = 1; s <= 114; s++)
                        DropdownMenuItem(
                          value: s,
                          child: Text(
                            '${toArabicIndicDigits(s)}. ${QuranSurahMetadata.nameAr(s)}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: textColor),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) onSurahChanged(v);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(CupertinoIcons.minus_circle, size: 20),
                onPressed: ayah > 1 ? () => onAyahChanged(ayah - 1) : null,
              ),
              Text(
                'آية ${toArabicIndicDigits(ayah)}',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: textColor),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(CupertinoIcons.plus_circle, size: 20),
                onPressed: ayah < maxA ? () => onAyahChanged(ayah + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
