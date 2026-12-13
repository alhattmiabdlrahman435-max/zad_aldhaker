import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';
import '../widgets/yemeni_ornaments.dart';
import '../services/storage_service.dart';
import '../main.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback? onFinished;

  const OnboardingScreen({super.key, this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const List<Map<String, dynamic>> _slides = [
    {
      'title': 'زاد الذاكر — أذكار المسلم',
      'subtitle': 'هوية صنعانية إسلامية هادئة',
      'body': 'رفيقك اليومي للأذكار الصحيحة والأدعية المأثورة من القرآن والسنة بتصميم عصري مستوحى من التراث الصنعاني الأصيل.',
      'icon': CupertinoIcons.book_fill,
    },
    {
      'title': 'الأذكار والمسبحة الإلكترونية',
      'subtitle': 'قراءة سلسة وعدّاد تفاعلي',
      'body': 'اقرأ أذكار الصباح والمساء والنوم والصلاة مع عداد تكرار مريح، ومسبحة إلكترونية تدعم الذكر المخصص.',
      'icon': CupertinoIcons.sparkles,
    },
    {
      'title': 'تذكير يومي ومتابعة الالتزام',
      'subtitle': 'حافظ على وردك بلا انقطاع',
      'body': 'عيّن تنبيهات يومية في أوقاتك المفضلة وتابع سلسلة التزامك الأسبوعية وإنجازك اليومي.',
      'icon': CupertinoIcons.bell_fill,
    },
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    final storage = await StorageService.getInstance();
    await storage.setOnboardingSeen(true);
    appOnboardingSeenNotifier.value = true;
    if (widget.onFinished != null) {
      widget.onFinished!();
    } else if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  void _next() {
    if (_pageIndex < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          YemeniQamariyaBackdrop(
            color: goldAccent,
            opacity: isDark ? 0.06 : 0.08,
          ),
          CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SanaaCupertinoSliverNavBar(
                title: 'زاد الذاكر',
                automaticallyImplyLeading: false,
                trailing: CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  onPressed: _completeOnboarding,
                  child: Text(
                    'تخطي',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkGold : AppColors.primary,
                    ),
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: true,
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [

                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (idx) => setState(() => _pageIndex = idx),
                    itemBuilder: (context, idx) {
                      final slide = _slides[idx];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            YemeniStarBadge(
                              size: 130,
                              fillColor: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.10),
                              borderColor: goldAccent,
                              child: Icon(
                                slide['icon'] as IconData,
                                size: 48,
                                color: isDark ? AppColors.darkGold : AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 32),
                            Text(
                              slide['subtitle'] as String,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: goldAccent,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              slide['title'] as String,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const SanaaniFriezeDivider(horizontalPadding: 36),
                            const SizedBox(height: 16),
                            Text(
                              slide['body'] as String,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.75,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                /// Page Indicator Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (idx) {
                    final active = idx == _pageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      height: 7,
                      width: active ? 22 : 7,
                      decoration: BoxDecoration(
                        color: active
                            ? (isDark ? AppColors.darkGold : AppColors.primary)
                            : (isDark ? AppColors.darkBorder : AppColors.border),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),

                const SizedBox(height: 24),

                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: ElevatedButton(
                    onPressed: _next,
                    child: Text(
                      _pageIndex == _slides.length - 1 ? 'ابدأ الآن' : 'التالي',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
            ],
          ),
        ],
      ),
    );
  }
}
