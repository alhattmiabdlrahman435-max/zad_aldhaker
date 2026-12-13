import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

class IosTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const IosTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Floating translucent Liquid Glass Tab Bar adhering to Apple's iOS Tab Bars HIG.
/// Content scrolls subtly beneath the blurred capsule while respecting bottom safe area.
class IosLiquidGlassTabBar extends StatelessWidget {
  final List<IosTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool hapticsEnabled;

  const IosLiquidGlassTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.hapticsEnabled = true,
  });

  static const double barHeight = 62.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.darkGold : AppColors.primary;
    final inactiveColor = isDark
        ? AppColors.darkTextSecondary.withValues(alpha: 0.85)
        : AppColors.textSecondary.withValues(alpha: 0.9);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        bottomPadding > 12 ? bottomPadding - 6 : 10,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            height: barHeight,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurface.withValues(alpha: 0.78)
                  : AppColors.surface.withValues(alpha: 0.80),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : AppColors.primary.withValues(alpha: 0.12),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: List.generate(items.length, (index) {
                final item = items[index];
                final selected = index == currentIndex;
                return Expanded(
                  child: Semantics(
                    selected: selected,
                    label: item.label,
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (hapticsEnabled) {
                          HapticFeedback.selectionClick();
                        }
                        onTap(index);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
                        decoration: BoxDecoration(
                          color: selected
                              ? activeColor.withValues(alpha: isDark ? 0.16 : 0.10)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              selected ? item.activeIcon : item.icon,
                              size: 22,
                              color: selected ? activeColor : inactiveColor,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 10.5,
                                height: 1.15,
                                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                color: selected ? activeColor : inactiveColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Computes total bottom inset needed so scrollable screens clear the floating tab bar cleanly.
double iosTabBarBottomInset(BuildContext context) {
  final bottomPadding = MediaQuery.paddingOf(context).bottom;
  return IosLiquidGlassTabBar.barHeight + (bottomPadding > 0 ? bottomPadding : 16) + 14;
}
