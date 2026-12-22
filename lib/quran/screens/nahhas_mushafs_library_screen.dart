import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../models/quran_nahhas_mushaf_models.dart';
import '../services/nahhas_moshaf_pack_manager.dart';
import '../widgets/sanaa_mushaf_chrome.dart';
import '../widgets/nahhas_book_card.dart';
import '../widgets/sheets/nahhas_pack_manager_sheet.dart';
import 'nahhas_mushaf_reader_screen.dart';

enum _LibraryFilter { all, kubra, sughra, jam3 }

/// Section 3 — Independent Library Screen for all 33 Sheikh Ali Al-Nahhas Mushafs
/// (12 Al-Qira'at Al-Ashr Al-Kubra + 21 Al-Qira'at Al-Ashr Al-Sughra).
class NahhasMushafsLibraryScreen extends StatefulWidget {
  const NahhasMushafsLibraryScreen({super.key});

  @override
  State<NahhasMushafsLibraryScreen> createState() =>
      _NahhasMushafsLibraryScreenState();
}

class _NahhasMushafsLibraryScreenState
    extends State<NahhasMushafsLibraryScreen> {
  _LibraryFilter _filter = _LibraryFilter.all;
  String _query = '';
  final Map<String, bool> _downloaded = {};

  @override
  void initState() {
    super.initState();
    unawaited(NahhasMoshafPackManager.instance.cleanupLegacyCacheDirs());
    _refreshDownloadedStatus();
  }

  Future<void> _refreshDownloadedStatus() async {
    final map = <String, bool>{};
    for (final entry in NahhasMushafCatalogEntry.availableMushafs) {
      final storageKey = NahhasMoshafPackManager.storageKeyFor(
        entry.id,
        entry.illustratedPackUrl,
      );
      map[entry.id] = await NahhasMoshafPackManager.instance.isPackDownloaded(
        storageKey,
      );
    }
    if (mounted) {
      setState(() {
        _downloaded
          ..clear()
          ..addAll(map);
      });
    }
  }

  List<NahhasMushafCatalogEntry> get _filteredMushafs {
    final q = _query.trim();
    return NahhasMushafCatalogEntry.availableMushafs.where((e) {
      if (_filter == _LibraryFilter.kubra &&
          e.category != NahhasMushafCategory.kubra) {
        return false;
      }
      if (_filter == _LibraryFilter.sughra &&
          e.category != NahhasMushafCategory.sughra) {
        return false;
      }
      if (_filter == _LibraryFilter.jam3 &&
          e.category != NahhasMushafCategory.jam3) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.title.contains(q) ||
          e.subtitle.contains(q) ||
          e.rawi.contains(q) ||
          e.qari.contains(q);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final cardBg = isDark ? AppColors.darkSurface : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final all = NahhasMushafCatalogEntry.availableMushafs;
    final kubraCount =
        all.where((e) => e.category == NahhasMushafCategory.kubra).length;
    final sughraCount =
        all.where((e) => e.category == NahhasMushafCategory.sughra).length;
    final jam3Count =
        all.where((e) => e.category == NahhasMushafCategory.jam3).length;
    final items = _filteredMushafs;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: const Text(
            'مصاحف الشيخ علي النحاس',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          centerTitle: true,
          backgroundColor: bg,
          elevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _buildIntroHeader(isDark, all.length),
            const SizedBox(height: 12),
            const NahhasBooksEntryCard(),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث باسم القارئ أو الرواية (مثل: ورش، ابن كثير، شعبة...)',
                hintStyle: TextStyle(fontSize: 12.5, color: mutedColor),
                prefixIcon: Icon(CupertinoIcons.search, size: 18, color: mutedColor),
                filled: true,
                fillColor: cardBg,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.1),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip(
                    label: 'الكل (${toArabicIndicDigits(all.length)})',
                    selected: _filter == _LibraryFilter.all,
                    onTap: () => setState(() => _filter = _LibraryFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    label: 'القراءات الكبرى (${toArabicIndicDigits(kubraCount)})',
                    selected: _filter == _LibraryFilter.kubra,
                    onTap: () => setState(() => _filter = _LibraryFilter.kubra),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    label: 'القراءات الصغرى (${toArabicIndicDigits(sughraCount)})',
                    selected: _filter == _LibraryFilter.sughra,
                    onTap: () => setState(() => _filter = _LibraryFilter.sughra),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    label: 'الجمع والروايات (${toArabicIndicDigits(jam3Count)})',
                    selected: _filter == _LibraryFilter.jam3,
                    onTap: () => setState(() => _filter = _LibraryFilter.jam3),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final entry in items)
              _buildMushafCard(
                context: context,
                entry: entry,
                isDownloaded: _downloaded[entry.id] == true,
                cardBg: cardBg,
                textColor: textColor,
                mutedColor: mutedColor,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : const Color(0xFF174C3C),
        ),
      ),
      selected: selected,
      selectedColor: const Color(0xFF174C3C),
      backgroundColor: const Color(0xFF174C3C).withValues(alpha: 0.09),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildIntroHeader(bool isDark, int totalCount) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF153B30), Color(0xFF0E2720)]
              : const [Color(0xFF174C3C), Color(0xFF216954)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.book_fill, color: Color(0xFFE7C77D), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'مكتبة القراءات العشر الكبرى والصغرى (${toArabicIndicDigits(totalCount)} مصحفاً)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'مُعدّ المصاحف: الشيخ علي بن محمد توفيق النحاس • حمّل أي مصحف عند الطلب (~٢٠ م.ب) ليعمل أوفلاين ١٠٠٪ بتخطيط العمودين والهوامش وتفاعل الآيات والتلاوة.',
            style: TextStyle(
              color: Color(0xFFE6EFEA),
              fontSize: 12.2,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMushafCard({
    required BuildContext context,
    required NahhasMushafCatalogEntry entry,
    required bool isDownloaded,
    required Color cardBg,
    required Color textColor,
    required Color mutedColor,
  }) {
    final isKubra = entry.category == NahhasMushafCategory.kubra;
    final isJam3 = entry.category == NahhasMushafCategory.jam3;
    final catColor = isKubra
        ? const Color(0xFF174C3C)
        : isJam3
            ? const Color(0xFF6D28D9)
            : const Color(0xFF1E56A0);
    final catLabel = isKubra
        ? 'الكبرى'
        : isJam3
            ? 'الجمع والروايات'
            : 'الصغرى';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isDownloaded ? const Color(0xFF174C3C) : Colors.black)
              .withValues(alpha: isDownloaded ? 0.35 : 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  catLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: catColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (isDownloaded)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'محمّل أوفلاين ✓',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                ),
              const Spacer(),
              Text(
                entry.rawi,
                style: TextStyle(fontSize: 11, color: mutedColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            entry.title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            entry.subtitle,
            style: TextStyle(fontSize: 11.8, height: 1.4, color: mutedColor),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: Key('nahhas_open_${entry.id}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF174C3C),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NahhasMushafReaderScreen(entry: entry),
                      ),
                    );
                    _refreshDownloadedStatus();
                  },
                  icon: const Icon(CupertinoIcons.book, size: 15),
                  label: const Text('فتح المصحف', style: TextStyle(fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: Key('manage_nahhas_pack_${entry.id}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF174C3C),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                ),
                onPressed: () async {
                  await showNahhasPackManagerSheet(context: context, entry: entry);
                  _refreshDownloadedStatus();
                },
                icon: Icon(
                  isDownloaded
                      ? CupertinoIcons.checkmark_circle
                      : CupertinoIcons.cloud_download,
                  size: 15,
                ),
                label: Text(
                  isDownloaded ? 'إدارة' : 'تنزيل',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


/// Entry card rendered in QuranHubScreen to open the Section 3 Library.
class NahhasSectionEntryCard extends StatelessWidget {
  const NahhasSectionEntryCard({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.mutedColor,
  });

  final Color cardColor;
  final Color textColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final total = NahhasMushafCatalogEntry.availableMushafs.length;
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('nahhas_section_entry_card'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const NahhasMushafsLibraryScreen(),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFF174C3C).withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF174C3C).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  CupertinoIcons.book_fill,
                  color: Color(0xFF174C3C),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مصاحف الشيخ علي النحاس',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'القراءات العشر الكبرى والصغرى (${toArabicIndicDigits(total)} مصحفاً)',
                      style: TextStyle(fontSize: 12, color: mutedColor),
                    ),
                  ],
                ),
              ),
              Icon(CupertinoIcons.chevron_left, size: 18, color: mutedColor),
            ],
          ),
        ),
      ),
    );
  }
}
