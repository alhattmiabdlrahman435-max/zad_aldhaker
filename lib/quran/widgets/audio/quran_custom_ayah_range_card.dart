import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

class QuranCustomAyahRangeCard extends StatelessWidget {
  final String surahName;
  final int maxAyahInSurah;
  final int rangeStartAyah;
  final int rangeEndAyah;
  final bool isDark;
  final ValueChanged<int> onStartChanged;
  final ValueChanged<int> onEndChanged;

  const QuranCustomAyahRangeCard({
    super.key,
    required this.surahName,
    required this.maxAyahInSurah,
    required this.rangeStartAyah,
    required this.rangeEndAyah,
    required this.isDark,
    required this.onStartChanged,
    required this.onEndChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF212E29)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'نطاق الحفظ في سورة $surahName',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.accent.withValues(
                                              alpha: isDark ? 0.14 : 0.08,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: AppColors.accent
                                                  .withValues(alpha: 0.25),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              const Text(
                                                'من آية',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              DropdownButtonHideUnderline(
                                                child: DropdownButton<int>(
                                                  isDense: true,
                                                  value: rangeStartAyah,
                                                  items: List.generate(
                                                    maxAyahInSurah,
                                                    (i) => DropdownMenuItem(
                                                      value: i + 1,
                                                      child: Text(
                                                        toArabicIndicDigits(
                                                          i + 1,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  onChanged: (v) {
                                                    if (v == null) return;
                                                    onStartChanged(v);
                                                  },
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Icon(
                                          Icons.arrow_back_rounded,
                                          size: 16,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.accent.withValues(
                                              alpha: isDark ? 0.14 : 0.08,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: AppColors.accent
                                                  .withValues(alpha: 0.25),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              const Text(
                                                'إلى آية',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              DropdownButtonHideUnderline(
                                                child: DropdownButton<int>(
                                                  isDense: true,
                                                  value: rangeEndAyah,
                                                  items: List.generate(
                                                    maxAyahInSurah -
                                                        rangeStartAyah +
                                                        1,
                                                    (i) {
                                                      final val =
                                                          rangeStartAyah + i;
                                                      return DropdownMenuItem(
                                                        value: val,
                                                        child: Text(
                                                          toArabicIndicDigits(
                                                            val,
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                  onChanged: (v) {
                                                    if (v != null) {
                                                      onEndChanged(v);
                                                    }
                                                  },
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
