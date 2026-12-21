# 06 — التسميع والتتبع الصوتي للروايات

**المشروع:** زاد الذاكر (`E:\zad_aldhaker`)  
**التاريخ:** 2026-12-17

---

## 1. الاستقلال التام عن محرك حفص المحمي

لم يُعدّل أي سطر في الملفات المحمية:
- `quran_voice_recitation_service.dart` (محرك حفص + Tilawa)
- `quran_review_controller.dart` (متحكم مراجعة حفص)
- `mushaf_page_canvas.dart` و`mushaf_surah_list_canvas.dart`

بدلاً من ذلك تم بناء محرك مستقل بالكامل للروايات السبع ذات النص الكامل:
- [quran_riwayah_tasmee_controller.dart](file:///E:/zad_aldhaker/lib/quran/services/quran_riwayah_tasmee_controller.dart)
- [mushaf_riwayah_tasmee_bar.dart](file:///E:/zad_aldhaker/lib/quran/widgets/reader/mushaf_riwayah_tasmee_bar.dart)

---

## 2. آلية المطابقة والتمييز بين الخطأ والاختلاف الصحيح

يعتمد `QuranRiwayahTasmeeController` على نص الرواية النشطة الفعلي (`RiwayahAyah.text`) وليس نص حفص، ويمر كل رمز منطوق عبر ثلاث بوابات:

1. **مطابقة نص الرواية (`QuranRecitationMatcher.evaluateWord`)**: تطابق الكلمات المنطوقة مع النص العثماني للرواية المختارة (مع نافذة تمرير للأمام ودمج الكلمتين في كلمة).
2. **التحقق من مواضع خلاف الراوي (`QuranQiraatStore.instance.getAyahSpots(..., rawiId: meta.rawiId)`)**: قبل إصدار أي خطأ، يُفحص ما إذا كانت القراءة المنطوقة تطابق وجهاً موثقاً للراوي النشط، **فلا يُصنّف الاختلاف الصحيح كخطأ أبداً**.
3. **حارس الثقة (`confidence < 0.72`)**: أي عدم تطابق ناتج عن ضعف التعرف الصوتي يُصنّف كـ `RiwayahEvalStatus.uncertain` ويظهر تنبيهاً لطيفاً للمستخدم **دون تسجيله كخطأ في SQLite**. أما الخطأ المؤكد (`>= 0.72`) فيُسجّل مع `riwayahId = meta.mushafId`.

---

## 3. حدود الدقة المصرح بها صراحةً

- **مستوى التتبع على صفحات SVG:** يعمل التظليل والإخفاء على **مستوى الآية** باستخدام مضلعات `ayahPolygon` الأصلية، ولا يدّعي التطبيق تحديد الكلمة الفردية داخل SVG لأن بيانات `quran-svg` توفر مضلعات الآيات فقط.
- **الاعتماد على `speech_to_text` (`ar_SA`):** يعتمد التسميع للروايات غير حفص على التعرف الصوتي القياسي (`speech_to_text`) لأن نموذج Tilawa الصوتي المدرّب محلياً مخصص لحفص؛ ولذلك تم اعتماد عتبة ثقة صارمة (`0.72`) لمنع الأخطاء الوهمية.
- **الروايات الـ12 دون نص كامل:** غير مفعّل لها التسميع الكامل حتى توفر نصوص كاملة موثقة.
