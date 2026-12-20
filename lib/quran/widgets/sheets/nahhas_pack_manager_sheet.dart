import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../services/nahhas_moshaf_pack_manager.dart';
import '../../services/quran_nahhas_mushaf_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Modal sheet for on-demand Download / Unzip / Delete of Section 3 illustrated
/// Mushaf image packs (stored in `ApplicationDocumentsDirectory/nahhas_moshafs/`).
Future<bool?> showNahhasPackManagerSheet({
  required BuildContext context,
  required NahhasMushafCatalogEntry entry,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasPackManagerBody(entry: entry),
  );
}

class _NahhasPackManagerBody extends StatefulWidget {
  const _NahhasPackManagerBody({required this.entry});

  final NahhasMushafCatalogEntry entry;

  @override
  State<_NahhasPackManagerBody> createState() => _NahhasPackManagerBodyState();
}

class _NahhasPackManagerBodyState extends State<_NahhasPackManagerBody> {
  final TextEditingController _urlCtrl = TextEditingController();
  bool _loading = true;
  bool _downloaded = false;
  int _pageCount = 0;
  int _sizeBytes = 0;
  bool _busy = false;
  double _progress = 0.0;
  String _statusText = '';
  String? _error;
  bool _showUrlField = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final store = QuranNahhasMushafStore.instance;
    final mgr = NahhasMoshafPackManager.instance;
    final customUrl = await mgr.loadCustomPackUrl(widget.entry.id);
    final effectiveUrl = customUrl ?? widget.entry.illustratedPackUrl;
    final storageKey =
        NahhasMoshafPackManager.storageKeyFor(widget.entry.id, effectiveUrl);
    final downloaded = await store.isIllustratedPackDownloaded(storageKey);
    final count = await mgr.downloadedPageCount(storageKey);
    final size = await store.illustratedPackSizeBytes(storageKey);
    if (!mounted) return;
    _urlCtrl.text = effectiveUrl;
    setState(() {
      _downloaded = downloaded;
      _pageCount = count;
      _sizeBytes = size;
      _loading = false;
    });
  }

  Future<void> _startDownload() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'يرجى إدخال رابط حزمة الصفحات (ZIP).');
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0.02;
      _statusText = 'جاري بدء التنزيل...';
      _error = null;
    });
    try {
      if (url != widget.entry.illustratedPackUrl.trim()) {
        await NahhasMoshafPackManager.instance.saveCustomPackUrl(
          widget.entry.id,
          url,
        );
      }
      await QuranNahhasMushafStore.instance.downloadIllustratedPack(
        entry: widget.entry,
        urlOverride: url,
        onProgress: (p, label) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _statusText = label;
          });
        },
      );
      await _refresh();
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'تعذّر تنزيل الحزمة: $e';
      });
    }
  }

  Future<void> _deletePack() async {
    setState(() {
      _busy = true;
      _statusText = 'جاري حذف الصفحات المحفوظة...';
      _error = null;
    });
    try {
      final storageKey = NahhasMoshafPackManager.storageKeyFor(
        widget.entry.id,
        _urlCtrl.text.trim().isNotEmpty
            ? _urlCtrl.text.trim()
            : widget.entry.illustratedPackUrl,
      );
      await QuranNahhasMushafStore.instance.deleteIllustratedPack(storageKey);
      await _refresh();
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).pop(false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'تعذّر حذف الحزمة: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final mb = (_sizeBytes / 1048576).toStringAsFixed(1);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.cloud_download,
                    color: AppColors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'حزمة الصفحات المصوّرة — ${widget.entry.rawi}',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'الوضع الرقمي ذو العمودين يعمل أوفلاين ١٠٠٪ دائماً بدون تنزيل. تنزيل الحزمة المصوّرة اختياري لعرض صفحات المصحف المصوّرة مع طبقة تظليل الآيات التفاعلية.',
                style: TextStyle(fontSize: 12, height: 1.5, color: muted),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CupertinoActivityIndicator()),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (_downloaded ? const Color(0xFF174C3C) : muted)
                        .withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _downloaded
                            ? CupertinoIcons.checkmark_seal_fill
                            : CupertinoIcons.photo_on_rectangle,
                        color: _downloaded ? const Color(0xFF174C3C) : muted,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _downloaded
                              ? 'مثبّت محلياً (${toArabicIndicDigits(_pageCount)} صفحة • $mb MB)'
                              : 'غير مثبّت بعد (٦٠٤ صفحات WebP مضغوطة في ZIP)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_busy) ...[
                  LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                    borderRadius: BorderRadius.circular(6),
                    minHeight: 7,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _statusText,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ] else ...[
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFDC0000),
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showUrlField = !_showUrlField),
                    icon: const Icon(CupertinoIcons.link, size: 16),
                    label: Text(
                      _showUrlField
                          ? 'إخفاء رابط الحزمة'
                          : 'تخصيص رابط الحزمة (R2 / GitHub Releases)',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (_showUrlField) ...[
                    TextField(
                      key: const Key('nahhas_pack_url_field'),
                      controller: _urlCtrl,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'رابط ملف qaloon_pages.zip',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('nahhas_pack_download_btn'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: _startDownload,
                          icon: const Icon(
                            CupertinoIcons.cloud_download_fill,
                            size: 18,
                          ),
                          label: Text(
                            _downloaded ? 'إعادة تنزيل الحزمة' : 'تنزيل الحزمة',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      if (_downloaded) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          key: const Key('nahhas_pack_delete_btn'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC0000),
                            side: const BorderSide(color: Color(0xFFDC0000)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                          ),
                          onPressed: _deletePack,
                          icon: const Icon(CupertinoIcons.trash, size: 17),
                          label: const Text('حذف'),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
