import 'package:flutter/material.dart';

import '../../models/quran_nahhas_mushaf_models.dart';
import '../../services/qiraat_usool_highlighter.dart';

/// Interactive 4-pill color legend matching Sheikh Ali Al-Nahhas's Mushaf header.
/// Tapping any capsule dynamically shows/hides that color category in the page.
class DigitalQiraatLegendBar extends StatelessWidget {
  const DigitalQiraatLegendBar({
    super.key,
    required this.categories,
    required this.enabledCategories,
    required this.onToggleCategory,
  });

  final List<QiraatUsoolCategory> categories;
  final Set<QiraatUsoolCategory> enabledCategories;
  final ValueChanged<QiraatUsoolCategory> onToggleCategory;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < categories.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            flex: categories[i] == QiraatUsoolCategory.ghunnaLamRa ? 13 : 9,
            child: _buildPill(categories[i]),
          ),
        ],
      ],
    );
  }

  String _compactLabel(QiraatUsoolCategory cat) {
    switch (cat) {
      case QiraatUsoolCategory.diff:
        return 'الحرف المختلف';
      case QiraatUsoolCategory.meemJam:
        return 'ميم الجمع';
      case QiraatUsoolCategory.ghunnaLamRa:
        return 'الغنة في اللام والراء';
      case QiraatUsoolCategory.tayyibaMadd:
        return 'مد التعظيم';
    }
  }

  Widget _buildPill(QiraatUsoolCategory cat) {
    final enabled = enabledCategories.contains(cat);
    return InkWell(
      key: Key('digital_legend_pill_${cat.name}'),
      borderRadius: BorderRadius.circular(6),
      onTap: () => onToggleCategory(cat),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: enabled ? 1.0 : 0.35,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cat.pillColor,
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _compactLabel(cat),
              maxLines: 1,
              style: TextStyle(
                color: Colors.white,
                fontSize: 9.8,
                fontWeight: FontWeight.w700,
                decoration:
                    enabled ? TextDecoration.none : TextDecoration.lineThrough,
                decorationColor: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Footnotes section rendered below the 2-column Surah tables on digital pages.
class DigitalQiraatFootnotesBox extends StatelessWidget {
  const DigitalQiraatFootnotesBox({
    super.key,
    required this.pageNumber,
    required this.footnotes,
    required this.fontFamily,
    required this.lineColor,
    required this.inkColor,
    required this.diffColor,
    required this.tayyibaColor,
    required this.onTapFootnote,
  });

  final int pageNumber;
  final List<NahhasMarginNote> footnotes;
  final String fontFamily;
  final Color lineColor;
  final Color inkColor;
  final Color diffColor;
  final Color tayyibaColor;
  final ValueChanged<NahhasMarginNote> onTapFootnote;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('digital_footnotes_$pageNumber'),
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: lineColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final fn in footnotes)
            InkWell(
              onTap: () => onTapFootnote(fn),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: RichText(
                  textDirection: TextDirection.rtl,
                  text: TextSpan(
                    style: TextStyle(fontSize: 12, height: 1.6, color: inkColor),
                    children: [
                      if (fn.word != null && fn.word!.isNotEmpty)
                        TextSpan(
                          text: '﴿ ${fn.word} ﴾ ',
                          style: TextStyle(
                            fontFamily: fontFamily,
                            fontSize: 15,
                            color: diffColor,
                          ),
                        ),
                      TextSpan(text: fn.noteText),
                      if (fn.tayyibaText != null && fn.tayyibaText!.isNotEmpty)
                        TextSpan(
                          text: ' (${fn.tayyibaText})',
                          style: TextStyle(
                            color: tayyibaColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
