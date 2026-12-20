import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'quran_recitation_matcher.dart';

/// Builds 1-to-1 aligned readable & normalized word lists for a Riwayah ayah,
/// attaching standalone Quranic waqf/sajda/hizb marks to the adjacent readable
/// word so `cursorWordIndex` never drifts from `activeAyahWords`.
class RiwayahAyahWordAligner {
  static ({List<String> readable, List<String> normalized}) align(String text) {
    final raw = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final readable = <String>[];
    final normalized = <String>[];
    String pendingPrefix = '';
    for (final token in raw) {
      final normParts = QuranRecitationMatcher.tokenize(token);
      if (normParts.isEmpty) {
        if (readable.isNotEmpty) {
          readable[readable.length - 1] = '${readable.last} $token';
        } else {
          pendingPrefix = pendingPrefix.isEmpty ? token : '$pendingPrefix $token';
        }
        continue;
      }
      final display = pendingPrefix.isEmpty ? token : '$pendingPrefix $token';
      pendingPrefix = '';
      readable.add(display);
      normalized.add(normParts.join());
    }
    return (
      readable: List.unmodifiable(readable),
      normalized: List.unmodifiable(normalized),
    );
  }
}

/// Outcome classification for Riwayah-aware recitation evaluation so that
/// valid Riwayah variants and uncertain STT frames are NEVER falsely recorded
/// as mistakes.
enum RiwayahEvalStatus { matched, skipped, repeated, uncertain, genuineMistake }

class RiwayahEvalFeedback {
  final RiwayahEvalStatus status;
  final int surah;
  final int ayah;
  final String expectedText;
  final String spokenText;
  final String messageAr;

  const RiwayahEvalFeedback({
    required this.status,
    required this.surah,
    required this.ayah,
    required this.expectedText,
    required this.spokenText,
    required this.messageAr,
  });
}

/// Persists and restores a Riwayah Tasmee session checkpoint across restarts.
class RiwayahTasmeeCheckpoint {
  final int page;
  final int ayahIdx;
  final int wordIdx;
  final bool hideAyahs;
  final int mistakes;
  final int skipped;
  final int repeated;
  final List<String> revealed;

  const RiwayahTasmeeCheckpoint({
    required this.page,
    required this.ayahIdx,
    required this.wordIdx,
    required this.hideAyahs,
    required this.mistakes,
    required this.skipped,
    required this.repeated,
    required this.revealed,
  });

  static String _key(int mushafId) => 'riwayah_tasmee_ckpt_$mushafId';
  static int _writeSeq = 0;

  static Future<void> save(int mushafId, RiwayahTasmeeCheckpoint ckpt) async {
    final seq = ++_writeSeq;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (seq != _writeSeq) return;
      await prefs.setString(
        _key(mushafId),
        jsonEncode({
          'page': ckpt.page,
          'ayahIdx': ckpt.ayahIdx,
          'wordIdx': ckpt.wordIdx,
          'hideAyahs': ckpt.hideAyahs,
          'mistakes': ckpt.mistakes,
          'skipped': ckpt.skipped,
          'repeated': ckpt.repeated,
          'revealed': ckpt.revealed,
        }),
      );
    } catch (_) {}
  }

  static Future<RiwayahTasmeeCheckpoint?> load(int mushafId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(mushafId));
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return RiwayahTasmeeCheckpoint(
        page: (map['page'] as num?)?.toInt() ?? 1,
        ayahIdx: (map['ayahIdx'] as num?)?.toInt() ?? 0,
        wordIdx: (map['wordIdx'] as num?)?.toInt() ?? 0,
        hideAyahs: map['hideAyahs'] as bool? ?? true,
        mistakes: (map['mistakes'] as num?)?.toInt() ?? 0,
        skipped: (map['skipped'] as num?)?.toInt() ?? 0,
        repeated: (map['repeated'] as num?)?.toInt() ?? 0,
        revealed: (map['revealed'] as List?)?.cast<String>() ?? const [],
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear(int mushafId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(mushafId));
    } catch (_) {}
  }
}
