import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_qiraat_models.dart';
import '../../models/quran_rawi_audio_catalog.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_audio_word_player.dart';
import '../../services/quran_hifz_analytics_store.dart';
import '../../services/quran_qiraat_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Opens a verified partial review & authentic audio session for any of the 12
/// Rawis that do not yet have a proofread full-Quran digital Mushaf text.
/// Persists SRS progress & session position under `riwayahId = 100 + rawi.id`.
Future<void> showMushafRawiPartialReviewSheet(
  BuildContext context, {
  required QiraatRawiMeta rawi,
}) async {
  unawaited(QuranQiraatStore.instance.ensureLoaded());
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _MushafRawiPartialReviewBody(rawi: rawi),
  );
}

class _MushafRawiPartialReviewBody extends StatefulWidget {
  final QiraatRawiMeta rawi;
  const _MushafRawiPartialReviewBody({required this.rawi});

  @override
  State<_MushafRawiPartialReviewBody> createState() =>
      _MushafRawiPartialReviewBodyState();
}

class _MushafRawiPartialReviewBodyState
    extends State<_MushafRawiPartialReviewBody> {
  final _qiraatStore = QuranQiraatStore.instance;
  AudioPlayer? _player;
  int _selectedSurah = 1;
  int _spotIndex = 0;
  bool _hideReading = true;
  int _peekWordCount = 0;
  bool _isPlaying = false;
  String? _audioError;
  int _masteredInSession = 0;
  int _needsWorkInSession = 0;

  int get _scopedRiwayahId => 100 + widget.rawi.id;
  String get _prefKey => 'rawi_partial_review_pos_${widget.rawi.id}';

  @override
  void initState() {
    super.initState();
    unawaited(_restorePosition());
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _restorePosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw == null) return;
      final parts = raw.split(':');
      if (parts.length == 2 && mounted) {
        setState(() {
          _selectedSurah = (int.tryParse(parts[0]) ?? 1).clamp(1, 114);
          _spotIndex = (int.tryParse(parts[1]) ?? 0).clamp(0, 999);
        });
      }
    } catch (_) {}
  }

  Future<void> _savePosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, '$_selectedSurah:$_spotIndex');
    } catch (_) {}
  }

  List<QiraatWordSpot> _spotsForCurrentSurah() {
    final out = <QiraatWordSpot>[];
    for (int ayah = 1; ayah <= 286; ayah++) {
      final list = _qiraatStore.getAyahSpots(
        _selectedSurah,
        ayah,
        rawiId: widget.rawi.id,
      );
      if (list.isNotEmpty) out.addAll(list);
    }
    return out;
  }

  Future<void> _playUrl(String url) async {
    if (_isPlaying) {
      await _player?.stop();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }
    setState(() {
      _isPlaying = true;
      _audioError = null;
    });
    try {
      _player ??= AudioPlayer();
      await _player!.setAudioContext(
        QuranWordAudioPlayer.buildPlaybackAudioContext(),
      );
      _player!.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _isPlaying = false);
      });
      await _player!.play(UrlSource(url));
    } catch (_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _audioError = 'تعذر تشغيل التسجيل الصوتي للراوي — تحقق من الإنترنت.';
        });
      }
    }
  }

  Future<void> _recordOutcome(QiraatWordSpot spot, {required bool mastered}) async {
    await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
      cardType: 'ayah',
      pageNumber: 1,
      surah: spot.surah,
      ayah: spot.ayah,
      accuracyPct: mastered ? 96 : 55,
      mistakesCount: mastered ? 0 : 1,
      riwayahId: _scopedRiwayahId,
    );
    if (!mounted) return;
    setState(() {
      if (mastered) {
        _masteredInSession++;
      } else {
        _needsWorkInSession++;
      }
      _hideReading = true;
      _peekWordCount = 0;
      _spotIndex++;
    });
    unawaited(_savePosition());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1F2B26) : Colors.white;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final surahAudio = rawiSurahAudioById(widget.rawi.id);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: _qiraatStore,
        builder: (ctx, _) {
          final spots = _qiraatStore.isInstalled
              ? _spotsForCurrentSurah()
              : const <QiraatWordSpot>[];
          final safeIdx =
              spots.isEmpty ? 0 : _spotIndex.clamp(0, spots.length - 1);
          final current = spots.isEmpty ? null : spots[safeIdx];
          final variantText = current == null
              ? ''
              : current.variants.map((v) => v.readingText).join(' / ');
          final variantWords = variantText
              .trim()
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .toList(growable: false);
          final rawiAyahUrl = current?.variants
              .map((v) => v.audioUrlsByRawi[widget.rawi.id])
              .whereType<String>()
              .firstOrNull;

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.88,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.background,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'المراجعة الجزئية الموثقة — ${widget.rawi.nameAr}',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'مواضع الخلاف الموثقة + سجل SRS مستقل (ليست مراجعة للمصحف كاملاً)',
                                style: TextStyle(fontSize: 11, color: secondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(CupertinoIcons.xmark_circle_fill),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (surahAudio != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'تلاوة: ${surahAudio.reciterNameAr} (${toArabicIndicDigits(surahAudio.availableSurahsCount)} سورة)',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: () => unawaited(_playUrl(surahAudio.surahUrl(_selectedSurah))),
                              icon: Icon(_isPlaying ? CupertinoIcons.stop_fill : CupertinoIcons.play_fill, size: 14),
                              label: Text(_isPlaying ? 'إيقاف' : 'استماع', style: const TextStyle(fontSize: 11)),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text(
                          'السورة:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: _selectedSurah,
                            items: [
                              for (int s = 1; s <= 114; s++)
                                DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    '${toArabicIndicDigits(s)}. ${QuranSurahMetadata.nameAr(s)}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                _selectedSurah = v;
                                _spotIndex = 0;
                                _hideReading = true;
                                _peekWordCount = 0;
                              });
                              unawaited(_savePosition());
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!_qiraatStore.isInstalled)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'يلزم تنزيل حزمة مواضع الخلاف (القراءات العشر) للعمل دون إنترنت.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5),
                            ),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: () =>
                                  unawaited(_qiraatStore.downloadAndInstall()),
                              icon: const Icon(CupertinoIcons.cloud_download),
                              label: const Text('تنزيل حزمة القراءات العشر'),
                            ),
                          ],
                        ),
                      )
                    else if (current == null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'لا توجد مواضع خلاف مسجلة لرواية ${widget.rawi.nameAr} في سورة ${QuranSurahMetadata.nameAr(_selectedSurah)} — اختر سورة أخرى.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, color: secondary),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'آية ${toArabicIndicDigits(current.ayah)} • موضع ${toArabicIndicDigits(safeIdx + 1)} / ${toArabicIndicDigits(spots.length)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: secondary,
                                  ),
                                ),
                                Text(
                                  'إتقان: ${toArabicIndicDigits(_masteredInSession)} • مراجعة: ${toArabicIndicDigits(_needsWorkInSession)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'موضع الآية: «${current.ayahWord}»',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _hideReading
                                    ? (_peekWordCount > 0
                                        ? '${variantWords.take(_peekWordCount).join(' ')} ...'
                                        : 'الوجه مخفي للاختبار — اضغط «كشف كلمة» أو «كشف الوجه»')
                                    : variantText,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_audioError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  _audioError!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                if (_hideReading && variantWords.isNotEmpty)
                                  OutlinedButton(
                                    onPressed: () => setState(() {
                                      _peekWordCount = (_peekWordCount + 1)
                                          .clamp(1, variantWords.length);
                                    }),
                                    child: const Text('كشف كلمة'),
                                  ),
                                OutlinedButton(
                                  onPressed: () => setState(
                                    () => _hideReading = !_hideReading,
                                  ),
                                  child: Text(
                                    _hideReading ? 'كشف الوجه' : 'إخفاء الوجه',
                                  ),
                                ),
                                if (rawiAyahUrl != null)
                                  FilledButton.tonalIcon(
                                    onPressed: () =>
                                        unawaited(_playUrl(rawiAyahUrl)),
                                    icon: Icon(
                                      _isPlaying
                                          ? CupertinoIcons.stop_fill
                                          : CupertinoIcons.volume_up,
                                      size: 15,
                                    ),
                                    label: const Text('صوت الآية'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => unawaited(
                                      _recordOutcome(current, mastered: false),
                                    ),
                                    child: const Text('أحتاج مراجعة'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => unawaited(
                                      _recordOutcome(current, mastered: true),
                                    ),
                                    child: const Text('أتقنت الموضع'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
