part of 'nahhas_audio_sheet.dart';

extension _NahhasAudioSheetCards on _NahhasAudioSheetBodyState {
  Widget _buildNowPlayingCard(
    NahhasAudioController ctrl,
    Color textColor,
    Color muted,
  ) {
    final ayah = ctrl.activeAyah;
    final label = ayah != null
        ? 'سورة ${QuranSurahMetadata.nameAr(ayah.surah)} • آية ${toArabicIndicDigits(ayah.ayahMadani)}'
        : ctrl.activeFullSurah != null
            ? 'سورة ${QuranSurahMetadata.nameAr(ctrl.activeFullSurah!)}'
            : ctrl.reciter.nameAr;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_NahhasAudioSheetBodyState._emerald, Color(0xFF216954)],
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: ctrl.isLoading
                ? null
                : () => unawaited(ctrl.togglePauseResume()),
            icon: Icon(
              ctrl.isPlaying
                  ? CupertinoIcons.pause_circle_fill
                  : CupertinoIcons.play_circle_fill,
              color: Colors.white,
              size: 30,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  ctrl.reciter.nameAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.2,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'إيقاف',
            onPressed: () => unawaited(ctrl.stop()),
            icon: const Icon(
              CupertinoIcons.stop_circle,
              color: Colors.white,
              size: 24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeCard({
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool active,
    required Color cardBg,
    required Color textColor,
    required Color muted,
    required Color borderColor,
    required VoidCallback? onTap,
  }) {
    const emerald = _NahhasAudioSheetBodyState._emerald;
    return Expanded(
      child: Material(
        color: active ? emerald : cardBg,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: active ? emerald : borderColor,
                width: active ? 1.4 : 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: active ? Colors.white : emerald),
                const SizedBox(height: 5),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : textColor,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: active
                        ? Colors.white.withValues(alpha: 0.85)
                        : muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReciterTile(
    NahhasQaloonReciter r,
    NahhasAudioController ctrl,
    Color cardBg,
    Color textColor,
    Color muted,
    Color borderColor,
  ) {
    const emerald = _NahhasAudioSheetBodyState._emerald;
    final selected = ctrl.reciter.id == r.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? emerald : borderColor,
          width: selected ? 1.5 : 1.0,
        ),
      ),
      child: ListTile(
        key: Key('nahhas_reciter_${r.id}'),
        dense: true,
        title: Row(
          children: [
            Expanded(
              child: Text(
                r.nameAr,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: (r.isAyahByAyah ? emerald : muted).withValues(
                  alpha: 0.12,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                r.isAyahByAyah ? 'تتبع الآيات' : 'سورة كاملة',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: r.isAyahByAyah ? emerald : muted,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(
          r.subtitleAr,
          style: TextStyle(fontSize: 11, color: muted),
        ),
        trailing: selected
            ? const Icon(
                CupertinoIcons.checkmark_circle_fill,
                color: emerald,
                size: 20,
              )
            : null,
        onTap: () async {
          await ctrl.selectReciter(r);
          await _refreshSize();
        },
      ),
    );
  }

  Widget _buildDownloadCard(
    NahhasAudioController ctrl,
    String mb,
    Color cardBg,
    Color muted,
    Color borderColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borderColor),
      ),
      child: ctrl.isDownloading
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  value: ctrl.downloadProgress > 0
                      ? ctrl.downloadProgress
                      : null,
                  borderRadius: BorderRadius.circular(6),
                  minHeight: 7,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ctrl.downloadStatus,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                    TextButton(
                      onPressed: ctrl.cancelDownload,
                      child: const Text('إلغاء'),
                    ),
                  ],
                ),
              ],
            )
          : Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('nahhas_dl_page_btn'),
                        onPressed: () async {
                          await ctrl.downloadPage(
                            pageNumber: widget.currentPage,
                            rects: widget.ayahRects,
                            fallbackSurah: widget.currentSurah,
                          );
                          await _refreshSize();
                        },
                        icon: const Icon(
                          CupertinoIcons.arrow_down_doc,
                          size: 16,
                        ),
                        label: const Text(
                          'تحميل الصفحة',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('nahhas_dl_surah_btn'),
                        onPressed: () async {
                          await ctrl.downloadSurah(
                            surah: widget.currentSurah,
                            rects: widget.ayahRects,
                          );
                          await _refreshSize();
                        },
                        icon: const Icon(
                          CupertinoIcons.cloud_download,
                          size: 16,
                        ),
                        label: const Text(
                          'تحميل السورة',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_cachedBytes > 0)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('nahhas_del_audio_btn'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFDC0000),
                      ),
                      onPressed: () async {
                        await ctrl.deleteReciterDownloads(ctrl.reciter.id);
                        await _refreshSize();
                      },
                      icon: const Icon(CupertinoIcons.trash, size: 15),
                      label: Text('حذف تنزيلات القارئ ($mb م.ب)'),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _sectionTitle(String title, IconData icon, Color accent, Color fg) {
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
