import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

/// Native iOS CupertinoSliverNavigationBar styled with Sana'a Islamic Heritage tokens.
class SanaaCupertinoSliverNavBar extends StatelessWidget {
  final String title;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final Widget? trailing;
  final PreferredSizeWidget? bottom;
  final NavigationBarBottomMode? bottomMode;
  final bool stretch;

  const SanaaCupertinoSliverNavBar({
    super.key,
    required this.title,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.trailing,
    this.bottom,
    this.bottomMode,
    this.stretch = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.darkBackground.withValues(alpha: 0.85)
        : AppColors.background.withValues(alpha: 0.88);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final titleColor = isDark ? AppColors.darkTextPrimary : AppColors.primary;

    return CupertinoSliverNavigationBar(
      largeTitle: Text(
        title,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 26,
          fontWeight: FontWeight.w900,
          color: titleColor,
          letterSpacing: -0.3,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      middle: Text(
        title,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 16.5,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      alwaysShowMiddle: false,
      leading: leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      trailing: trailing,
      backgroundColor: bgColor,
      border: Border(
        bottom: BorderSide(color: borderColor, width: 0.5),
      ),
      automaticBackgroundVisibility: true,
      enableBackgroundFilterBlur: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      transitionBetweenRoutes: false,
      stretch: stretch,
      bottom: bottom,
      bottomMode: bottomMode,
    );
  }
}

/// iOS inset-grouped container following Apple HIG grouped table aesthetics.
class IosInsetGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  const IosInsetGroup({
    super.key,
    required this.children,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.border;

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: dividerColor, width: 0.7),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(
                  height: 0.7,
                  thickness: 0.7,
                  indent: 58,
                  color: dividerColor.withValues(alpha: 0.75),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows a native iOS CupertinoDatePicker (time mode) on Apple platforms
/// and falls back cleanly to Material TimePicker on Android.
Future<TimeOfDay?> showPlatformTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) async {
  final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  if (!isApple) {
    return showTimePicker(
      context: context,
      useRootNavigator: true,
      initialTime: initialTime,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: isDark
                ? const ColorScheme.dark(
                    primary: AppColors.secondary,
                    onPrimary: Colors.white,
                    surface: AppColors.darkSurface,
                    onSurface: AppColors.darkTextPrimary,
                  )
                : const ColorScheme.light(
                    primary: AppColors.primary,
                    onPrimary: Colors.white,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
          ),
          child: child!,
        );
      },
    );
  }

  DateTime selected = DateTime(2026, 1, 1, initialTime.hour, initialTime.minute);
  final confirmed = await showCupertinoModalPopup<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) {
      return Container(
        height: 300,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      width: 0.7,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(
                        'إلغاء',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      'اختر الوقت',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(
                        'تم',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkGold : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: isDark ? Brightness.dark : Brightness.light,
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    initialDateTime: selected,
                    use24hFormat: false,
                    onDateTimeChanged: (dt) {
                      selected = dt;
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (confirmed == true) {
    return TimeOfDay(hour: selected.hour, minute: selected.minute);
  }
  return null;
}

/// Platform-appropriate confirmation dialog (CupertinoAlertDialog on iOS).
Future<bool> showPlatformConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  bool isDestructive = false,
}) async {
  final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  if (isApple) {
    final result = await showCupertinoDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            message,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDestructiveAction: isDestructive,
            isDefaultAction: !isDestructive,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel, style: const TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  final result = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: isDestructive ? AppColors.destructive : AppColors.primary,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

class SanaaSegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const SanaaSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// Refined sliding pill segmented control blending iOS smoothness with Sana'a Islamic Heritage.
class SanaaSegmentedControl<T> extends StatelessWidget {
  final List<SanaaSegmentOption<T>> options;
  final T groupValue;
  final ValueChanged<T> onChanged;
  final double height;

  const SanaaSegmentedControl({
    super.key,
    required this.options,
    required this.groupValue,
    required this.onChanged,
    this.height = 46,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final selectedIndex = options.indexWhere((o) => o.value == groupValue).clamp(0, options.length - 1);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceVariant
            : AppColors.surfaceVariant.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.8,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / options.length;
          final visualIndex = isRtl ? (options.length - 1 - selectedIndex) : selectedIndex;

          return Stack(
            children: [
              /// Smooth sliding active pill
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: visualIndex * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [AppColors.secondary, AppColors.primary]
                          : [AppColors.primary, AppColors.secondary],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: goldAccent.withValues(alpha: 0.55),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryDark.withValues(alpha: isDark ? 0.35 : 0.16),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),

              /// Segment labels & icons
              Row(
                children: options.map((option) {
                  final isSelected = option.value == groupValue;
                  final textColor = isSelected
                      ? Colors.white
                      : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary);

                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (!isSelected) {
                          HapticFeedback.selectionClick();
                          onChanged(option.value);
                        }
                      },
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (option.icon != null) ...[
                                  Icon(
                                    option.icon,
                                    size: 14,
                                    color: isSelected
                                        ? AppColors.goldLight
                                        : textColor.withValues(alpha: 0.8),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 180),
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 13,
                                    fontWeight:
                                        isSelected ? FontWeight.bold : FontWeight.w600,
                                    color: textColor,
                                  ),
                                  child: Text(option.label),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}
