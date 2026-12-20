import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_syntax_tree_models.dart';
import '../../services/quran_syntax_tree_store.dart';

/// Interactive visual Syntactic Dependency Tree (شجرة الإعراب التفاعلية) for a
/// Quranic ayah. Tapping any word highlights its Head/Governor (العامل/المتعلق به)
/// and its Dependents (الكلمات المتعلقة بها), renders the Parent -> Selected ->
/// Dependents relation graph, and allows jumping to the Unified Word Card.
class AyahSyntaxTreeView extends StatefulWidget {
  final List<AyahSyntaxTreeNode> nodes;
  final bool isDark;
  final Color primary;
  final ValueChanged<AyahSyntaxTreeNode> onOpenWordCard;

  const AyahSyntaxTreeView({
    super.key,
    required this.nodes,
    required this.isDark,
    required this.primary,
    required this.onOpenWordCard,
  });

  @override
  State<AyahSyntaxTreeView> createState() => _AyahSyntaxTreeViewState();
}

class _AyahSyntaxTreeViewState extends State<AyahSyntaxTreeView> {
  late int _selectedWordPos;

  @override
  void initState() {
    super.initState();
    _selectedWordPos = widget.nodes.isNotEmpty ? widget.nodes.first.wordPos : 1;
  }

  AyahSyntaxTreeNode? _nodeByPos(int pos) {
    for (final n in widget.nodes) {
      if (n.wordPos == pos) return n;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _nodeByPos(_selectedWordPos) ?? widget.nodes.first;
    final headPos = selected.primaryHeadWordPos;
    final headNode = headPos > 0 ? _nodeByPos(headPos) : null;
    final depNodes = selected.dependentWordPositions
        .map(_nodeByPos)
        .whereType<AyahSyntaxTreeNode>()
        .toList(growable: false);

    final headColor = widget.isDark ? AppColors.darkGold : AppColors.accent;
    final depColor = Colors.teal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Legend strip
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            _LegendDot(color: widget.primary, label: 'الكلمة المحددة'),
            _LegendDot(color: headColor, label: 'العامل / المتعلق به'),
            _LegendDot(color: depColor, label: 'كلمات متعلقة بها'),
          ],
        ),
        const SizedBox(height: 10),

        // Interactive RTL Ayah Word Ribbon
        Wrap(
          spacing: 6,
          runSpacing: 8,
          children: widget.nodes.map((node) {
            final isSel = node.wordPos == selected.wordPos;
            final isHead = headNode != null && node.wordPos == headNode.wordPos;
            final isDep = selected.dependentWordPositions.contains(node.wordPos);
            final Color bg;
            final Color border;
            final Color fg;
            if (isSel) {
              bg = widget.primary;
              border = widget.primary;
              fg = Colors.white;
            } else if (isHead) {
              bg = headColor.withValues(alpha: 0.18);
              border = headColor;
              fg = widget.isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
            } else if (isDep) {
              bg = depColor.withValues(alpha: 0.15);
              border = depColor;
              fg = widget.isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
            } else {
              bg = widget.isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.04);
              border = Colors.grey.withValues(alpha: 0.25);
              fg = widget.isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
            }

            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selectedWordPos = node.wordPos),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border, width: isSel || isHead || isDep ? 1.5 : 0.8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      node.wordText,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                    Text(
                      node.syntacticRoleAr,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: isSel ? Colors.white.withValues(alpha: 0.9) : widget.primary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        // 1. Parent / Head Node (العامل / المتعلق به)
        if (selected.primaryEdge != null && !selected.primaryEdge!.isRoot) ...[
          _TreeRelationBox(
            label: 'العامل / المتعلق به (أعلى الشجرة)',
            accent: headColor,
            isDark: widget.isDark,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: headNode == null
                  ? null
                  : () => setState(() => _selectedWordPos = headNode.wordPos),
              child: Row(
                children: [
                  Icon(CupertinoIcons.arrow_up_circle_fill, color: headColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selected.primaryEdge!.displayHeadAr,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (headNode != null)
                    Text(
                      'انتقال ←',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: headColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Center(
            child: Column(
              children: [
                Container(width: 2, height: 10, color: headColor.withValues(alpha: 0.6)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: headColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: headColor.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    selected.primaryEdge!.displayRelationAr,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: headColor,
                    ),
                  ),
                ),
                Container(width: 2, height: 10, color: widget.primary.withValues(alpha: 0.6)),
              ],
            ),
          ),
        ],

        // 2. Selected Word Full Grammatical Analysis Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.primary.withValues(alpha: widget.isDark ? 0.16 : 0.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: widget.primary.withValues(alpha: 0.45), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      selected.wordText,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => widget.onOpenWordCard(selected),
                    icon: const Icon(CupertinoIcons.sparkles, size: 15),
                    label: const Text('بطاقة الكلمة', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _MiniTag(label: 'النوع', value: selected.posAr, color: widget.primary),
                  _MiniTag(label: 'الموقع الإعرابي', value: selected.syntacticRoleAr, color: widget.primary),
                  if (selected.grammaticalCaseAr != null)
                    _MiniTag(label: 'الحالة', value: selected.grammaticalCaseAr!, color: headColor),
                  if (selected.caseSignAr != null)
                    _MiniTag(label: 'العلامة', value: selected.caseSignAr!, color: headColor),
                ],
              ),
              const SizedBox(height: 10),
              for (final edge in selected.edges)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${edge.explanationAr}',
                    style: const TextStyle(fontSize: 13, height: 1.55, fontWeight: FontWeight.w600),
                  ),
                ),
              if (selected.morphSummaryAr.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  selected.morphSummaryAr,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: widget.isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),

        // 3. Dependents (الكلمات المتعلقة بها)
        if (depNodes.isNotEmpty) ...[
          Center(
            child: Container(width: 2, height: 12, color: depColor.withValues(alpha: 0.6)),
          ),
          _TreeRelationBox(
            label: 'الكلمات المتعلقة بها (${depNodes.length})',
            accent: depColor,
            isDark: widget.isDark,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: depNodes.map((dn) {
                return ActionChip(
                  avatar: Icon(CupertinoIcons.arrow_down_circle_fill, size: 15, color: depColor),
                  label: Text(
                    '${dn.wordText} (${dn.syntacticRoleAr})',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => setState(() => _selectedWordPos = dn.wordPos),
                );
              }).toList(),
            ),
          ),
        ],

        const SizedBox(height: 10),
        const Text(
          'المصدر النحوي: ${QuranSyntaxTreeStore.sourceAttribution}',
          style: TextStyle(fontSize: 10.5, color: Colors.grey),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _TreeRelationBox extends StatelessWidget {
  final String label;
  final Color accent;
  final bool isDark;
  final Widget child;
  const _TreeRelationBox({
    required this.label,
    required this.accent,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniTag({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}
