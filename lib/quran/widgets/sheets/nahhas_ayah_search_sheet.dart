import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../services/nahhas_ayah_search_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Fast instant-search sheet for Section 3 (`[2.3]`): searches by text
/// (diacritic-free), Surah name, or `Surah:Ayah` and jumps + highlights.
Future<void> showNahhasAyahSearchSheet({
  required BuildContext context,
  required void Function(int pageNumber, int surah, int ayah) onSelectHit,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasAyahSearchBody(onSelectHit: onSelectHit),
  );
}

class _NahhasAyahSearchBody extends StatefulWidget {
  const _NahhasAyahSearchBody({required this.onSelectHit});
  final void Function(int pageNumber, int surah, int ayah) onSelectHit;

  @override
  State<_NahhasAyahSearchBody> createState() => _NahhasAyahSearchBodyState();
}

class _NahhasAyahSearchBodyState extends State<_NahhasAyahSearchBody> {
  final TextEditingController _ctrl = TextEditingController();
  List<NahhasAyahSearchHit> _hits = const [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    final res = NahhasAyahSearchService.instance.search(q);
    setState(() => _hits = res);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.82,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.search, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'البحث السريع في الآيات والسور',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: textColor),
                        ),
                      ),
                      IconButton(
                        icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    key: const Key('nahhas_search_input'),
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: _onChanged,
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                      suffixIcon: _ctrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(CupertinoIcons.xmark_circle, size: 18),
                              onPressed: () {
                                _ctrl.clear();
                                _onChanged('');
                              },
                            )
                          : null,
                      hintText: 'ابحث بكلمة أو سورة أو رقم (مثلاً: البقرة 255 أو 2:255)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (_ctrl.text.trim().isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'اكتب أي كلمة من الآية بدون تشكيل، أو اسم السورة ورقم الآية للانتقال والتظليل المباشر.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: muted, height: 1.5),
                    ),
                  )
                else if (_hits.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'لا توجد نتائج مطابقة لـ «${_ctrl.text.trim()}»',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Text(
                      'النتائج: ${toArabicIndicDigits(_hits.length)}${_hits.length >= 50 ? '+' : ''}',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
                    ),
                  ),
                  Flexible(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: _hits.length,
                      itemBuilder: (_, idx) {
                        final h = _hits[idx];
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onSelectHit(h.pageNumber, h.surah, h.ayah);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'سورة ${h.surahNameAr} • الآية ${toArabicIndicDigits(h.ayah)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'ص ${toArabicIndicDigits(h.pageNumber)}',
                                      style: TextStyle(fontSize: 11, color: muted),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  h.verseText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'UthmanicHafs',
                                    fontSize: 16.5,
                                    height: 1.7,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
