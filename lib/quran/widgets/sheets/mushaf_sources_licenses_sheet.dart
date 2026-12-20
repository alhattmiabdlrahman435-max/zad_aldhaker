import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../theme/app_colors.dart';

class _ScientificSourceEntry {
  final String title;
  final String authorOrOrg;
  final String contentType;
  final String sourceUrl;
  final String licenseText;
  final String attributionNotes;
  final String transformations;

  const _ScientificSourceEntry({
    required this.title,
    required this.authorOrOrg,
    required this.contentType,
    required this.sourceUrl,
    required this.licenseText,
    required this.attributionNotes,
    required this.transformations,
  });
}

const List<_ScientificSourceEntry> _kScientificSources = [
  _ScientificSourceEntry(
    title: 'المصحف الشريف والرسم العثماني والتجويد',
    authorOrOrg: 'مجمع الملك فهد لطباعة المصحف الشريف (KFGQPC) / حزمة qcf_quran_lite',
    contentType: 'نص المصحف، خطوط QCF، صفحات المدينة، قواعد التجويد',
    sourceUrl: 'https://qurancomplex.gov.sa',
    licenseText: 'نص المصحف الشريف محفوظ دون تعديل • حزمة Dart (pub.dev)',
    attributionNotes: 'إسناد مجمع الملك فهد لطباعة المصحف الشريف والحفاظ التام على الرسم العثماني.',
    transformations: 'عرض مباشر لخطوط المصحف وتلوين أحكام التجويد دون تعديل النص القرآني.',
  ),
  _ScientificSourceEntry(
    title: 'التفسير الميسّر والتفاسير التراثية وكتب الإعراب',
    authorOrOrg: 'الموسوعة القرآنية (Quranpedia — مركز أصول) / QUL / spa5k / meibassam',
    contentType: 'التفسير الميسّر، التفاسير التراثية (17 كتاباً)، وكتب الإعراب (العكبري، السمين الحلبي، النحاس)',
    sourceUrl: 'https://quranpedia.net',
    licenseText: 'البيانات: Quranpedia Data License (نسخة 2026-12-16) / ملكية عامة للنصوص التراثية • هيكلة JSON: MIT',
    attributionNotes: 'إسناد المؤلف وذكر «الموسوعة القرآنية quranpedia.net» مع الرابط؛ الكتب المعاصرة تخضع لحقوق ناشريها.',
    transformations: 'ضغط GZip محلي عند التنزيل الاختياري، وتنسيق طبقة العرض فقط (الأقواس وعلامات الترقيم) دون تعديل الملفات المخزنة.',
  ),
  _ScientificSourceEntry(
    title: 'التحليل الصرفي القرآني (Morphology)',
    authorOrOrg: 'د. قيس ديوكس (رحمه الله) — جامعة ليدز (QAC v0.4) عبر mustafa0x/quran-morphology',
    contentType: 'الصرف المقطعي، الجذور، اللمّات، والسمات الصرفية (77,429 كلمة)',
    sourceUrl: 'https://corpus.quran.com',
    licenseText: 'البيانات الأصلية: GNU General Public License + شروط استخدام QAC v0.4 (يتطلب مراجعة قانونية قبل النشر التجاري المغلق)',
    attributionNotes: 'إسناد صريح إلى Quranic Arabic Corpus (http://corpus.quran.com).',
    transformations: 'تحويل Buckwalter إلى عربي (mustafa0x) ثم تجميع المقاطع بصيغة TSV مضغوطة محلياً.',
  ),
  _ScientificSourceEntry(
    title: 'شجرة الإعراب التفاعلية (EQTB)',
    authorOrOrg: 'مشروع نور بيان — The Quranic Treebank (NoorBayan/Quranic)',
    contentType: 'العلاقات النحوية الاعتمادية (76,653 كلمة / 106,781 علاقة)',
    sourceUrl: 'https://github.com/NoorBayan/Quranic',
    licenseText: 'المستودع: MIT License (2025 NoorBayan) • الورقة: CC BY 4.0 — مع بقاء المكونات المشتقة من QAC خاضعة لترخيصها الأصلي',
    attributionNotes: 'إسناد NoorBayan/Quranic مع توثيق التبعية لمصدر QAC.',
    transformations: 'استخلاص الأعمدة السبعة العربية للعلاقات النحوية وضغطها محلياً بـ GZip.',
  ),
  _ScientificSourceEntry(
    title: 'تزامن الكلمات الصوتي (Word Timings)',
    authorOrOrg: 'Collin Fair (cpfair/quran-align)',
    contentType: 'ملفات التوقيت الزمني للكلمات مع التلاوة الصوتية',
    sourceUrl: 'https://github.com/cpfair/quran-align',
    licenseText: 'MIT License (Copyright (c) 2016 Collin Fair)',
    attributionNotes: 'إسناد المؤلف وتضمين إشعار MIT.',
    transformations: 'تنزيل وتخزين محلي لملفات التوقيت حسب القارئ.',
  ),
  _ScientificSourceEntry(
    title: 'محرك تتبّع التلاوة الصوتي المحلي (Tilawa)',
    authorOrOrg: 'yazinsai/tilawa',
    contentType: 'نموذج ONNX المحلي ومرجع مطابقة التلاوة دون إنترنت',
    sourceUrl: 'https://github.com/yazinsai/tilawa',
    licenseText: 'MIT License (Copyright (c) 2026 yazinsai)',
    attributionNotes: 'إسناد المؤلف وتضمين إشعار MIT.',
    transformations: 'دمج الحزمة الرسمية للتشغيل المحلي الكامل دون اتصال بالشبكة.',
  ),
  _ScientificSourceEntry(
    title: 'غريب القرآن وضوابط المتشابهات',
    authorOrOrg: 'الموسوعة القرآنية (Quranpedia — مركز أصول)',
    contentType: 'معاني غريب القرآن (٤ كتب: السراج، مخلوف، ابن الجوزي، ابن الهائم — ٢٠٬٢٤٤ لفظاً) وضوابط المتشابهات (٤٬٣٠٧ ضابطاً)',
    sourceUrl: 'https://api.quranpedia.net/dumps',
    licenseText: 'Quranpedia Data License (2026-12-16) • تنزيل اختياري عند الطلب دون تضمين في حزمة التطبيق',
    attributionNotes: 'إسناد المؤلف والكتاب والموسوعة القرآنية quranpedia.net؛ الكتب المعاصرة تخضع لحقوق ناشريها.',
    transformations: 'ضغط GZip محلي منزوع الوسائط للاستخدام الفوري دون إنترنت مع الحفاظ التام على النص العلمي.',
  ),
  _ScientificSourceEntry(
    title: 'القراءات العشر التفاعلية (البيانات والصوتيات)',
    authorOrOrg: 'الموسوعة القرآنية (Quranpedia — مركز أصول)',
    contentType: '١٠ قراء • ٢٠ راوياً • ٣٬٤٥٥ آية • ٥٬٧٨٣ موضع خلاف • ١٨٬٩٨٢ قراءة + تلاوات صوتية لكل راوٍ',
    sourceUrl: 'https://api.quranpedia.net/dumps/qiraat.json.gz',
    licenseText: 'Quranpedia Data License (2026-12-16) • تنزيل اختياري عند الطلب دون تضمين في حزمة التطبيق',
    attributionNotes: 'إسناد الموسوعة القرآنية quranpedia.net مع الحفاظ على الضبط وعدّ الآي الدقيق لكل رواية.',
    transformations: 'ضغط GZip محلي للنصوص والروابط الصوتية للعمل دون إنترنت مع بث التلاوة عبر audioplayers.',
  ),
  _ScientificSourceEntry(
    title: 'مصاحف الروايات المتواترة الكاملة والخطوط العثمانية (٧ روايات)',
    authorOrOrg: 'الموسوعة القرآنية (Quranpedia) • مجمع الملك فهد لطباعة المصحف الشريف',
    contentType: 'نصوص وخطوط (.ttf/.otf) لروايات: ورش، قالون، شعبة، الدوري، السوسي، البزي، قنبل مع عدّ الآي الأصلي لكل رواية',
    sourceUrl: 'https://api.quranpedia.net/dumps/mushafs-index.json.gz',
    licenseText: 'Quranpedia Data License (2026-12-16) • خطوط مجمع الملك فهد • تنزيل عند الطلب دون تضمين في حزمة التطبيق',
    attributionNotes: 'الحفاظ الكامل على الرسم والضبط وعدّ الآي لكل رواية وتوضيح التخطيط النصي عند اختلافه عن المطبوع.',
    transformations: 'تخزين محلي لحزم النص والخط وتحميلها عند الطلب عبر FontLoader للعمل دون إنترنت.',
  ),
  _ScientificSourceEntry(
    title: 'صفحات المصاحف المطبوعة المتجهية ومضلعات الآيات (SVG • ٤ روايات)',
    authorOrOrg: 'مجمع الملك فهد لطباعة المصحف الشريف • مشروع quran-ws/quran-svg (v1.1.1)',
    contentType: '604 صفحة متجهية SVG + مضلعات الآيات (ayahPolygon) لكل من: ورش، قالون، شعبة، الدوري عن أبي عمرو',
    sourceUrl: 'https://github.com/quran-ws/quran-svg',
    licenseText: 'رسم مجمع الملك فهد (نشر رقمي مجاني) • طبقة مضلعات الآيات: CC BY 4.0 مع تنازل دائم عن الإسناد داخل التطبيقات',
    attributionNotes: 'إسناد علمي موثق في شاشة المصادر؛ حفظ محلي عند الطلب أو كحزمة كاملة للعمل دون اتصال.',
    transformations: 'تخزين محلي لملفات SVG دون تعديل الرسم أو الضبط مع طبقة تفاعلية شفافة لمضلعات الآيات.',
  ),
];

/// Opens the Scientific Sources & Licenses bottom sheet (المصادر العلمية والتراخيص).
Future<void> showMushafSourcesLicensesSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final primary = isDark ? AppColors.darkGold : AppColors.primary;
      final secondary =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

      return Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.50,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx).cardColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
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
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.doc_text_search,
                            color: primary, size: 22),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'المصادر العلمية والتراخيص',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(CupertinoIcons.xmark_circle_fill),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Text(
                      'تطبيق «زاد الذاكر» مجاني وغير تجاري. يوثّق هذا القسم المصادر العلمية وتراخيص الكود والبيانات بصورة منفصلة وشفافة.',
                      style: TextStyle(fontSize: 12, color: secondary, height: 1.5),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: _kScientificSources.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, idx) {
                        final item = _kScientificSources[idx];
                        return Card(
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: primary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                _metaLine('الجهة / المؤلف:', item.authorOrOrg, secondary),
                                _metaLine('نوع المحتوى:', item.contentType, secondary),
                                _metaLine('الترخيص:', item.licenseText, secondary),
                                _metaLine('شروط الإسناد:', item.attributionNotes, secondary),
                                _metaLine('التحويلات:', item.transformations, secondary),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: item.sourceUrl),
                                    );
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('تم نسخ الرابط: ${item.sourceUrl}'),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  child: Row(
                                    children: [
                                      Icon(CupertinoIcons.link,
                                          size: 14, color: primary),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          item.sourceUrl,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: primary,
                                            decoration: TextDecoration.underline,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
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
              ),
            ),
          ),
        ),
      );
    },
  );
}

Widget _metaLine(String label, String value, Color secondary) => Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: RichText(
        textDirection: TextDirection.rtl,
        text: TextSpan(
          style: TextStyle(fontSize: 12, color: secondary, height: 1.5),
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
