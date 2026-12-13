import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class RepeatCounter extends StatelessWidget {
  final int total;
  final int current;

  const RepeatCounter({
    super.key,
    required this.total,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        total,
        (index) {
          final isActive = index < current;

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            height: 14,
            width: 14,
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primary
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: AppColors.primary,
                width: 2,
              ),
            ),
          );
        },
      ),
    );
  }
}
