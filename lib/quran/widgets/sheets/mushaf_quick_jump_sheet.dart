import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show
        getJuzNumber,
        getPageNumber,
        getVerseCount,
        juz,
        surah,
        totalJuzCount,
        totalSurahCount;
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_voice_recitation_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_quick_jump_wheels.dart';

/// 3-Tab Quick Navigation Modal Bottom Sheet:
/// 0: `السور (١١٤)` with normalized text + voice filter
/// 1: `الأجزاء (٣٠)`
/// 2: `انتقال مباشر` (synced 3 wheels)
Future<void> showMushafQuickJumpDialog({
  required BuildContext context,
  required int currentSurah,
  required int currentPage,
  required int currentAyah,
  required void Function({int? page, int? surah, int? ayah}) onSelectLocation,
  int initialTab = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafQuickJumpSheet(
      initialSurah: currentSurah,
      initialAyah: currentAyah,
      initialPage: currentPage,
      initialTab: initialTab,
      onSelectLocation: ({int? page, int? surah, int? ayah}) {
        Navigator.pop(ctx);
        onSelectLocation(page: page, surah: surah, ayah: ayah);
      },
    ),
  );
}

class _MushafQuickJumpSheet extends StatefulWidget {
  final int initialSurah;
  final int initialAyah;
  final int initialPage;
  final int initialTab;
  final void Function({int? page, int? surah, int? ayah}) onSelectLocation;

  const _MushafQuickJumpSheet({
    required this.initialSurah,
    required this.initialAyah,
    required this.initialPage,
    required this.initialTab,
    required this.onSelectLocation,
  });

  @override
  State<_MushafQuickJumpSheet> createState() => _MushafQuickJumpSheetState();
}

class _MushafQuickJumpSheetState extends State<_MushafQuickJumpSheet> {
  late int _tabIndex;
  String _surahQuery = '';
  final TextEditingController _surahCtrl = TextEditingController();
  final QuranVoiceRecitationService _voice =
      QuranVoiceRecitationService.instance;
  bool _voiceListening = false;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 2);
  }

  @override
  void dispose() {
    if (_voiceListening) {
      _voice.stopVoiceSearchCapture();
    }
    _surahCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceSurahFilter() async {
    if (_voiceListening) {
      await _voice.stopVoiceSearchCapture();
      if (mounted) setState(() => _voiceListening = false);
      return;
    }
    setState(() => _voiceListening = true);
    final ok = await _voice.startVoiceSearchCapture((spoken, isFinal) {
      if (!mounted) return;
      final norm = QuranSurahMetadata.normalizeArabicForSearch(spoken);
      _surahCtrl.text = norm;
      setState(() => _surahQuery = norm);
      if (isFinal) {
        _voice.stopVoiceSearchCapture();
        if (mounted) setState(() => _voiceListening = false);
      }
    });
    if (!ok && mounted) {
      setState(() => _voiceListening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentJuz = getJuzNumber(widget.initialSurah, widget.initialAyah);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.80,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    const Text(
                      'فهرس المصحف والانتقال السريع',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'الجزء ${toArabicIndicDigits(currentJuz)} • ص ${toArabicIndicDigits(widget.initialPage)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('السور (١١٤)', maxLines: 1),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('الأجزاء (٣٠)', maxLines: 1),
                    ),
                    ButtonSegment(
                      value: 2,
                      label: Text('انتقال مباشر', maxLines: 1),
                    ),
                  ],
                  selected: {_tabIndex},
                  onSelectionChanged: (sel) =>
                      setState(() => _tabIndex = sel.first),
                ),
              ),
              Expanded(
                child: switch (_tabIndex) {
                  0 => _buildSurahList(isDark),
                  1 => _buildJuzList(isDark),
                  _ => MushafQuickJumpWheelsTab(
                      initialSurah: widget.initialSurah,
                      initialAyah: widget.initialAyah,
                      initialPage: widget.initialPage,
                      onSelectLocation: widget.onSelectLocation,
                    ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurahList(bool isDark) {
    final norm = QuranSurahMetadata.normalizeArabicForSearch(_surahQuery);
    final filtered = surah.where((s) {
      if (norm.isEmpty) return true;
      final id = s['id'] as int;
      final ar = QuranSurahMetadata.normalizeArabicForSearch(
        QuranSurahMetadata.nameAr(id),
      );
      final raw = QuranSurahMetadata.normalizeArabicForSearch(
        s['arabic'] as String? ?? '',
      );
      final eng = (s['name'] as String? ?? '').toLowerCase();
      return ar.contains(norm) ||
          raw.contains(norm) ||
          '$id' == norm ||
          eng.contains(norm.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _surahCtrl,
                  onChanged: (v) => setState(() => _surahQuery = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم السورة أو رقمها...',
                    prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                    suffixIcon: _surahQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _surahCtrl.clear();
                              setState(() => _surahQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: isDark ? const Color(0xFF212E29) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _voiceListening ? Colors.redAccent : AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _toggleVoiceSurahFilter,
                icon: Icon(
                  _voiceListening
                      ? CupertinoIcons.stop_fill
                      : CupertinoIcons.mic_fill,
                  size: 16,
                ),
                label: Text(
                  _voiceListening ? 'استماع...' : 'صوتي',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (_, idx) {
              final id = filtered[idx]['id'] as int;
              final startPage = getPageNumber(id, 1);
              final ayahCount = getVerseCount(id);
              final isCurrent = id == widget.initialSurah;
              final place = QuranSurahMetadata.revelationLabel(id);

              return Material(
                color: isCurrent
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : (isDark ? const Color(0xFF212E29) : Colors.white),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => widget.onSelectLocation(
                    surah: id,
                    page: startPage,
                    ayah: 1,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCurrent
                            ? AppColors.primary
                            : AppColors.accent.withValues(alpha: 0.20),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            toArabicIndicDigits(id),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'سورة ${QuranSurahMetadata.nameAr(id)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                '$place • ${toArabicIndicDigits(ayahCount)} آية',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'ص ${toArabicIndicDigits(startPage)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildJuzList(bool isDark) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
      itemCount: totalJuzCount,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final juzNum = idx + 1;
        final j = juz[idx];
        final versesMap = Map<int, List<int>>.from(j['verses'] as Map);
        final firstSurah = versesMap.keys.first.clamp(1, totalSurahCount);
        final firstAyah = versesMap[firstSurah]!.first;
        final startPage = getPageNumber(firstSurah, firstAyah);

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF212E29) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.22)),
          ),
          child: ListTile(
            onTap: () => widget.onSelectLocation(
              page: startPage,
              surah: firstSurah,
              ayah: firstAyah,
            ),
            leading: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                toArabicIndicDigits(juzNum),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
            title: Text(
              'الجزء ${toArabicIndicDigits(juzNum)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'يبدأ من سورة ${QuranSurahMetadata.nameAr(firstSurah)} • آية ${toArabicIndicDigits(firstAyah)}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Text(
              'ص ${toArabicIndicDigits(startPage)}',
              style: const TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      },
    );
  }
}
