import 'package:flutter/services.dart';

class NahhasPdfInfo {
  const NahhasPdfInfo({
    required this.pageCount,
    required this.aspectRatio,
  });

  final int pageCount;
  final double aspectRatio;
}

/// Thin Flutter wrapper over Android's native `PdfRenderer` (`NahhasPdfBridge`).
class NahhasPdfBridge {
  NahhasPdfBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.zadaldhaker.app/nahhas_pdf');

  static Future<NahhasPdfInfo> open(String path) async {
    final res = await _channel.invokeMapMethod<String, dynamic>(
      'open',
      {'path': path},
    );
    if (res == null) {
      throw StateError('تعذر فتح ملف الكتاب');
    }
    return NahhasPdfInfo(
      pageCount: (res['pageCount'] as num?)?.toInt() ?? 0,
      aspectRatio: (res['aspectRatio'] as num?)?.toDouble() ?? 0.707,
    );
  }

  static Future<Uint8List> renderPage({
    required String path,
    required int pageIndex,
    int widthPx = 1240,
  }) async {
    final bytes = await _channel.invokeMethod<Uint8List>(
      'renderPage',
      {
        'path': path,
        'pageIndex': pageIndex,
        'widthPx': widthPx,
      },
    );
    if (bytes == null || bytes.isEmpty) {
      throw StateError('تعذر عرض الصفحة ${pageIndex + 1}');
    }
    return bytes;
  }

  static Future<void> close() async {
    try {
      await _channel.invokeMethod<bool>('close');
    } catch (_) {}
  }
}
