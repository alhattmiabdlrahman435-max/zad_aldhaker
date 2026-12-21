import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_device_compass/flutter_device_compass.dart';
import 'package:geolocator/geolocator.dart';

enum QiblaSensorStatus {
  checking,
  active,
  unavailable,
  error,
}

class QiblaGpsResult {
  final bool success;
  final String message;
  final double? latitude;
  final double? longitude;
  final double? timezoneOffset;

  const QiblaGpsResult({
    required this.success,
    required this.message,
    this.latitude,
    this.longitude,
    this.timezoneOffset,
  });
}

/// Service encapsulating hardware compass streams, circular vector smoothing,
/// True-North geomagnetic declination compensation, and optional GPS lookup.
class QiblaCompassService {
  static const MethodChannel _androidCompassMethods =
      MethodChannel('com.zadaldhaker.app/compass_methods');
  static const EventChannel _androidCompassEvents =
      EventChannel('com.zadaldhaker.app/compass');

  static bool _iosPermissionChecked = false;

  /// Returns signed shortest angle difference from [currentDeg] to [targetDeg]
  /// in the range (-180, 180].
  ///
  /// Positive means rotate clockwise (to the right);
  /// Negative means rotate counter-clockwise (to the left).
  static double shortestAngleDelta(double targetDeg, double currentDeg) {
    final diff = (targetDeg - currentDeg + 540.0) % 360.0 - 180.0;
    return diff == -180.0 ? 180.0 : diff;
  }

  /// Unwraps [nextHeadingDeg] (`0..360`) relative to [previousUnwrappedDeg]
  /// so animations never jump 359° across the 0°/360° boundary.
  static double smoothCompassAngle(
    double? previousUnwrappedDeg,
    double nextHeadingDeg,
  ) {
    final normalized = ((nextHeadingDeg % 360.0) + 360.0) % 360.0;
    if (previousUnwrappedDeg == null) return normalized;
    final prevMod = ((previousUnwrappedDeg % 360.0) + 360.0) % 360.0;
    final delta = shortestAngleDelta(normalized, prevMod);
    return previousUnwrappedDeg + delta;
  }

  /// Applies a circular exponential moving average over unit vector components
  /// (`sin`, `cos`) so noisy magnetometer samples smooth cleanly without 0°/360° jumps.
  static ({double sinVal, double cosVal, double headingDeg}) smoothCircularHeading({
    required double? prevSin,
    required double? prevCos,
    required double rawHeadingDeg,
    double alpha = 0.25,
  }) {
    final rad = rawHeadingDeg * math.pi / 180.0;
    final s = math.sin(rad);
    final c = math.cos(rad);
    final nextSin = prevSin == null ? s : (prevSin * (1.0 - alpha) + s * alpha);
    final nextCos = prevCos == null ? c : (prevCos * (1.0 - alpha) + c * alpha);
    final angleRad = math.atan2(nextSin, nextCos);
    final deg = ((angleRad * 180.0 / math.pi) + 360.0) % 360.0;
    return (sinVal: nextSin, cosVal: nextCos, headingDeg: deg);
  }

  /// Returns an Arabic cardinal/intercardinal label for [bearingDeg] (0..360).
  static String cardinalDirectionAr(double bearingDeg) {
    final normalized = ((bearingDeg % 360.0) + 360.0) % 360.0;
    const labels = [
      'الشمال',
      'الشمال الشرقي',
      'الشرق',
      'الجنوب الشرقي',
      'الجنوب',
      'الجنوب الغربي',
      'الغرب',
      'الشمال الغربي',
    ];
    final idx = ((normalized + 22.5) ~/ 45) % 8;
    return labels[idx];
  }

  /// Gently ensures Location When-In-Use permission on iOS so `CLHeading.trueHeading`
  /// uses Apple's geomagnetic True-North correction whenever the user permits it.
  static Future<void> ensureIosTrueHeadingPermissionIfPromptable() async {
    if (kIsWeb || _iosPermissionChecked) return;
    _iosPermissionChecked = true;
    try {
      if (!Platform.isIOS) return;
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {}
  }

  /// Safely checks whether the current device exposes heading/compass sensors.
  static Future<bool> hasCompassSensor() async {
    if (kIsWeb) return false;
    if (Platform.isAndroid) {
      try {
        final supported =
            await _androidCompassMethods.invokeMethod<bool>('hasSensors');
        if (supported != null) return supported;
      } on MissingPluginException {
        // Fallback to flutter_device_compass below
      } on PlatformException {
        // Fallback below
      } catch (_) {}
    }

    try {
      final supported = await FlutterCompass.hasSensors;
      return supported ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Returns the live True-North heading stream for [latitude], [longitude],
  /// or `null` when unavailable.
  static Stream<CompassEvent>? compassEvents({
    CompassUpdateOptions options = CompassUpdateOptions.balanced,
    double? latitude,
    double? longitude,
    bool preferPluginFallback = false,
  }) {
    if (kIsWeb) return null;

    if (Platform.isAndroid && !preferPluginFallback) {
      try {
        final args = (latitude != null && longitude != null)
            ? <String, dynamic>{'lat': latitude, 'lng': longitude}
            : null;
        return _androidCompassEvents.receiveBroadcastStream(args).map((data) {
          return CompassEvent.fromList(data as List<dynamic>?);
        });
      } on MissingPluginException {
        // Fallback to flutter_device_compass below
      } on PlatformException {
        // Fallback below
      } catch (_) {}
    }

    try {
      return FlutterCompass.eventsFor(options);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Requests location permission if needed and detects the user's current GPS coordinates.
  static Future<QiblaGpsResult> detectCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const QiblaGpsResult(
          success: false,
          message:
              'خدمة الموقع (GPS) مغلقة في الجهاز. يرجى تفعيلها أو اختيار المدينة يدوياً.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const QiblaGpsResult(
          success: false,
          message:
              'تم رفض إذن الموقع. يمكنك منح الإذن أو اختيار المدينة من القائمة.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const QiblaGpsResult(
          success: false,
          message:
              'إذن الموقع مرفوض بشكل دائم من إعدادات النظام. يمكنك اختيار المدينة يدوياً.',
        );
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } on TimeoutException {
        pos = await Geolocator.getLastKnownPosition();
        if (pos == null) rethrow;
      }

      final tzOffset = DateTime.now().timeZoneOffset.inMinutes / 60.0;
      return QiblaGpsResult(
        success: true,
        message: 'تم تحديث إحداثيات موقعك بنجاح',
        latitude: pos.latitude,
        longitude: pos.longitude,
        timezoneOffset: tzOffset,
      );
    } on TimeoutException {
      return const QiblaGpsResult(
        success: false,
        message:
            'استغرق تحديد الموقع وقتاً طويلاً. تأكد من فتح الـ GPS أو اختر مدينتك.',
      );
    } on MissingPluginException {
      return const QiblaGpsResult(
        success: false,
        message: 'خدمة تحديد الموقع غير مدعومة على هذه المنصة.',
      );
    } catch (_) {
      return const QiblaGpsResult(
        success: false,
        message: 'تعذر قراءة الموقع الحالي. يرجى اختيار مدينتك يدوياً.',
      );
    }
  }
}
