import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';
import '../../services/quran_tafsir_service.dart';
import 'ayah_scholar_cards.dart';
import 'dynamic_tafsir_packs_section.dart';
import 'sanaa_banners.dart' show toArabicIndicDigits;
import 'tajweed_guide_sheet.dart';

List<Widget> buildTafsirTab({
  required BuildContext ctx,
  required AyahScholarlyBundle bundle,
  required bool isDark,
  required Color primary,
  required Color goldAccent,
  required bool showTrans,
  required ValueChanged<bool> onToggleTrans,
  int? surahNumber,
  int? ayahNumber,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
  VoidCallback? onOpenIrabTab,
}) {
  return [
    if (surahNumber != null && ayahNumber != null)
      DynamicTafsirPacksSection(
        surah: surahNumber,
        ayah: ayahNumber,
        bundle: bundle,
        isDark: isDark,
        primary: primary,
        goldAccent: goldAccent,
        onJumpToAyah: onJumpToAyah,
        onOpenIrabTab: onOpenIrabTab,
      )
    else ...[
      if (bundle.tafsirSaadi != null) ...[
        ScholarCard(
          ctx: ctx,
          icon: CupertinoIcons.book_solid,
          title: 'تفسير السعدي',
          sourceLabel: 'تيسير الكريم الرحمن في تفسير كلام المنان — الشيخ السعدي',
          accentColor: primary,
          isDark: isDark,
          note: bundle.saadiGroupedNote,
          body: bundle.tafsirSaadi!,
        ),
        const SizedBox(height: 12),
      ],
      if (bundle.tafsirMuyassar != null) ...[
        ScholarCard(
          ctx: ctx,
          icon: CupertinoIcons.book,
          title: 'التفسير الميسّر',
          sourceLabel: 'مجمع الملك فهد لطباعة المصحف الشريف',
          accentColor: goldAccent,
          isDark: isDark,
          body: bundle.tafsirMuyassar!,
        ),
        const SizedBox(height: 12),
      ],
    ],
    if (bundle.englishTranslation != null)
      Container(
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 0.7,
          ),
        ),
        child: Column(
          children: [
            SwitchListTile.adaptive(
              dense: true,
              title: const Text(
                'الترجمة الإنجليزية (Saheeh International)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              value: showTrans,
              activeTrackColor: AppColors.primary,
              onChanged: onToggleTrans,
            ),
            if (showTrans)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    bundle.englishTranslation!,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
  ];
}

List<Widget> buildTadabburTab({
  required BuildContext ctx,
  required AyahScholarlyBundle bundle,
  required bool isDark,
  required Color primary,
  required Color goldAccent,
}) {
  final tadabbur = bundle.tadabbur;
  if (tadabbur == null || tadabbur.isEmpty) {
    return [
      EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text: 'لا تتوفر بيانات تدبر إضافية لهذه الآية حالياً.',
      ),
    ];
  }

  return [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.checkmark_shield_fill, size: 16, color: primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'المصدر: كتاب «القرآن تدبر وعمل» — مركز المنهاج للإشراف والتدريب التربوي',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
        ],
      ),
    ),
    if (tadabbur.stops.isNotEmpty) ...[
      const SizedBox(height: 12),
      BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.sparkles,
        title: 'الوقفات التدبرية',
        accentColor: primary,
        isDark: isDark,
        items: tadabbur.stops,
      ),
    ],
    if (tadabbur.directives.isNotEmpty) ...[
      const SizedBox(height: 12),
      BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.compass_fill,
        title: 'ما نتعلمه والتوجيهات',
        accentColor: goldAccent,
        isDark: isDark,
        items: tadabbur.directives,
      ),
    ],
    if (tadabbur.actions.isNotEmpty) ...[
      const SizedBox(height: 12),
      BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.checkmark_alt_circle_fill,
        title: 'العمل بالآيات',
        accentColor: AppColors.success,
        isDark: isDark,
        items: tadabbur.actions,
      ),
    ],
    if (tadabbur.wordMeanings.isNotEmpty) ...[
      const SizedBox(height: 12),
      BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.textformat_abc,
        title: 'معاني الكلمات',
        accentColor: AppColors.heritageBrown,
        isDark: isDark,
        items: tadabbur.wordMeanings,
      ),
    ],
  ];
}

List<Widget> buildAsbabAndHadithTab({
  required BuildContext ctx,
  required AyahScholarlyBundle bundle,
  required bool isDark,
  required Color primary,
  required Color goldAccent,
}) {
  return [
    SectionBannerHeader(
      icon: CupertinoIcons.time_solid,
      title: 'سبب النزول',
      subtitle: 'صحيح أسباب النزول (دراسة حديثية) — إبراهيم محمد العلي',
      color: goldAccent,
      isDark: isDark,
    ),
    const SizedBox(height: 8),
    if (bundle.asbabAlNuzul.isEmpty)
      EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text:
            'لم يثبت لهذه الآية سبب نزول خاص مسند في كتب الصحيح، والآية نازلة ابتداءً لبيان الهداية والأحكام العامة.',
      )
    else
      ...bundle.asbabAlNuzul.map(
        (reason) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ScholarCard(
            ctx: ctx,
            icon: CupertinoIcons.doc_text_fill,
            title: 'رواية سبب النزول',
            sourceLabel: 'صحيح أسباب النزول — إبراهيم محمد العلي',
            accentColor: goldAccent,
            isDark: isDark,
            body: reason,
          ),
        ),
      ),
    const SizedBox(height: 14),
    SectionBannerHeader(
      icon: CupertinoIcons.quote_bubble_fill,
      title: 'أحاديث نبوية مرتبطة بالآية',
      subtitle: 'تفسير الحافظ ابن كثير ومجموعة القرآن والسنة (الصحيحان والسنن)',
      color: primary,
      isDark: isDark,
    ),
    const SizedBox(height: 8),
    if (bundle.hadiths.isEmpty)
      EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text:
            'لم يُذكر حديث مرفوع خاص بهذه الآية بعينها في المصادر المدمجة؛ يمكنك مراجعة «تفسير السعدي» و«تدبر وعمل» لاستخلاص الهدايات والأعمال المرتبطة بها.',
      )
    else
      ...bundle.hadiths.map(
        (h) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ScholarCard(
            ctx: ctx,
            icon: CupertinoIcons.chat_bubble_text_fill,
            title: 'حديث شريف',
            sourceLabel: h.source,
            accentColor: primary,
            isDark: isDark,
            body: h.text,
          ),
        ),
      ),
  ];
}

List<Widget> buildTajweedTab({
  required BuildContext ctx,
  required List<TajweedLetterRule> ayahRules,
  required TajweedRule? expandedRule,
  required bool isDark,
  required Color primary,
  required ValueChanged<TajweedRule> onSelectRule,
}) {
  if (ayahRules.isEmpty) {
    return [
      EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text: 'لا توجد أحكام تجويد فرعية مسجلة لهذه الآية.',
      ),
    ];
  }

  return [
    Text(
      'أحكام التجويد في الآية (${toArabicIndicDigits(ayahRules.length)} مواضع)',
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: primary,
      ),
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: ayahRules.map((lr) {
        final c =
            isDark ? MushafColors.dark.tajweedColor(lr.rule) : lr.rule.color;
        final isSel = expandedRule == lr.rule;
        return GestureDetector(
          onTap: () => onSelectRule(lr.rule),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: c.withValues(alpha: isSel ? 0.24 : 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: c.withValues(alpha: isSel ? 0.9 : 0.45),
                width: isSel ? 1.2 : 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
                Text(
                  '${lr.letter} • ${lr.rule.label}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    ),
    if (expandedRule != null) ...[
      const SizedBox(height: 10),
      TajweedRuleCard(rule: expandedRule, isDark: isDark),
    ],
  ];
}

