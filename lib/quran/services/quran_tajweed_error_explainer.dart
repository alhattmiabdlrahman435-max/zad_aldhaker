import '../services/quran_review_controller.dart';

/// Pedagogical diagnosis explaining why a recitation/Tajweed mistake was
/// flagged and how to correct it (inspired by `recitequran` error_explainer).
class TajweedErrorDiagnosis {
  final String title;
  final String explanation;
  final String correctionTip;

  const TajweedErrorDiagnosis({
    required this.title,
    required this.explanation,
    required this.correctionTip,
  });
}

class QuranTajweedErrorExplainer {
  static TajweedErrorDiagnosis explain(QuranRecitationMistake mistake) {
    final title = (mistake.errorTitle ?? '').trim();
    final lower = title.toLowerCase();

    if (mistake.isAyahStartError) {
      return TajweedErrorDiagnosis(
        title: 'بداية الآية غير مطابقة',
        explanation:
            'بدأت الآية بلفظ مختلف عن مطلعها الصحيح («${mistake.expectedText}»).',
        correctionTip:
            'توقّف لحظة، استذكر أول ثلاث كلمات من الآية، ثم أعد النطق من بدايتها.',
      );
    }

    if (lower.contains('شدة') || lower.contains('shadda')) {
      return TajweedErrorDiagnosis(
        title: title.isNotEmpty ? title : 'تخفيف حرف مشدّد',
        explanation:
            'الحرف المشدّد في «${mistake.expectedText}» يجمع حرفين (أولهما ساكن والثاني متحرك)، وإسقاط الشدة يغيّر المعنى أو الوزن.',
        correctionTip:
            'اضغط برفق عند النطق بالحرف المشدّد وأعطِه زمن حرفين متتاليين.',
      );
    }

    if (lower.contains('حركة') ||
        lower.contains('تشكيل') ||
        lower.contains('ضبط') ||
        lower.contains('vowel') ||
        lower.contains('فتح') ||
        lower.contains('ضم') ||
        lower.contains('كسر')) {
      return TajweedErrorDiagnosis(
        title: title.isNotEmpty ? title : 'اختلاف حركة أو ضبط',
        explanation:
            'نُطق الحرف بحركة مخالفة للضبط في المصحف عند كلمة «${mistake.expectedText}».',
        correctionTip:
            'تنبّه لوضع الشفتين والفك (الفتح بانفتاح الفم، الضم بضم الشفتين، والكسر بخفض الفك).',
      );
    }

    if (lower.contains('مد') || lower.contains('madd')) {
      return TajweedErrorDiagnosis(
        title: title.isNotEmpty ? title : 'قِصَر زمن المد',
        explanation:
            'تتطلّب كلمة «${mistake.expectedText}» مدّاً زمنياً أوضح وفق حكم المد في التلاوة.',
        correctionTip:
            'اسحب صوت حرف المد بوضوح بمقدار حركتين في الطبيعي و٤–٥ حركات في المتصل/المنفصل.',
      );
    }

    if (lower.contains('غنة') ||
        lower.contains('إدغام') ||
        lower.contains('إخفاء') ||
        lower.contains('ghunnah')) {
      return TajweedErrorDiagnosis(
        title: title.isNotEmpty ? title : 'تطبيق الغنة / الإخفاء',
        explanation:
            'يلزم إظهار صوت الغنة من الخيشوم عند موضع النون أو الميم في «${mistake.expectedText}».',
        correctionTip:
            'أبقِ صوت الغنة واضحاً بمقدار حركتين قبل الانتقال للحرف التالي.',
      );
    }

    return TajweedErrorDiagnosis(
      title: title.isNotEmpty ? title : 'تبديل أو نقص في اللفظ',
      explanation: mistake.spokenText.trim().isNotEmpty
          ? 'التقط المحرك «${mistake.spokenText}» بدلاً من «${mistake.expectedText}».'
          : 'الكلمة الصحيحة هي «${mistake.expectedText}».',
      correctionTip:
          'المس الكلمة الحمراء لسماع نطقها الصحيح منفردة، ثم أعد قراءتها متأنياً.',
    );
  }
}
