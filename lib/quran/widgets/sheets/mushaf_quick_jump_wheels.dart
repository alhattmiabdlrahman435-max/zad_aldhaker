import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show
        getJuzNumber,
        getPageData,
        getPageNumber,
        getVerseCount,
        totalPagesCount,
        totalSurahCount;
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Synced 3-wheel Direct Jump tab (`السورة | الآية | الصفحة`) with
/// Arabic-Indic numerals and search filtering.
class MushafQuickJumpWheelsTab extends StatefulWidget {
  final int initialSurah;
  final int initialAyah;
  final int initialPage;
  final void Function({int? page, int? surah, int? ayah}) onSelectLocation;

  const MushafQuickJumpWheelsTab({
    super.key,
    required this.initialSurah,
    required this.initialAyah,
    required this.initialPage,
    required this.onSelectLocation,
  });

  @override
  State<MushafQuickJumpWheelsTab> createState() =>
      _MushafQuickJumpWheelsTabState();
}

class _MushafQuickJumpWheelsTabState extends State<MushafQuickJumpWheelsTab> {
  late int _selectedSurah;
  late int _selectedAyah;
  late int _selectedPage;

  late FixedExtentScrollController _surahCtrl;
  late FixedExtentScrollController _ayahCtrl;
  late FixedExtentScrollController _pageCtrl;

  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _selectedSurah = widget.initialSurah.clamp(1, totalSurahCount);
    final maxA = getVerseCount(_selectedSurah);
    _selectedAyah = widget.initialAyah.clamp(1, maxA);
    _selectedPage = widget.initialPage.clamp(1, totalPagesCount);

    _surahCtrl = FixedExtentScrollController(initialItem: _selectedSurah - 1);
    _ayahCtrl = FixedExtentScrollController(initialItem: _selectedAyah - 1);
    _pageCtrl = FixedExtentScrollController(initialItem: _selectedPage - 1);
  }

  @override
  void dispose() {
    _surahCtrl.dispose();
    _ayahCtrl.dispose();
    _pageCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _syncFromSurah(int newSurah) {
    if (_isSyncing) return;
    _isSyncing = true;
    final maxA = getVerseCount(newSurah);
    final clampedAyah = _selectedAyah.clamp(1, maxA);
    final newPage =
        getPageNumber(newSurah, clampedAyah).clamp(1, totalPagesCount);
    setState(() {
      _selectedSurah = newSurah;
      _selectedAyah = clampedAyah;
      _selectedPage = newPage;
    });
    if (_ayahCtrl.hasClients) _ayahCtrl.jumpToItem(clampedAyah - 1);
    if (_pageCtrl.hasClients) _pageCtrl.jumpToItem(newPage - 1);
    _isSyncing = false;
  }

  void _syncFromAyah(int newAyah) {
    if (_isSyncing) return;
    _isSyncing = true;
    final maxA = getVerseCount(_selectedSurah);
    final clamped = newAyah.clamp(1, maxA);
    final newPage =
        getPageNumber(_selectedSurah, clamped).clamp(1, totalPagesCount);
    setState(() {
      _selectedAyah = clamped;
      _selectedPage = newPage;
    });
    if (_pageCtrl.hasClients) _pageCtrl.jumpToItem(newPage - 1);
    _isSyncing = false;
  }

  void _syncFromPage(int newPage) {
    if (_isSyncing) return;
    _isSyncing = true;
    final p = newPage.clamp(1, totalPagesCount);
    final data = getPageData(p);
    int s = _selectedSurah;
    int a = _selectedAyah;
    if (data.isNotEmpty) {
      s = (data.first['surah'] as num).toInt().clamp(1, totalSurahCount);
      a = (data.first['start'] as num).toInt().clamp(1, getVerseCount(s));
    }
    setState(() {
      _selectedPage = p;
      _selectedSurah = s;
      _selectedAyah = a;
    });
    if (_surahCtrl.hasClients) _surahCtrl.jumpToItem(s - 1);
    if (_ayahCtrl.hasClients) _ayahCtrl.jumpToItem(a - 1);
    _isSyncing = false;
  }

  void _onSearchSubmitted(String raw) {
    final norm = QuranSurahMetadata.normalizeArabicForSearch(raw).trim();
    if (norm.isEmpty) return;

    final colonMatch = RegExp(r'^(\d+)[:\s]+(\d+)$').firstMatch(norm);
    if (colonMatch != null) {
      final s = int.tryParse(colonMatch.group(1)!);
      final a = int.tryParse(colonMatch.group(2)!);
      if (s != null && s >= 1 && s <= totalSurahCount && a != null) {
        final clampedA = a.clamp(1, getVerseCount(s));
        _syncFromSurah(s);
        if (_surahCtrl.hasClients) _surahCtrl.jumpToItem(s - 1);
        _syncFromAyah(clampedA);
        if (_ayahCtrl.hasClients) _ayahCtrl.jumpToItem(clampedA - 1);
        return;
      }
    }

    final numVal = int.tryParse(norm);
    if (numVal != null) {
      if (numVal >= 1 && numVal <= totalPagesCount) {
        _syncFromPage(numVal);
        if (_pageCtrl.hasClients) _pageCtrl.jumpToItem(numVal - 1);
      }
      return;
    }

    for (int s = 1; s <= totalSurahCount; s++) {
      final ar = QuranSurahMetadata.normalizeArabicForSearch(
        QuranSurahMetadata.nameAr(s),
      );
      if (ar.contains(norm)) {
        _syncFromSurah(s);
        if (_surahCtrl.hasClients) _surahCtrl.jumpToItem(s - 1);
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxAyahs = getVerseCount(_selectedSurah);
    final juzNum = getJuzNumber(_selectedSurah, _selectedAyah);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            controller: _searchCtrl,
            onChanged: _onSearchSubmitted,
            decoration: InputDecoration(
              hintText: 'اكتب اسم سورة أو رقم صفحة أو الآية (مثل 2:255)...',
              prefixIcon: const Icon(CupertinoIcons.search, size: 18),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
          child: Row(
            children: const [
              Expanded(
                flex: 5,
                child: Text(
                  'السورة',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'الآية',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'الصفحة',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 44,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.38),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: ListWheelScrollView.useDelegate(
                        controller: _surahCtrl,
                        itemExtent: 42,
                        physics: const FixedExtentScrollPhysics(),
                        perspective: 0.002,
                        onSelectedItemChanged: (idx) => _syncFromSurah(idx + 1),
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: totalSurahCount,
                          builder: (_, idx) {
                            final s = idx + 1;
                            final sel = s == _selectedSurah;
                            return Center(
                              child: Text(
                                '${toArabicIndicDigits(s)}. ${QuranSurahMetadata.nameAr(s)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: sel ? 15 : 13,
                                  fontWeight: sel
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: sel
                                      ? (isDark
                                            ? AppColors.darkGold
                                            : AppColors.primary)
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: ListWheelScrollView.useDelegate(
                        controller: _ayahCtrl,
                        itemExtent: 42,
                        physics: const FixedExtentScrollPhysics(),
                        perspective: 0.002,
                        onSelectedItemChanged: (idx) => _syncFromAyah(idx + 1),
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: maxAyahs,
                          builder: (_, idx) {
                            final a = idx + 1;
                            final sel = a == _selectedAyah;
                            return Center(
                              child: Text(
                                toArabicIndicDigits(a),
                                style: TextStyle(
                                  fontSize: sel ? 15 : 13,
                                  fontWeight: sel
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: sel
                                      ? (isDark
                                            ? AppColors.darkGold
                                            : AppColors.primary)
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: ListWheelScrollView.useDelegate(
                        controller: _pageCtrl,
                        itemExtent: 42,
                        physics: const FixedExtentScrollPhysics(),
                        perspective: 0.002,
                        onSelectedItemChanged: (idx) => _syncFromPage(idx + 1),
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: totalPagesCount,
                          builder: (_, idx) {
                            final p = idx + 1;
                            final sel = p == _selectedPage;
                            return Center(
                              child: Text(
                                toArabicIndicDigits(p),
                                style: TextStyle(
                                  fontSize: sel ? 15 : 13,
                                  fontWeight: sel
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: sel
                                      ? (isDark
                                            ? AppColors.darkGold
                                            : AppColors.primary)
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => widget.onSelectLocation(
                page: _selectedPage,
                surah: _selectedSurah,
                ayah: _selectedAyah,
              ),
              icon: const Icon(CupertinoIcons.book_fill, size: 17),
              label: Text(
                'انتقال إلى ${QuranSurahMetadata.nameAr(_selectedSurah)} (${toArabicIndicDigits(_selectedAyah)}) • ص ${toArabicIndicDigits(_selectedPage)} • ج ${toArabicIndicDigits(juzNum)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
