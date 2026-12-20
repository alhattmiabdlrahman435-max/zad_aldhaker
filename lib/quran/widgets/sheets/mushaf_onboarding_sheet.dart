import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

/// Concise 3-slide onboarding walkthrough shown once on first Mushaf launch
/// (and replayable anytime from Settings).
Future<void> showQuranOnboardingTourSheet(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => const _QuranOnboardingDialog(),
  );
}

class _QuranOnboardingDialog extends StatefulWidget {
  const _QuranOnboardingDialog();

  @override
  State<_QuranOnboardingDialog> createState() => _QuranOnboardingDialogState();
}

class _QuranOnboardingDialogState extends State<_QuranOnboardingDialog> {
  final PageController _ctrl = PageController();
  int _index = 0;

  static const _slides = <({IconData icon, String title, String body})>[
    (
      icon: CupertinoIcons.book_fill,
      title: 'مصحف المدينة الغامر وعلوم الآية',
      body:
          'اضغط على اسم السورة للقفز السريع بالـ ٣ عجلات أو الأجزاء، والمس أي آية لإظهار التفسير وغريب الكلمات والمتشابهات ونسخ الآيات متتابعةً بـ«إلحاق بالنسخ».',
    ),
    (
      icon: CupertinoIcons.mic_fill,
      title: 'التسميع الصوتي الذكي وسجل الإتقان %',
      body:
          'تُخفى كلمات الصفحة مع بقاء أماكنها، وتظهر تلقائياً عند قراءتك عبر الميكروفون أو مع القارئ مع تشخيص أخطاء الحركات والتجويد وحفظ نسبة إتقان كل صفحة.',
    ),
    (
      icon: CupertinoIcons.speaker_2_fill,
      title: 'التلاوة ووقفة الترديد والتحرك التلقائي',
      body:
          'اختر القارئ ونطاق «من – إلى» وحدد وقفة الترديد بين الآيات أو فعّل التحرك التلقائي مع حساب الدقائق المتبقية للقراءة المريحة بدون إنترنت.',
    ),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 260,
                child: PageView.builder(
                  controller: _ctrl,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) {
                    final s = _slides[i];
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                s.icon,
                                size: 26,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.body,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.55,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 20 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : AppColors.accent.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('تخطي'),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      if (_index < _slides.length - 1) {
                        _ctrl.nextPage(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOut,
                        );
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    child: Text(
                      _index < _slides.length - 1 ? 'التالي' : 'ابدأ القراءة',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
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
