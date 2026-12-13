import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../services/storage_service.dart';
import '../widgets/ios_components.dart';
import '../widgets/yemeni_ornaments.dart';
import '../main.dart';

class TasbeehScreen extends StatefulWidget {
  const TasbeehScreen({super.key});

  @override
  State<TasbeehScreen> createState() => _TasbeehScreenState();
}

class _TasbeehScreenState extends State<TasbeehScreen> with SingleTickerProviderStateMixin {
  int _counter = 0;
  int _target = 33; // 0 means unlimited
  int _totalLifetime = 0;
  int _rounds = 0;
  String _activeZekr = 'سبحان الله';

  final List<String> _defaultAdhkar = [
    'سبحان الله',
    'الحمد لله',
    'لا إله إلا الله',
    'الله أكبر',
    'أستغفر الله العظيم',
    'لا حول ولا قوة إلا بالله',
    'اللهم صلِّ وسلم على نبينا محمد',
  ];
  List<String> _customAdhkar = [];

  StorageService? _storageService;
  bool _isLoading = true;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  List<String> get _allAdhkar => [..._defaultAdhkar, ..._customAdhkar];

  @override
  void initState() {
    super.initState();
    _initStorage();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );
    _pulseController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _pulseController.reverse();
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _initStorage() async {
    _storageService = await StorageService.getInstance();
    if (!mounted) return;
    setState(() {
      _counter = _storageService!.getLastTasbeehCount();
      _target = _storageService!.getLastTasbeehTarget();
      _activeZekr = _storageService!.getLastTasbeehZekr();
      _totalLifetime = _storageService!.getTotalTasbeehCount();
      _customAdhkar = _storageService!.getCustomTasbeehAdhkar();
      _isLoading = false;
    });
  }

  void _increment() {
    setState(() {
      _counter++;
      _totalLifetime++;
    });

    _pulseController.forward(from: 0);

    if (appHapticsNotifier.value) {
      HapticFeedback.lightImpact();
    }

    _storageService?.setLastTasbeehCount(_counter);
    _storageService?.incrementTotalTasbeehCount();
    appDataRefreshNotifier.value++;

    if (_target > 0 && _counter == _target) {
      setState(() {
        _rounds++;
      });
      if (appHapticsNotifier.value) {
        HapticFeedback.heavyImpact();
      }
      _showTargetCompleteDialog();
    }
  }

  void _reset() {
    setState(() {
      _counter = 0;
    });
    _storageService?.setLastTasbeehCount(0);
    if (appHapticsNotifier.value) {
      HapticFeedback.mediumImpact();
    }
  }

  void _selectZekr(String zekr) {
    setState(() {
      _activeZekr = zekr;
      _counter = 0;
    });
    _storageService?.setLastTasbeehZekr(zekr);
    _storageService?.setLastTasbeehCount(0);
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
  }

  void _selectTarget(int target) {
    setState(() {
      _target = target;
      _counter = 0;
    });
    _storageService?.setLastTasbeehTarget(target);
    _storageService?.setLastTasbeehCount(0);
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _showAddCustomZekrDialog() async {
    final controller = TextEditingController();
    final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    Future<void> save() async {
      final text = controller.text.trim();
      if (text.isNotEmpty) {
        await _storageService?.addCustomTasbeehZekr(text);
        setState(() {
          if (!_allAdhkar.contains(text)) {
            _customAdhkar.add(text);
          }
          _activeZekr = text;
          _counter = 0;
        });
        await _storageService?.setLastTasbeehZekr(text);
        await _storageService?.setLastTasbeehCount(0);
      }
    }

    if (isApple) {
      await showCupertinoDialog(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text(
            'إضافة ذكر للتسبيح',
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
          ),
          content: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: CupertinoTextField(
              controller: controller,
              autofocus: true,
              textAlign: TextAlign.right,
              placeholder: 'مثال: سبحان الله وبحمده',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () async {
                await save();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('إضافة', style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      );
    } else {
      await showDialog(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          title: const Text('إضافة ذكر للتسبيح', textAlign: TextAlign.center),
          content: TextField(
            controller: controller,
            autofocus: true,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(hintText: 'مثال: سبحان الله وبحمده'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                await save();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      );
    }
    controller.dispose();
  }

  void _showTargetCompleteDialog() {
    final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    if (isApple) {
      showCupertinoDialog(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text(
            'تقبل الله منك',
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
          ),
          content: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'أتممت التسبيح بمعدل $_target مرة لذكر:\n« $_activeZekr »',
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5),
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('استمرار', style: TextStyle(fontFamily: 'Cairo')),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                Navigator.pop(ctx);
                _reset();
              },
              child: const Text('دورة جديدة', style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      );
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: goldAccent.withValues(alpha: 0.5)),
        ),
        title: const Text('تقبل الله منك', textAlign: TextAlign.center),
        content: Text(
          'أتممت التسبيح بمعدل $_target مرة لذكر:\n« $_activeZekr »',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('استمرار')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _reset();
            },
            child: const Text('دورة جديدة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final progress = _target > 0
        ? (_counter / _target).clamp(0.0, 1.0)
        : ((_counter % 33) / 33.0);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'المسبحة الإلكترونية',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 22,
              ),
            ),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _reset,
              child: Icon(
                CupertinoIcons.refresh,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                size: 21,
              ),
            ),
          ),
          if (_isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else
            SliverFillRemaining(
              hasScrollBody: true,
              child: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final medallionSize =
                        (constraints.maxHeight * 0.35).clamp(155.0, 260.0);
                    return Column(
                    children: [
                      const SizedBox(height: 8),

                      /// ── Recitations Selector + Add Custom Button ──
                      SizedBox(
                        height: 42,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _allAdhkar.length + 1,
                          physics: const BouncingScrollPhysics(),
                          itemBuilder: (context, index) {
                            if (index == _allAdhkar.length) {
                              return GestureDetector(
                                onTap: _showAddCustomZekrDialog,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 5),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: goldAccent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(color: goldAccent.withValues(alpha: 0.6)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(CupertinoIcons.plus, size: 15, color: goldAccent),
                                      const SizedBox(width: 4),
                                      Text(
                                        'ذكر مخصص',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? AppColors.darkGold : AppColors.primaryDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            final zekr = _allAdhkar[index];
                            final isSelected = zekr == _activeZekr;
                            return GestureDetector(
                              onTap: () => _selectZekr(zekr),
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 5),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : (isDark ? AppColors.darkSurface : AppColors.surface),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: isSelected
                                        ? goldAccent.withValues(alpha: 0.6)
                                        : (isDark ? AppColors.darkBorder : AppColors.border),
                                    width: 0.8,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    zekr,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                      color: isSelected
                                          ? Colors.white
                                          : (isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.textPrimary),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 14),

                      /// ── Sana'a Heritage Sliding Segmented Control for Target ──
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SanaaSegmentedControl<int>(
                          height: 44,
                          groupValue: _target,
                          onChanged: _selectTarget,
                          options: const [
                            SanaaSegmentOption(value: 33, label: '٣٣'),
                            SanaaSegmentOption(value: 99, label: '٩٩'),
                            SanaaSegmentOption(value: 100, label: '١٠٠'),
                            SanaaSegmentOption(value: 0, label: 'مفتوح'),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      /// ── Stats Strip: Rounds & Lifetime Total ──
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _MiniStatChip(
                            icon: CupertinoIcons.repeat,
                            label: 'الدورات: $_rounds',
                            isDark: isDark,
                          ),
                          const SizedBox(width: 10),
                          _MiniStatChip(
                            icon: CupertinoIcons.sparkles,
                            label: 'الإجمالي: $_totalLifetime',
                            isDark: isDark,
                          ),
                        ],
                      ),

                      const Spacer(),

                      /// ── Active Zekr Banner ──
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          '« $_activeZekr »',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _target > 0 ? 'الهدف المحدد: $_target تسبيحة' : 'عداد تسبيح حر ومفتوح',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),

                      const Spacer(),

                      /// ── Sana'a Brass & Emerald Tasbeeh Medallion ──
                      GestureDetector(
                        onTap: _increment,
                        child: ScaleTransition(
                          scale: _pulseAnimation,
                          child: Container(
                            height: medallionSize,
                            width: medallionSize,
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSurface : AppColors.surface,
                              shape: BoxShape.circle,
                              boxShadow: isDark
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.35),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                    ]
                                  : [
                                      BoxShadow(
                                        color: AppColors.primaryDark.withValues(alpha: 0.09),
                                        blurRadius: 24,
                                        spreadRadius: 2,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                            ),
                            child: CustomPaint(
                              painter: TasbeehBezelPainter(
                                progress: progress,
                                primaryColor: AppColors.primary,
                                goldColor: goldAccent,
                                trackColor:
                                    isDark ? AppColors.darkBorder : AppColors.surfaceVariant,
                                beadCount:
                                    _target == 99 || _target == 100 ? 33 : (_target > 0 ? _target : 33),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$_counter',
                                      style: TextStyle(
                                        fontSize: medallionSize * 0.23,
                                        fontWeight: FontWeight.w900,
                                        height: 1.05,
                                        color: isDark
                                            ? AppColors.darkTextPrimary
                                            : AppColors.primaryDark,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    SanaaniFriezeDivider(horizontalPadding: medallionSize * 0.26),
                                    const SizedBox(height: 6),
                                    Text(
                                      'انقر للتسبيح',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: goldAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const Spacer(flex: 2),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.hand_draw_fill,
                            color: goldAccent,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'انقر في أي مكان داخل المسبحة للعد',
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),

                      const Spacer(),
                    ],
                  );
                },
              ),
              ),
            ),
        ],
      ),
    );
  }

}

class _MiniStatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;

  const _MiniStatChip({
    required this.icon,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: goldAccent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
