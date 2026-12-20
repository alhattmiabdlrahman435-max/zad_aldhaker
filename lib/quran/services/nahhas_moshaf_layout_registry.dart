import 'dart:convert';

import 'package:flutter/services.dart';

/// Calibrated visual layout metadata for a Sheikh Ali Al-Nahhas Mushaf image pack.
/// Distinguishes:
/// - `body_only` (16 Mushafs): 15-line Quran page filling `[0, 0, 1, 1]`.
/// - `with_margin` (26 Mushafs): Full page containing ornate frame + margin +
///   Usool tables, with separate odd/even `bodyBox` for exact Multi-rect highlights
///   and Auto-Zoom (matching `com.khair.zad`).
class NahhasMoshafLayout {
  const NahhasMoshafLayout({
    required this.packKey,
    required this.isWithMargin,
    required this.aspectRatio,
    required this.boxOdd,
    required this.boxEven,
  });

  final String packKey;
  final bool isWithMargin;
  final double aspectRatio;
  final Rect boxOdd;
  final Rect boxEven;

  static const NahhasMoshafLayout defaultBodyOnly = NahhasMoshafLayout(
    packKey: 'default',
    isWithMargin: false,
    aspectRatio: 625.0 / 970.0,
    boxOdd: Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
    boxEven: Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
  );

  Rect bodyBoxForPage(int page) => page.isOdd ? boxOdd : boxEven;

  factory NahhasMoshafLayout.fromJson(String key, Map<String, dynamic> j) {
    Rect parseBox(dynamic raw) {
      if (raw is List && raw.length >= 4) {
        return Rect.fromLTWH(
          (raw[0] as num).toDouble(),
          (raw[1] as num).toDouble(),
          (raw[2] as num).toDouble(),
          (raw[3] as num).toDouble(),
        );
      }
      return const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0);
    }

    return NahhasMoshafLayout(
      packKey: key,
      isWithMargin: j['type'] == 'with_margin',
      aspectRatio: (j['ratio'] as num?)?.toDouble() ?? (625.0 / 970.0),
      boxOdd: parseBox(j['box_odd']),
      boxEven: parseBox(j['box_even']),
    );
  }
}

/// Loads `assets/quran/nahhas_moshaf_layouts.json` once and resolves layouts by
/// pack URL stem (e.g. `.../twasot.zip` -> `twasot`). Strictly Section 3.
class NahhasMoshafLayoutRegistry {
  NahhasMoshafLayoutRegistry._();
  static final NahhasMoshafLayoutRegistry instance =
      NahhasMoshafLayoutRegistry._();

  static const String assetPath = 'assets/quran/nahhas_moshaf_layouts.json';

  Map<String, NahhasMoshafLayout>? _layouts;

  Future<void> ensureLoaded() async {
    if (_layouts != null) return;
    try {
      final raw = await rootBundle.loadString(assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final map = <String, NahhasMoshafLayout>{};
      decoded.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          map[k] = NahhasMoshafLayout.fromJson(k, v);
        }
      });
      _layouts = map;
    } catch (_) {
      _layouts = const {};
    }
  }

  /// Extracts pack stem from a GitHub Release URL (e.g. `.../twasot.zip` -> `twasot`).
  static String packKeyFromUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    final last = trimmed.split('/').last.split('?').first;
    return last.toLowerCase().endsWith('.zip')
        ? last.substring(0, last.length - 4)
        : last;
  }

  NahhasMoshafLayout layoutForPackUrl(String url) {
    final key = packKeyFromUrl(url);
    return _layouts?[key] ?? NahhasMoshafLayout.defaultBodyOnly;
  }
}
