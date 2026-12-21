import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/surah_virtues_adhkar.dart';
import '../models/verified_duas_models.dart';
import '../ramadan/services/ramadan_share_service.dart';
import '../services/duas_virtues_service.dart';
import '../services/verified_duas_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';
import 'zekr_details_screen.dart';

/// الأدعية والأذكار الصحيحة الموثّقة (الدرر السنية + أذكار الصباح والمساء بالفضل والشرح).
class VerifiedDuasScreen extends StatefulWidget {
  const VerifiedDuasScreen({super.key});

  @override
  State<VerifiedDuasScreen> createState() => _VerifiedDuasScreenState();
}

class _VerifiedDuasScreenState extends State<VerifiedDuasScreen> {
  VerifiedDuasData? _data;
  Set<String> _favs = {};
  Object? _error;
  int _tab = 0; // 0=duas, 1=morning/evening, 2=audit
  String _duaFilter = 'all';
  int _periodFilter = -1;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([
        VerifiedDuasService.load(),
        DuasVirtuesService.loadFavorites(VerifiedDuasService.favPrefKey),
      ]);
      if (!mounted) return;
      setState(() {
        _data = res[0] as VerifiedDuasData;
        _favs = res[1] as Set<String>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggleFav(String key) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      VerifiedDuasService.favPrefKey,
      _favs,
      key,
    );
    if (mounted) setState(() => _favs = next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final data = _data;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'الأدعية الموثّقة',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(CupertinoIcons.chevron_forward, color: primary, size: 22),
            ),
          ),
          if (_error != null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('تعذر تحميل الأدعية الموثّقة')),
            )
          else if (data == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CupertinoActivityIndicator()),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    SanaaSegmentedControl<int>(
                      groupValue: _tab,
                      onChanged: (v) => setState(() => _tab = v),
                      options: const [
                        SanaaSegmentOption(value: 0, label: 'الأدعية (142)'),
                        SanaaSegmentOption(value: 1, label: 'الصباح والمساء'),
                        SanaaSegmentOption(value: 2, label: 'تدقيق علمي'),
                      ],
                    ),
                    if (_tab != 2) ...[
                      const SizedBox(height: 10),
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: _tab == 0
                              ? 'ابحث في الدعاء أو الراوي أو التخريج...'
                              : 'ابحث في الذكر أو فضله أو مصدره...',
                          prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                          filled: true,
                          fillColor: Theme.of(context).cardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: isDark ? AppColors.darkBorder : AppColors.border,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSubFilters(gold, isDark),
                    ],
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                2,
                16,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              sliver: _buildBodySliver(data, isDark, gold, primary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubFilters(Color gold, bool isDark) {
    final chips = _tab == 0
        ? [
            ('all', 'الكل'),
            ('quran', 'من القرآن'),
            ('hadith', 'من السنة (صحيح/حسن)'),
            ('fav', 'المفضلة (${_favs.length})'),
          ]
        : [
            ('-1', 'الكل'),
            ('1', 'الصباح'),
            ('2', 'المساء'),
          ];
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: chips.map((c) {
          final sel = _tab == 0
              ? _duaFilter == c.$1
              : _periodFilter.toString() == c.$1;
          return GestureDetector(
            onTap: () => setState(() {
              if (_tab == 0) {
                _duaFilter = c.$1;
              } else {
                _periodFilter = int.parse(c.$1);
              }
            }),
            child: Container(
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
              decoration: BoxDecoration(
                color: sel ? AppColors.primary : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: sel ? gold : (isDark ? AppColors.darkBorder : AppColors.border),
                ),
              ),
              child: Text(
                c.$2,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: sel ? FontWeight.bold : FontWeight.w500,
                  color: sel
                      ? Colors.white
                      : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBodySliver(
    VerifiedDuasData data,
    bool isDark,
    Color gold,
    Color primary,
  ) {
    if (_tab == 0) {
      final list = VerifiedDuasService.filterDuas(
        data.duas,
        query: _query,
        filter: _duaFilter,
        favs: _favs,
      );
      if (list.isEmpty) {
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(36),
            child: Center(child: Text('لا توجد أدعية مطابقة')),
          ),
        );
      }
      return SliverList.builder(
        itemCount: list.length,
        itemBuilder: (_, i) => _VerifiedDuaCard(
          item: list[i],
          isFav: _favs.contains(list[i].favKey),
          onFav: () => _toggleFav(list[i].favKey),
        ),
      );
    }

    if (_tab == 1) {
      final list = VerifiedDuasService.filterMorningEvening(
        data.morningEvening,
        query: _query,
        periodFilter: _periodFilter,
      );
      return SliverList.builder(
        itemCount: list.length,
        itemBuilder: (_, i) => _MorningEveningCard(item: list[i]),
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        Container(
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gold.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'منهجية التوثيق العلمي',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: primary),
              ),
              const SizedBox(height: 6),
              const Text(
                '• قسم «الأدعية (142)» مصفّى من كتاب «مجموع الأذكار» وموثّق عبر «الدرر السنية»، مع استبعاد 7 روايات غير قطعية (الضعيف/الغريب/المسكت عنه/الموقوف).\n'
                '• قسم «الصباح والمساء» يضم 34 ذكراً صحيحاً مع فضل الذكر وشرح المفردات والمصدر التفصيلي.\n'
                '• قسم «فضائل السور» يفصل بين الصحيح والضعيف/الموضوع لئلا يُؤخذ بما لم يصح.',
                style: TextStyle(fontSize: 12.5, height: 1.7),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).push(
                    CupertinoPageRoute(
                      builder: (_) => ZekrDetailsScreen(
                        fullAdhkarList: surahVirtuesAdhkar,
                        initialIndex: 0,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(CupertinoIcons.doc_text_fill, size: 17),
                label: const Text('فتح فضائل السور (الصحيح مع التنبيه للضعيف)'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 4),
          child: Text(
            'مواضع منتقدة في بعض طبعات «حصن المسلم»:',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: primary),
          ),
        ),
        for (final n in data.auditNotes)
          Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.heritageBrown.withValues(alpha: 0.4),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.heritageBrown,
                  ),
                ),
                const SizedBox(height: 4),
                Text(n.detail, style: const TextStyle(fontSize: 12.5, height: 1.6)),
              ],
            ),
          ),
      ]),
    );
  }
}

class _VerifiedDuaCard extends StatelessWidget {
  final VerifiedDuaItem item;
  final bool isFav;
  final VoidCallback onFav;

  const _VerifiedDuaCard({
    required this.item,
    required this.isFav,
    required this.onFav,
  });

  String _shareText() {
    final b = StringBuffer()..writeln(item.text);
    if (item.isQuran) {
      b.write('\n[${item.source}]');
    } else {
      if (item.rawi.isNotEmpty) b.write('\nالراوي: ${item.rawi}');
      if (item.book.isNotEmpty) b.write(' • ${item.book}${item.numLabel}');
      if (item.grade.isNotEmpty) b.write(' • الحكم: ${item.grade}');
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final badgeColor = item.isQuran
        ? primary
        : (item.grade.contains('صحيح') ? AppColors.success : gold);

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.grade.isNotEmpty ? item.grade : (item.isQuran ? 'قرآن' : 'سنة'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: badgeColor),
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onFav,
                icon: Icon(
                  isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  size: 18,
                  color: isFav ? AppColors.heritageBrown : Colors.grey,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _shareText()));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ الدعاء وتخريجه')),
                  );
                },
                icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
              ),
              Builder(
                builder: (btnCtx) => IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => RamadanShareService.shareText(_shareText(), context: btnCtx),
                  icon: const Icon(CupertinoIcons.share, size: 17),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            item.isQuran && item.type == 'quran' ? '﴿ ${item.text} ﴾' : item.text,
            style: TextStyle(
              fontFamily: item.type == 'quran' ? 'UthmanicHafs' : null,
              fontSize: item.type == 'quran' ? 20 : 16.5,
              fontWeight: item.type == 'quran' ? FontWeight.normal : FontWeight.w600,
              height: 1.9,
            ),
          ),
          const SizedBox(height: 8),
          if (item.isQuran)
            Text(
              item.source,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: gold),
            )
          else
            Text(
              [
                if (item.rawi.isNotEmpty) 'الراوي: ${item.rawi}',
                if (item.mohdith.isNotEmpty) 'المحدّث: ${item.mohdith}',
                if (item.book.isNotEmpty) '${item.book}${item.numLabel}',
              ].join(' • '),
              style: TextStyle(fontSize: 11.5, height: 1.45, color: gold, fontWeight: FontWeight.w600),
            ),
          if (!item.isQuran && item.takhrij.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              item.takhrij,
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

extension on VerifiedDuaItem {
  String get numLabel => number.isNotEmpty ? ' ($number)' : '';
}

class _MorningEveningCard extends StatefulWidget {
  final VerifiedMorningEveningItem item;
  const _MorningEveningCard({required this.item});

  @override
  State<_MorningEveningCard> createState() => _MorningEveningCardState();
}

class _MorningEveningCardState extends State<_MorningEveningCard> {
  int _done = 0;

  @override
  Widget build(BuildContext context) {
    final m = widget.item;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final completed = _done >= m.count;

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: completed
              ? AppColors.success.withValues(alpha: 0.7)
              : (isDark ? AppColors.darkBorder : AppColors.border),
          width: completed ? 1.2 : 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  m.periodLabel,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: primary),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() => _done = completed ? 0 : _done + 1);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: completed ? AppColors.success : AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    completed ? 'اكتمل (${m.count})' : 'التكرار: $_done / ${m.count}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: completed ? Colors.white : primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(m.text, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, height: 1.9)),
          if (m.fadl.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'الفضل: ${m.fadl}',
                style: TextStyle(fontSize: 12, height: 1.55, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
              ),
            ),
          ],
          if (m.vocab.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'المعاني: ${m.vocab}',
              style: TextStyle(fontSize: 11.5, height: 1.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
            ),
          ],
          if (m.source.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              m.source,
              style: TextStyle(fontSize: 11, height: 1.4, color: gold, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
