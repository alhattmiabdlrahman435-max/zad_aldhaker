import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../../models/recitation_tracking_snapshot.dart';
import '../../services/quran_voice_recitation_service.dart';

/// Temporary Debug-only live HUD for Recitation Tracking Diagnostics.
/// Completely inactive in release builds and zero-cost when toggled off.
class MushafTrackingDiagnosticsPanel extends StatelessWidget {
  final QuranVoiceRecitationService voice;

  const MushafTrackingDiagnosticsPanel({super.key, required this.voice});

  String _stateLabel(RecitationTrackingSnapshot snap, String rawTilawaState) {
    if (rawTilawaState == 'lost') return 'Lost';
    return switch (snap.trackingState) {
      RecitationTrackingState.acquiring => 'Acquiring',
      RecitationTrackingState.tracking => 'Tracking',
      RecitationTrackingState.ambiguousHold => 'Ambiguous',
      RecitationTrackingState.mistakeHold => 'Mistake Hold',
      RecitationTrackingState.paused => 'Paused',
      RecitationTrackingState.stopped => 'Stopped',
      RecitationTrackingState.error => 'Error',
      RecitationTrackingState.initializing => 'Init',
      RecitationTrackingState.idle => 'Idle',
    };
  }

  Future<void> _exportLog(BuildContext context) async {
    final text = voice.trackingDiagnostics.exportLogText(
      latestLatency: voice.tilawaMetrics.latest,
    );
    await Clipboard.setData(ClipboardData(text: text));
    String savedNote = 'تم نسخ السجل إلى الحافظة';
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/tracking_diagnostics_$ts.log');
      await file.writeAsString(text);
      savedNote = 'تم نسخ السجل وحفظه: ${file.path}';
    } catch (_) {}
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(savedNote, style: const TextStyle(fontSize: 12)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    final diag = voice.trackingDiagnostics;

    return ValueListenableBuilder<bool>(
      valueListenable: diag.enabledNotifier,
      builder: (ctx, enabled, _) {
        if (!enabled) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: Listenable.merge([
            voice.trackingSnapshotNotifier,
            diag.revisionNotifier,
          ]),
          builder: (ctx, _) {
            final snap = voice.trackingSnapshotNotifier.value;
            final lat = voice.tilawaMetrics.latest;
            final stateText = _stateLabel(snap, diag.lastTilawaState);
            final deltaMs = lat == null ? '-' : (lat.interEventDeltaUs / 1000).toStringAsFixed(0);
            final resUs = lat?.resolveUs ?? 0;
            final snapUs = lat?.snapshotUs ?? 0;
            final uiUs = lat?.uiHandlerUs ?? 0;
            final dartUs = lat?.dartHandleUs ?? 0;

            return Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                decoration: BoxDecoration(
                  color: const Color(0xEB101916),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF4CAF50), width: 1),
                ),
                child: DefaultTextStyle(
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    height: 1.35,
                    color: Color(0xFFE6F4EA),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B5E20),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'DIAG: $stateText',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'S${snap.surah}:A${snap.ayah}:W${snap.wordIndex} P${snap.currentPage} | '
                              'conf=${snap.confidence.toStringAsFixed(2)} G${snap.sessionGeneration}#${snap.sequenceId}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          InkWell(
                            onTap: () => _exportLog(ctx),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              child: Icon(Icons.ios_share, size: 15, color: Color(0xFF81C784)),
                            ),
                          ),
                          InkWell(
                            onTap: voice.tilawaMetrics.clear,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              child: Icon(Icons.delete_outline, size: 15, color: Color(0xFFFFCC80)),
                            ),
                          ),
                          InkWell(
                            onTap: () => diag.setEnabled(false),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Icon(Icons.close, size: 15, color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'POS: ${diag.lastPositionSummary}  |  CHK: ${diag.lastCheckerSummary}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'LAT: delta=${deltaMs}ms dart=${dartUs}us (res=${resUs}us snap=${snapUs}us ui=${uiUs}us)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFA5D6A7)),
                      ),
                      Text(
                        'REJ: ${diag.lastRejectionReason}  (${diag.entries.length} events)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFFFAB91)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
