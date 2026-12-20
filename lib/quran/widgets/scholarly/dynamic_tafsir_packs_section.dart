import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../models/quran_tafsir_pack_models.dart';
import '../../services/quran_tafsir_manager_service.dart';
import '../../services/quran_tafsir_service.dart';
import '../sheets/mushaf_tafsir_manager_sheet.dart';
import 'ayah_scholar_cards.dart';

/// Wahy-inspired focused Tafsir reader + switcher + comparison section inside
/// `AyahDetailsSheet`. Automatically displays downloaded offline Tafsirs,
/// updates on ayah stepping (`didUpdateWidget`), and shows explicit loading
/// and empty/missing-ayah notices (never silently blank).
class DynamicTafsirPacksSection extends StatefulWidget {
  final int surah;
  final int ayah;
  final AyahScholarlyBundle bundle;
  final bool isDark;
  final Color primary;
  final Color goldAccent;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;
  final VoidCallback? onOpenIrabTab;

  const DynamicTafsirPacksSection({
    super.key,
    required this.surah,
    required this.ayah,
    required this.bundle,
    required this.isDark,
    required this.primary,
    required this.goldAccent,
    this.onJumpToAyah,
    this.onOpenIrabTab,
  });

  @override
  State<DynamicTafsirPacksSection> createState() =>
      _DynamicTafsirPacksSectionState();
}

class _DynamicTafsirPacksSectionState extends State<DynamicTafsirPacksSection> {
  final _mgr = QuranTafsirManagerService.instance;
  List<QuranTafsirPack> _packs = kDefaultTafsirCatalog
      .where((p) => p.isBundled)
      .toList(growable: false);
  final Map<String, String?> _extraTexts = {};
  String? _selectedPackId; // null => show all enabled
  bool _compareMode = false;
  final Set<String> _comparePackIds = {};
  bool _loadingExtras = false;

  @override
  void initState() {
    super.initState();
    _mgr.packsChangedNotifier.addListener(_load);
    _mgr.activePackIdNotifier.addListener(_syncActivePack);
    _load();
  }

  @override
  void didUpdateWidget(covariant DynamicTafsirPacksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surah != widget.surah || oldWidget.ayah != widget.ayah) {
      _load();
    }
  }

  @override
  void dispose() {
    _mgr.packsChangedNotifier.removeListener(_load);
    _mgr.activePackIdNotifier.removeListener(_syncActivePack);
    super.dispose();
  }

  void _syncActivePack() {
    final active = _mgr.activePackIdNotifier.value;
    if (active != null &&
        _packs.any((p) => p.packId == active) &&
        mounted) {
      setState(() {
        _compareMode = false;
        _selectedPackId = active;
      });
    }
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loadingExtras = true);
    try {
      final savedSelected = await _mgr.loadSelectedPackId();
      final enabled = await _mgr.getEnabledInstalledPacks();
      final texts = <String, String?>{};
      for (final p in enabled) {
        if (p.packId != 'saadi' && p.packId != 'muyassar') {
          texts[p.packId] = await _mgr.getTafsirText(
            p.packId,
            widget.surah,
            widget.ayah,
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _packs = enabled;
        _extraTexts
          ..clear()
          ..addAll(texts);
        _loadingExtras = false;
        if (_selectedPackId == null &&
            savedSelected != null &&
            enabled.any((p) => p.packId == savedSelected)) {
          _selectedPackId = savedSelected;
        }
        if (_selectedPackId != null &&
            !_packs.any((p) => p.packId == _selectedPackId)) {
          _selectedPackId = null;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadingExtras = false);
    }
  }

  static String _shortChipLabel(String nameAr) {
    if (nameAr.contains('المختصر')) return 'المختصر';
    if (nameAr.contains('الميسّر') || nameAr.contains('الميسر')) return 'الميسّر';
    if (nameAr.contains('السعدي')) return 'السعدي';
    if (nameAr.contains('ابن كثير')) return 'ابن كثير';
    if (nameAr.contains('الطبري')) return 'الطبري';
    if (nameAr.contains('القرطبي')) return 'القرطبي';
    if (nameAr.contains('الرازي')) return 'الرازي';
    if (nameAr.contains('البيضاوي')) return 'البيضاوي';
    if (nameAr.contains('البغوي')) return 'البغوي';
    if (nameAr.contains('الجلالين')) return 'الجلالين';
    return nameAr
        .replaceFirst('التفسير ', '')
        .replaceFirst('تفسير ', '')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final List<QuranTafsirPack> visible;
    if (_compareMode && _comparePackIds.isNotEmpty) {
      visible = _packs
          .where((p) => _comparePackIds.contains(p.packId))
          .toList(growable: false);
    } else if (_selectedPackId == null) {
      visible = _packs;
    } else {
      visible = _packs
          .where((p) => p.packId == _selectedPackId)
          .toList(growable: false);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: const Text('الكل', style: TextStyle(fontSize: 12)),
                  selected: !_compareMode && _selectedPackId == null,
                  onSelected: (_) {
                    setState(() {
                      _compareMode = false;
                      _selectedPackId = null;
                    });
                    _mgr.setSelectedPackId(null);
                  },
                ),
              ),
              if (_packs.length >= 2)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: const Text('مقارنة', style: TextStyle(fontSize: 12)),
                    selected: _compareMode,
                    onSelected: (v) => setState(() {
                      _compareMode = v;
                      if (v && _comparePackIds.isEmpty) {
                        _comparePackIds.addAll(
                          _packs.take(2).map((p) => p.packId),
                        );
                      }
                    }),
                  ),
                ),
              ..._packs.map(
                (p) => Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(
                      _shortChipLabel(p.nameAr),
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _compareMode
                        ? _comparePackIds.contains(p.packId)
                        : _selectedPackId == p.packId,
                    onSelected: (_) {
                      setState(() {
                        if (_compareMode) {
                          if (_comparePackIds.contains(p.packId)) {
                            if (_comparePackIds.length > 1) {
                              _comparePackIds.remove(p.packId);
                            }
                          } else {
                            _comparePackIds.add(p.packId);
                          }
                        } else {
                          _selectedPackId = p.packId;
                        }
                      });
                      if (!_compareMode) {
                        _mgr.setSelectedPackId(p.packId);
                      }
                    },
                  ),
                ),
              ),
              if (widget.onOpenIrabTab != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ActionChip(
                    avatar: Icon(
                      CupertinoIcons.textformat_abc,
                      size: 14,
                      color: widget.goldAccent,
                    ),
                    label: const Text(
                      'شجرة الإعراب',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: widget.onOpenIrabTab,
                  ),
                ),
              ActionChip(
                avatar: Icon(
                  CupertinoIcons.slider_horizontal_3,
                  size: 14,
                  color: widget.primary,
                ),
                label: const Text(
                  'إدارة التفاسير',
                  style: TextStyle(fontSize: 12),
                ),
                onPressed: () => showMushafTafsirManagerSheet(
                  context: context,
                  onJumpToAyah: widget.onJumpToAyah == null
                      ? null
                      : (p, s, a) {
                          Navigator.of(context).pop();
                          widget.onJumpToAyah!(p, s, a);
                        },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_loadingExtras && _packs.any((p) => !p.isBundled))
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'لا يوجد تفسير مفعّل حالياً. اضغط «إدارة التفاسير» لتفعيل تفسير.',
              textAlign: TextAlign.center,
              style: TextStyle(color: widget.primary, fontSize: 13),
            ),
          ),
        for (final pack in visible) ...[
          if (pack.packId == 'saadi' && widget.bundle.tafsirSaadi != null) ...[
            ScholarCard(
              ctx: context,
              icon: CupertinoIcons.book_solid,
              title: pack.nameAr,
              sourceLabel: '${pack.authorAr} • ${pack.sourceName}',
              accentColor: widget.primary,
              isDark: widget.isDark,
              note: widget.bundle.saadiGroupedNote,
              body: widget.bundle.tafsirSaadi!,
            ),
            const SizedBox(height: 12),
          ] else if (pack.packId == 'muyassar' &&
              widget.bundle.tafsirMuyassar != null) ...[
            ScholarCard(
              ctx: context,
              icon: CupertinoIcons.book,
              title: pack.nameAr,
              sourceLabel: '${pack.authorAr} • ${pack.sourceName}',
              accentColor: widget.goldAccent,
              isDark: widget.isDark,
              body: widget.bundle.tafsirMuyassar!,
            ),
            const SizedBox(height: 12),
          ] else if (!pack.isBundled) ...[
            if (_extraTexts[pack.packId] != null)
              ScholarCard(
                ctx: context,
                icon: CupertinoIcons.book_solid,
                title: pack.nameAr,
                sourceLabel:
                    '${pack.authorAr} • ${pack.sourceName} (${pack.originalTextStatus})',
                accentColor: widget.primary,
                isDark: widget.isDark,
                body: _extraTexts[pack.packId]!,
              )
            else if (!_loadingExtras)
              ScholarCard(
                ctx: context,
                icon: CupertinoIcons.info_circle,
                title: pack.nameAr,
                sourceLabel: '${pack.authorAr} • ${pack.sourceName}',
                accentColor: Colors.grey,
                isDark: widget.isDark,
                body:
                    'لا يوجد نص مستقل لهذه الآية في هذه النسخة (قد يكون تفسيرها مدمجاً ضمن الآية السابقة أو غير مشمول في المخطوطة الأصلية).',
              ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}
