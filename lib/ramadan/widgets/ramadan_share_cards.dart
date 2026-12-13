import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/yemeni_ornaments.dart';
import '../services/ramadan_share_service.dart';

/// Opens a preview modal for any Sana'a Heritage shareable card with PNG share & save.
Future<void> showShareCardPreviewSheet({
  required BuildContext context,
  required String title,
  required Widget cardContent,
  required String fileName,
  required String shareMessage,
}) async {
  final boundaryKey = GlobalKey();
  await showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              RepaintBoundary(
                key: boundaryKey,
                child: cardContent,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Builder(
                      builder: (btnCtx) => ElevatedButton.icon(
                        onPressed: () async {
                          await RamadanShareService.captureAndShareWidget(
                            boundaryKey,
                            fileName: fileName,
                            shareText: shareMessage,
                            context: btnCtx,
                          );
                        },
                        icon: const Icon(CupertinoIcons.share, size: 18),
                        label: const Text('مشاركة البطاقة'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Builder(
                      builder: (btnCtx) => OutlinedButton.icon(
                        onPressed: () async {
                          final path = await RamadanShareService.captureAndShareWidget(
                            boundaryKey,
                            fileName: fileName,
                            shareText: shareMessage,
                            saveToDocuments: true,
                            context: btnCtx,
                          );
                          if (ctx.mounted && path != null) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تم حفظ البطاقة محلياً ومشاركتها'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          }
                        },
                        icon: const Icon(CupertinoIcons.arrow_down_doc, size: 18),
                        label: const Text('حفظ محلياً'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          foregroundColor: isDark ? AppColors.darkGold : AppColors.primary,
                          side: BorderSide(
                            color: (isDark ? AppColors.darkGold : AppColors.accent)
                                .withValues(alpha: 0.6),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class SanaaShareCardFrame extends StatelessWidget {
  final String badge;
  final String headline;
  final String body;
  final String footer;

  const SanaaShareCardFrame({
    super.key,
    required this.badge,
    required this.headline,
    required this.body,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.primaryDark],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.accent, width: 1.4),
        ),
        child: Stack(
          children: [
            const YemeniQamariyaBackdrop(
              color: AppColors.goldLight,
              opacity: 0.14,
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.accent.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  YemeniStarBadge(
                    size: 64,
                    fillColor: AppColors.accent.withValues(alpha: 0.22),
                    borderColor: AppColors.goldLight,
                    child: const Icon(
                      CupertinoIcons.moon_stars_fill,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const SanaaniFriezeDivider(
                    color: AppColors.goldLight,
                    horizontalPadding: 36,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 14.5,
                      height: 1.75,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    footer,
                    style: TextStyle(
                      color: AppColors.goldLight.withValues(alpha: 0.85),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
