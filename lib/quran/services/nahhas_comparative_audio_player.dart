import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/quran_nahhas_page_models.dart';
import 'nahhas_audio_controller.dart';
import 'nahhas_audio_downloader.dart';
import 'nahhas_media_session_bridge.dart';
import 'nahhas_qiraat_decoder.dart';

enum NahhasComparativeFilter { all, seven, three, differing, ayahOnly }

/// One of the 20 rawis with its verified reciters and diff-vs-Hafs status.
class NahhasComparativeRawiItem {
  const NahhasComparativeRawiItem({
    required this.rawiIndex,
    required this.rawiName,
    required this.differsFromHafs,
    required this.diffSummary,
    required this.reciters,
    required this.selectedReciter,
  });

  final int rawiIndex;
  final String rawiName;
  final bool differsFromHafs;
  final String? diffSummary;
  final List<NahhasQaloonReciter> reciters;
  final NahhasQaloonReciter? selectedReciter;

  bool get isSevenQiraat => rawiIndex >= 0 && rawiIndex <= 13;
  bool get isThreeComplement => rawiIndex >= 14 && rawiIndex <= 19;
  bool get hasAyahByAyah => selectedReciter?.isAyahByAyah ?? false;
}

/// Dedicated player for `[1.3]` 20-Riwayah Comparative Ayah Audio.
/// Integrates with `[1.1]` `NahhasMediaSessionBridge` for background playback.
class NahhasComparativeAudioPlayer extends ChangeNotifier {
  NahhasComparativeAudioPlayer();

  static const List<String> _fallbackRawiNames = [
    'حفص عن عاصم',
    'قالون عن نافع',
    'ورش عن نافع',
    'البزي عن ابن كثير',
    'قنبل عن ابن كثير',
    'الدوري عن أبي عمرو',
    'السوسي عن أبي عمرو',
    'هشام عن ابن عامر',
    'ابن ذكوان عن ابن عامر',
    'شعبة عن عاصم',
    'خلف عن حمزة',
    'خلاد عن حمزة',
    'أبو الحارث عن الكسائي',
    'الدوري عن الكسائي',
    'ابن وردان عن أبي جعفر',
    'ابن جماز عن أبي جعفر',
    'رويس عن يعقوب',
    'روح عن يعقوب',
    'إسحاق الوراق عن خلف',
    'إدريس الحداد عن خلف',
  ];

  final Map<int, String> _selectedReciterByRawi = {};
  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;
  StreamSubscription<PlayerState>? _stateSub;

  List<NahhasComparativeRawiItem> _seqQueue = const [];
  int _seqIndex = -1;
  NahhasAyahObject? _activeAyah;
  int? _playingRawiIndex;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isSequential = false;
  String? _error;

  int? get playingRawiIndex => _playingRawiIndex;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get isSequential => _isSequential;
  String? get error => _error;

  List<NahhasComparativeRawiItem> buildItems(int surah, int ayahKufi) {
    final decoder = NahhasQiraatDecoder.instance;
    final names = decoder.rawiNames.length >= 20
        ? decoder.rawiNames
        : _fallbackRawiNames;
    final diffsMap = decoder.rawiDiffsVsHafs(surah, ayahKufi);

    final out = <NahhasComparativeRawiItem>[];
    for (var i = 0; i < 20; i++) {
      final recs = NahhasQaloonReciter.forRawiIndices([i]);
      recs.sort((a, b) => (b.isAyahByAyah ? 1 : 0) - (a.isAyahByAyah ? 1 : 0));
      final chosenId = _selectedReciterByRawi[i];
      NahhasQaloonReciter? chosen;
      if (recs.isNotEmpty) {
        chosen = chosenId != null && recs.any((r) => r.id == chosenId)
            ? recs.firstWhere((r) => r.id == chosenId)
            : recs.first;
      }
      out.add(
        NahhasComparativeRawiItem(
          rawiIndex: i,
          rawiName: names[i],
          differsFromHafs: diffsMap.containsKey(i),
          diffSummary: diffsMap[i],
          reciters: recs,
          selectedReciter: chosen,
        ),
      );
    }
    return out;
  }

  List<NahhasComparativeRawiItem> filterItems(
    List<NahhasComparativeRawiItem> all,
    NahhasComparativeFilter filter,
  ) {
    return switch (filter) {
      NahhasComparativeFilter.all => all,
      NahhasComparativeFilter.seven =>
        all.where((e) => e.isSevenQiraat).toList(),
      NahhasComparativeFilter.three =>
        all.where((e) => e.isThreeComplement).toList(),
      NahhasComparativeFilter.differing =>
        all.where((e) => e.differsFromHafs).toList(),
      NahhasComparativeFilter.ayahOnly =>
        all.where((e) => e.hasAyahByAyah).toList(),
    };
  }

  void selectReciterForRawi(int rawiIndex, NahhasQaloonReciter reciter) {
    _selectedReciterByRawi[rawiIndex] = reciter.id;
    notifyListeners();
  }

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer();
    unawaited(p.setReleaseMode(ReleaseMode.stop));
    unawaited(
      p.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            stayAwake: true,
            audioFocus: AndroidAudioFocus.gain,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
          ),
        ),
      ),
    );
    _stateSub = p.onPlayerStateChanged.listen((st) {
      final playing = st == PlayerState.playing;
      if (_isPlaying != playing) {
        _isPlaying = playing;
        notifyListeners();
      }
    });
    _completeSub = p.onPlayerComplete.listen((_) => unawaited(_onComplete()));
    _player = p;
    return p;
  }

  Future<void> playSingle(
    NahhasComparativeRawiItem item,
    NahhasAyahObject ayah,
  ) async {
    _isSequential = false;
    _seqQueue = const [];
    _seqIndex = -1;
    _activeAyah = ayah;
    await _playItem(item, ayah);
  }

  /// Plays ONLY the ayah-by-ayah items in [filtered] sequentially.
  Future<void> playAllAyahSequential(
    List<NahhasComparativeRawiItem> filtered,
    NahhasAyahObject ayah,
  ) async {
    final ayahItems = filtered
        .where((e) => e.hasAyahByAyah)
        .toList(growable: false);
    if (ayahItems.isEmpty) return;
    _isSequential = true;
    _seqQueue = ayahItems;
    _seqIndex = 0;
    _activeAyah = ayah;
    await _playItem(_seqQueue[0], ayah);
  }

  Future<void> _playItem(
    NahhasComparativeRawiItem item,
    NahhasAyahObject ayah,
  ) async {
    final rec = item.selectedReciter;
    if (rec == null) return;
    await NahhasAudioController.instance.stop();
    _playingRawiIndex = item.rawiIndex;
    _isLoading = true;
    _error = null;
    notifyListeners();

    NahhasMediaSessionBridge.instance.attach(
      onPlay: () => unawaited(_player?.resume()),
      onPause: () => unawaited(_player?.pause()),
      onNext: () => unawaited(_skipSeq(1)),
      onPrevious: () => unawaited(_skipSeq(-1)),
      onStop: () => unawaited(stop()),
    );

    try {
      final p = _ensurePlayer();
      await p.stop();
      if (rec.isAyahByAyah) {
        final mapped = rec.ayahNumberFor(ayah);
        final local = await NahhasAudioDownloader.localAyahFile(
          rec.id,
          ayah.surah,
          mapped,
        );
        if (local.existsSync() && local.lengthSync() > 500) {
          await p.play(DeviceFileSource(local.path));
        } else {
          await p.play(UrlSource(rec.urlForAyah(ayah.surah, mapped)));
        }
      } else {
        final local = await NahhasAudioDownloader.localSurahFile(
          rec.id,
          ayah.surah,
        );
        if (local.existsSync() && local.lengthSync() > 1000) {
          await p.play(DeviceFileSource(local.path));
        } else {
          await p.play(UrlSource(rec.urlForSurah(ayah.surah)));
        }
      }
      _isLoading = false;
      _isPlaying = true;
      unawaited(
        NahhasMediaSessionBridge.instance.update(
          surah: ayah.surah,
          ayah: rec.isAyahByAyah ? ayah.ayahMadani : null,
          reciterName: '${item.rawiName} • ${rec.nameAr}',
          playing: true,
          canSkip: _isSequential && _seqQueue.length > 1,
          extraBadge: rec.isAyahByAyah ? 'مقارنة' : 'سورة كاملة',
        ),
      );
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _isPlaying = false;
      _error = 'تعذّر التشغيل (${item.rawiName}): $e';
      notifyListeners();
    }
  }

  Future<void> _onComplete() async {
    if (_isSequential &&
        _activeAyah != null &&
        _seqIndex + 1 < _seqQueue.length) {
      _seqIndex++;
      await _playItem(_seqQueue[_seqIndex], _activeAyah!);
      return;
    }
    _isPlaying = false;
    _isSequential = false;
    unawaited(NahhasMediaSessionBridge.instance.stop());
    notifyListeners();
  }

  Future<void> _skipSeq(int delta) async {
    if (!_isSequential || _activeAyah == null) return;
    final next = _seqIndex + delta;
    if (next >= 0 && next < _seqQueue.length) {
      _seqIndex = next;
      await _playItem(_seqQueue[_seqIndex], _activeAyah!);
    }
  }

  bool _disposed = false;

  Future<void> stop({bool notify = true}) async {
    try {
      await _player?.stop();
    } catch (_) {}
    _isPlaying = false;
    _isLoading = false;
    _isSequential = false;
    _playingRawiIndex = null;
    _seqQueue = const [];
    _seqIndex = -1;
    unawaited(NahhasMediaSessionBridge.instance.stop());
    if (notify && !_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop(notify: false));
    _completeSub?.cancel();
    _stateSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
