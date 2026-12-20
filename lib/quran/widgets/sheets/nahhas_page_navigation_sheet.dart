import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_digital_qiraat_models.dart';
import '../sanaa_mushaf_chrome.dart';

/// Navigation sheet for Section 3 Digital 604-Page Mushaf:
/// Tab 1: Searchable 114-Surah index with official page numbers.
/// Tab 2: Direct page jump (1..604) & Surah+Ayah jump.
Future<int?> showNahhasPageNavigationSheet({
  required BuildContext context,
  required DigitalQiraatMushafData digitalData,
  required int currentPage,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1);
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasPageNavBody(
      digitalData: digitalData,
      currentPage: currentPage,
    ),
  );
}

class _NahhasPageNavBody extends StatefulWidget {
  const _NahhasPageNavBody({
    required this.digitalData,
    required this.currentPage,
  });

  final DigitalQiraatMushafData digitalData;
  final int currentPage;

  @override
  State<_NahhasPageNavBody> createState() => _NahhasPageNavBodyState();
}

class _NahhasPageNavBodyState extends State<_NahhasPageNavBody> {
  int _tab = 0;
  String _query = '';
  int _selectedSurah = 2;
  final TextEditingController _pageCtrl = TextEditingController();
  final TextEditingController _ayahCtrl = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _pageCtrl.text = widget.currentPage.toString();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _ayahCtrl.dispose();
    super.dispose();
  }

  void _jumpToPage() {
    final p = int.tryParse(_pageCtrl.text.trim());
    if (p == null) return;
    Navigator.of(context).pop(p.clamp(1, widget.digitalData.totalPages));
  }

  void _jumpToSurahAyah() {
    final ayah = int.tryParse(_ayahCtrl.text.trim()) ?? 1;
    final target = widget.digitalData.pageForSurahAyah(_selectedSurah, ayah);
    Navigator.of(context).pop(target);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.76,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (_, ctrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _tab,
                children: const {
                  0: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text('فهرس السور (١١٤)'),
                  ),
                  1: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text('صفحة / آية'),
                  ),
                },
                onValueChanged: (v) {
                  if (v != null) setState(() => _tab = v);
                },
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _tab == 0 ? _buildSurahList(ctrl) : _buildDirectJump(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahList(ScrollController ctrl) {
    final filtered = _query.trim().isEmpty
        ? widget.digitalData.surahs
        : widget.digitalData.surahs.where((s) {
            final q = _query.trim();
            return s.name.contains(q) || s.number.toString() == q;
          }).toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث باسم السورة أو رقمها...',
              prefixIcon: const Icon(CupertinoIcons.search, size: 18),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            controller: ctrl,
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final s = filtered[i];
              return ListTile(
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  child: Text(
                    toArabicIndicDigits(s.number),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                title: Text(
                  'سورة ${s.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${toArabicIndicDigits(s.ayahCount)} آية',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Text(
                  'ص ${toArabicIndicDigits(s.firstPage)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                onTap: () => Navigator.of(context).pop(s.firstPage),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDirectJump() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
      children: [
        const Text(
          'الانتقال المباشر لصفحة المصحف (١ – ٦٠٤)',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('nahhas_jump_page_input'),
                controller: _pageCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'رقم الصفحة (١ - ٦٠٤)',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _jumpToPage(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('nahhas_jump_page_btn'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: _jumpToPage,
              child: const Text('انتقال'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ActionChip(
              label: const Text('الفاتحة (١)'),
              onPressed: () => Navigator.of(context).pop(1),
            ),
            ActionChip(
              label: const Text('البقرة (٢)'),
              onPressed: () => Navigator.of(context).pop(2),
            ),
            ActionChip(
              label: const Text('وسط المصحف (٣٠٠)'),
              onPressed: () => Navigator.of(context).pop(300),
            ),
            ActionChip(
              label: const Text('آخر المصحف (٦٠٤)'),
              onPressed: () => Navigator.of(context).pop(604),
            ),
          ],
        ),
        const Divider(height: 28),
        const Text(
          'الانتقال إلى سورة وآية',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          initialValue: _selectedSurah,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'السورة',
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: [
            for (final s in widget.digitalData.surahs)
              DropdownMenuItem(
                value: s.number,
                child: Text('${toArabicIndicDigits(s.number)}. سورة ${s.name}'),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _selectedSurah = v);
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('nahhas_jump_ayah_input'),
                controller: _ayahCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'رقم الآية',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _jumpToSurahAyah(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('nahhas_jump_ayah_btn'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: _jumpToSurahAyah,
              child: const Text('فتح الآية'),
            ),
          ],
        ),
      ],
    );
  }
}
