import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// `[3.4]` Methodology (`منهج المصحف`) sheet for any of the 52 Nahhas Mushafs.
Future<void> showNahhasManhagSheet({
  required BuildContext context,
  required NahhasMushafCatalogEntry entry,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
  final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
  final tariqDesc = switch (entry.category) {
    NahhasMushafCategory.kubra =>
      'القراءات العشر الكبرى (من طريق الشاطبية والدرة وطيبة النشر)',
    NahhasMushafCategory.sughra =>
      'القراءات العشر الصغرى (من طريق الشاطبية والدرة المضية)',
    NahhasMushafCategory.jam3 =>
      'مصحف الجمع بين القراءات والروايات (منهج الشيخ علي النحاس)',
  };

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.info_circle_fill,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'منهج المصحف',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        CupertinoIcons.xmark_circle_fill,
                        color: muted,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _infoCard(cardBg, textColor, muted, 'اسم المصحف', entry.title),
                _infoCard(
                  cardBg,
                  textColor,
                  muted,
                  'القارئ / الراوي',
                  entry.rawi,
                ),
                _infoCard(
                  cardBg,
                  textColor,
                  muted,
                  'الطريق والمنهج',
                  tariqDesc,
                ),
                _infoCard(
                  cardBg,
                  textColor,
                  muted,
                  'دلالة الألوان والرموز في هذا المصحف',
                  '• الأحمر: الكلمات الفرشية ومواضع الخلاف الأساسية عن حفص.\n'
                      '• الأخضر: أوجه طيبة النشر والزيادة على الشاطبية والدرة.\n'
                      '• الأزرق / البنفسجي: أحكام الأصول (الصلة، المدود، الإمالة والتقليل، النقل، السكت).\n'
                      '• الرمادي: الحروف المدغمة أو غير الملفوظة وقفاً أو وصلاً.',
                ),
                _infoCard(
                  cardBg,
                  textColor,
                  muted,
                  'مزايا القراءة التفاعلية',
                  '• انقر على أي آية لعرض توجيه الرواية، الإعراب، التفاسير، والاستماع المقارن.\n'
                      '• انقر مرتين على الصفحة للتبديل السريع بين العرض الكامل وتكبير المتن.',
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _infoCard(
  Color cardBg,
  Color textColor,
  Color muted,
  String title,
  String body,
) {
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          body,
          style: TextStyle(fontSize: 13.2, height: 1.6, color: textColor),
        ),
      ],
    ),
  );
}

/// `[4.2]` Report a mistake on the current Mushaf page (local queue + instant share).
Future<void> showNahhasReportMistakeSheet({
  required BuildContext context,
  required NahhasMushafCatalogEntry entry,
  required int pageNumber,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        _NahhasReportMistakeBody(entry: entry, pageNumber: pageNumber),
  );
}

class _NahhasReportMistakeBody extends StatefulWidget {
  const _NahhasReportMistakeBody({
    required this.entry,
    required this.pageNumber,
  });
  final NahhasMushafCatalogEntry entry;
  final int pageNumber;

  @override
  State<_NahhasReportMistakeBody> createState() =>
      _NahhasReportMistakeBodyState();
}

class _NahhasReportMistakeBodyState extends State<_NahhasReportMistakeBody> {
  static const _types = [
    'رسم / تشكيل',
    'هامش القراءة',
    'تلاوة صوتية',
    'تظليل آية',
    'أخرى',
  ];
  String _selectedType = _types.first;
  final TextEditingController _ayahCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  @override
  void dispose() {
    _ayahCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool shareNow}) async {
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) return;
    final report = {
      'mushaf': widget.entry.title,
      'mushafId': widget.entry.id,
      'page': widget.pageNumber,
      'ayah': _ayahCtrl.text.trim(),
      'type': _selectedType,
      'desc': desc,
      'ts': DateTime.now().toIso8601String(),
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = List<String>.from(
        prefs.getStringList('nahhas_mistake_reports_v1') ?? const [],
      );
      list.add(jsonEncode(report));
      await prefs.setStringList('nahhas_mistake_reports_v1', list);
    } catch (_) {}

    if (shareNow) {
      final msg =
          'بلاغ تصحيح — مصاحف الشيخ علي النحاس\n'
          'المصحف: ${widget.entry.title}\n'
          'الصفحة: ${widget.pageNumber}${_ayahCtrl.text.trim().isNotEmpty ? ' • الآية: ${_ayahCtrl.text.trim()}' : ''}\n'
          'النوع: $_selectedType\n'
          'التفاصيل: $desc';
      await SharePlus.instance.share(
        ShareParams(
          text: msg,
          subject: 'بلاغ خطأ في مصحف ${widget.entry.title}',
        ),
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'تم حفظ البلاغ بنجاح، جزاك الله خيراً.',
          textDirection: TextDirection.rtl,
        ),
        duration: Duration(seconds: 2),
      ),
    );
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

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          14,
          18,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.exclamationmark_bubble_fill,
                    color: AppColors.primary,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الإبلاغ عن خطأ — ص ${toArabicIndicDigits(widget.pageNumber)}',
                      style: TextStyle(
                        fontSize: 15.5,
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
              Text(
                widget.entry.title,
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in _types)
                    ChoiceChip(
                      label: Text(t, style: const TextStyle(fontSize: 11.5)),
                      selected: _selectedType == t,
                      onSelected: (_) => setState(() => _selectedType = t),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ayahCtrl,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'رقم الآية أو الكلمة (اختياري)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('nahhas_report_desc_field'),
                controller: _descCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'صف الخطأ بدقة ليتم مراجعته وتصحيحه...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('nahhas_report_send_btn'),
                      onPressed: () => _submit(shareNow: true),
                      icon: const Icon(
                        CupertinoIcons.paperplane_fill,
                        size: 16,
                      ),
                      label: const Text('إرسال / مشاركة البلاغ'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _submit(shareNow: false),
                    child: const Text('حفظ محلياً'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
