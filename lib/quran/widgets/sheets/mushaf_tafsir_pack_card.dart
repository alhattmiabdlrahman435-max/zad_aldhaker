import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_tafsir_pack_models.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Card displaying one Tafsir pack inside [showMushafTafsirManagerSheet],
/// including category badge, scholarly description, multi-select checkbox for
/// batch downloads, reorder/toggle/delete, and source/version/license attribution.
class MushafTafsirPackCard extends StatelessWidget {
  final QuranTafsirPack pack;
  final int index;
  final int totalCount;
  final double? downloadProgress;
  final bool isSelectedForBatch;
  final Color primary;
  final ValueChanged<bool> onToggleBatchSelect;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onDownload;
  final VoidCallback onCancelDownload;
  final VoidCallback onDelete;

  const MushafTafsirPackCard({
    super.key,
    required this.pack,
    required this.index,
    required this.totalCount,
    required this.downloadProgress,
    required this.isSelectedForBatch,
    required this.primary,
    required this.onToggleBatchSelect,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onToggleEnabled,
    required this.onDownload,
    required this.onCancelDownload,
    required this.onDelete,
  });

  String _formatSize(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final canBatchSelect = !pack.isInstalled && downloadProgress == null;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: isSelectedForBatch
            ? BorderSide(color: primary, width: 1.4)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (canBatchSelect)
                  Checkbox(
                    value: isSelectedForBatch,
                    visualDensity: VisualDensity.compact,
                    activeColor: AppColors.primary,
                    onChanged: (v) => onToggleBatchSelect(v ?? false),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            pack.nameAr,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              pack.category,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pack.authorAr,
                        style: TextStyle(fontSize: 12, color: primary),
                      ),
                    ],
                  ),
                ),
                if (pack.isInstalled) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تحريك للأعلى',
                    onPressed: index == 0 ? null : onMoveUp,
                    icon: const Icon(CupertinoIcons.chevron_up, size: 16),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تحريك للأسفل',
                    onPressed: index == totalCount - 1 ? null : onMoveDown,
                    icon: const Icon(CupertinoIcons.chevron_down, size: 16),
                  ),
                  Switch.adaptive(
                    value: pack.isEnabled,
                    activeTrackColor: AppColors.primary,
                    onChanged: onToggleEnabled,
                  ),
                ] else if (downloadProgress != null) ...[
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      value: downloadProgress,
                      strokeWidth: 2.5,
                    ),
                  ),
                  IconButton(
                    tooltip: 'إلغاء',
                    onPressed: onCancelDownload,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ] else
                  FilledButton.tonalIcon(
                    onPressed: onDownload,
                    icon: const Icon(CupertinoIcons.cloud_download, size: 15),
                    label: Text(
                      _formatSize(pack.sizeBytes),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
            if (pack.descriptionAr.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                pack.descriptionAr,
                style: const TextStyle(fontSize: 12, height: 1.45),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${toArabicIndicDigits(pack.expectedAyahCount)} آية • ${pack.sourceName} • v${pack.version}',
                        style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                      ),
                      if (pack.originalTextStatus.isNotEmpty ||
                          pack.licenseId.isNotEmpty)
                        Text(
                          '${pack.originalTextStatus}${pack.originalTextStatus.isNotEmpty && pack.licenseId.isNotEmpty ? ' • ' : ''}${pack.licenseId}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                    ],
                  ),
                ),
                if (pack.isInstalled && !pack.isBundled)
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(
                      CupertinoIcons.trash,
                      size: 14,
                      color: Colors.redAccent,
                    ),
                    label: const Text(
                      'حذف',
                      style: TextStyle(fontSize: 11.5, color: Colors.redAccent),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
