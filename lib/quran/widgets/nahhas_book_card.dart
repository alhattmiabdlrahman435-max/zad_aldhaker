import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../models/nahhas_books_models.dart';
import '../screens/nahhas_books_library_screen.dart';
import 'sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Entry card rendered at the top of `NahhasMushafsLibraryScreen` (Section 3).
class NahhasBooksEntryCard extends StatelessWidget {
  const NahhasBooksEntryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final total = NahhasBookEntry.catalog.length;
    final mutoonCount = NahhasBookEntry.catalog
        .where((e) => e.kind == NahhasBookKind.matn)
        .length;
    final pdfCount = total - mutoonCount;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('nahhas_books_entry_card'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const NahhasBooksLibraryScreen(),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFB4842E).withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFB4842E).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  CupertinoIcons.collections_solid,
                  color: Color(0xFFB4842E),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مكتبة الكتب والمتون العلمية',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${toArabicIndicDigits(mutoonCount)} متون أوفلاين • ${toArabicIndicDigits(pdfCount)} كتاباً للشيخ علي النحاس',
                      style: TextStyle(fontSize: 11.8, color: muted),
                    ),
                  ],
                ),
              ),
              Icon(CupertinoIcons.chevron_left, size: 18, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Individual card for a Matn or PDF book inside `NahhasBooksLibraryScreen`.
class NahhasBookItemCard extends StatelessWidget {
  const NahhasBookItemCard({
    super.key,
    required this.entry,
    required this.isReady,
    required this.isFav,
    required this.downloadProgress,
    required this.downloadLabel,
    required this.cardBg,
    required this.textColor,
    required this.mutedColor,
    required this.onToggleFavorite,
    required this.onOpen,
    required this.onCancelDownload,
    required this.onDelete,
  });

  final NahhasBookEntry entry;
  final bool isReady;
  final bool isFav;
  final double? downloadProgress;
  final String downloadLabel;
  final Color cardBg;
  final Color textColor;
  final Color mutedColor;
  final VoidCallback onToggleFavorite;
  final VoidCallback onOpen;
  final VoidCallback onCancelDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isMatn = entry.kind == NahhasBookKind.matn;
    final badgeColor = isMatn ? const Color(0xFFB4842E) : const Color(0xFF174C3C);
    final countText = isMatn
        ? '${toArabicIndicDigits(entry.pagesOrVerses)} بيتاً'
        : '${toArabicIndicDigits(entry.pagesOrVerses)} ص • ${entry.sizeMb.toStringAsFixed(1)} م.ب';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: badgeColor.withValues(alpha: isReady ? 0.30 : 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _badge(entry.category.arabicLabel, badgeColor),
              const SizedBox(width: 6),
              if (isMatn)
                _badge('أوفلاين نصّي ✓', const Color(0xFF0D9488))
              else if (isReady)
                _badge('محمّل أوفلاين ✓', const Color(0xFF0D9488)),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  size: 18,
                  color: isFav ? const Color(0xFFDC2626) : mutedColor,
                ),
                onPressed: onToggleFavorite,
              ),
            ],
          ),
          Text(
            entry.title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${entry.author} • $countText',
            style: TextStyle(fontSize: 11.4, color: mutedColor),
          ),
          const SizedBox(height: 5),
          Text(
            entry.description,
            style: TextStyle(fontSize: 12, height: 1.45, color: mutedColor),
          ),
          if (downloadProgress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: downloadProgress,
                minHeight: 6,
                backgroundColor: badgeColor.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation(badgeColor),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  downloadLabel,
                  style: TextStyle(fontSize: 11.5, color: mutedColor),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onCancelDownload,
                  child: const Text('إلغاء', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: Key('nahhas_book_open_${entry.id}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: badgeColor,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                    onPressed: onOpen,
                    icon: Icon(
                      isReady
                          ? CupertinoIcons.book
                          : CupertinoIcons.cloud_download,
                      size: 16,
                    ),
                    label: Text(
                      isMatn
                          ? 'قراءة المتن'
                          : (isReady ? 'قراءة الكتاب' : 'تنزيل وقراءة'),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
                if (!isMatn && isReady) ...[
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'حذف النسخة المحلية',
                    onPressed: onDelete,
                    icon: const Icon(
                      CupertinoIcons.trash,
                      size: 17,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 10.2,
        fontWeight: FontWeight.w800,
        color: color,
      ),
    ),
  );
}
