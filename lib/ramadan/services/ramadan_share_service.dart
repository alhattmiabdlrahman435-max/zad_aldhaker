import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class RamadanShareService {
  /// Computes a valid, non-empty share popover anchor within the viewport so
  /// iOS/iPadOS share sheets never fail with missing `sharePositionOrigin`.
  static Rect resolveShareOrigin(BuildContext? context, [Rect? explicitOrigin]) {
    if (explicitOrigin != null && !explicitOrigin.isEmpty) {
      return explicitOrigin;
    }
    if (context != null && context.mounted) {
      final mediaSize = MediaQuery.maybeSizeOf(context);
      final screenRect =
          mediaSize != null ? (Offset.zero & mediaSize) : const Rect.fromLTWH(0, 0, 390, 844);
      final renderObject = context.findRenderObject();
      if (renderObject is RenderBox && renderObject.hasSize && !renderObject.size.isEmpty) {
        final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
        final clipped = rect.intersect(screenRect);
        if (!clipped.isEmpty) {
          return clipped;
        }
      }
      return Rect.fromCenter(center: screenRect.center, width: 1, height: 1);
    }
    return const Rect.fromLTWH(0, 0, 1, 1);
  }

  static Future<void> shareText(
    String text, {
    String? subject,
    BuildContext? context,
    Rect? sharePositionOrigin,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
        sharePositionOrigin: resolveShareOrigin(context, sharePositionOrigin),
      ),
    );
  }

  /// Captures a RepaintBoundary widget to PNG, saves it locally in temporary/documents
  /// directory, and triggers the native system share sheet.
  static Future<String?> captureAndShareWidget(
    GlobalKey boundaryKey, {
    required String fileName,
    String? shareText,
    bool saveToDocuments = false,
    BuildContext? context,
    Rect? sharePositionOrigin,
  }) async {
    final origin = resolveShareOrigin(context, sharePositionOrigin);
    final boundary =
        boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final bytes = byteData.buffer.asUint8List();
    final dir = saveToDocuments
        ? await getApplicationDocumentsDirectory()
        : await getTemporaryDirectory();
    final filePath = p.join(dir.path, '$fileName.png');
    final file = File(filePath);
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        text: shareText,
        sharePositionOrigin: origin,
      ),
    );
    return filePath;
  }

  /// Exports text/JSON content to a local file and opens the system share sheet.
  static Future<String> exportAndShareFile({
    required String content,
    required String fileName,
    String? shareText,
    BuildContext? context,
    Rect? sharePositionOrigin,
  }) async {
    final origin = resolveShareOrigin(context, sharePositionOrigin);
    final dir = await getTemporaryDirectory();
    final filePath = p.join(dir.path, fileName);
    final file = File(filePath);
    await file.writeAsString(content);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        text: shareText,
        sharePositionOrigin: origin,
      ),
    );
    return filePath;
  }
}
