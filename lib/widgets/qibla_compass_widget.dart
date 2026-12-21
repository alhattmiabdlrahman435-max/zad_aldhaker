import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_device_compass/flutter_device_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../services/qibla_compass_service.dart';
import '../theme/app_colors.dart';

/// Interactive Sana'a-heritage live Qibla compass driven by device magnetometer sensors,
/// with graceful fallback to a static geographic-north dial when sensors are unavailable.
class LiveQiblaCompassWidget extends StatefulWidget {
  final double latitude;
  final double longitude;
  final String locationLabel;
  final bool hapticsEnabled;
  final Stream<CompassEvent>? compassStreamOverride;
  final Future<bool> Function()? hasSensorsOverride;

  const LiveQiblaCompassWidget({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.locationLabel,
    this.hapticsEnabled = true,
    this.compassStreamOverride,
    this.hasSensorsOverride,
  });

  @override
  State<LiveQiblaCompassWidget> createState() => _LiveQiblaCompassWidgetState();
}

class _LiveQiblaCompassWidgetState extends State<LiveQiblaCompassWidget> {
  QiblaSensorStatus _status = QiblaSensorStatus.checking;
  StreamSubscription<CompassEvent>? _subscription;
  Timer? _firstReadingTimer;
  bool _usedFallbackStream = false;

  double? _currentHeading;
  double? _unwrappedHeading;
  double? _smoothSin;
  double? _smoothCos;
  double? _accuracy;
  double? _magFieldUt;
  double _headingOffset = 0.0; // user calibration (deg), persisted
  double? _rawHeading;
  static const _offsetKey = 'qibla_heading_offset_v2';
  double _manualNorthHeading = 0.0;
  bool _manualPreviewActive = false;
  bool _wasAligned = false;
  DateTime _lastHapticAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _loadOffset();
    _initCompass();
  }

  Future<void> _loadOffset() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getDouble(_offsetKey);
      if (v != null && mounted) setState(() => _headingOffset = v);
    } catch (_) {}
  }

  Future<void> _saveOffset(double v) async {
    setState(() => _headingOffset = v);
    try {
      final p = await SharedPreferences.getInstance();
      if (v == 0.0) {
        await p.remove(_offsetKey);
      } else {
        await p.setDouble(_offsetKey, v);
      }
    } catch (_) {}
  }

  /// User faces the true Qibla now: offset makes the live heading equal the bearing.
  Future<void> _calibrateFacingQibla() async {
    final raw = _rawHeading;
    if (raw == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد ضبط البوصلة'),
          content: const Text(
            'هذا الزر يعتبر الاتجاه الذي يواجهه الهاتف الآن هو القبلة تماماً.\n\n'
            'اضغط «نعم» فقط إذا كنت واقفاً نحو قبلة معروفة يقيناً (مثل محراب مسجد). '
            'إن ضغطته وأنت متجه لجهة أخرى فستنحرف البوصلة بنفس مقدار الخطأ، ويمكنك التراجع بـ «إلغاء الضبط».',
            style: TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('نعم، أواجه القبلة'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final bearing = PrayerCalculator.calculateQiblaBearing(
      widget.latitude,
      widget.longitude,
    );
    _saveOffset(QiblaCompassService.shortestAngleDelta(bearing, raw));
    _smoothSin = null;
    _smoothCos = null;
  }

  @override
  void didUpdateWidget(covariant LiveQiblaCompassWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final coordsChanged = oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude;
    if (coordsChanged && widget.compassStreamOverride == null) {
      // Re-subscribe so native Android GeomagneticField picks up new city declination.
      _initCompass();
    }
  }

  @override
  void dispose() {
    _firstReadingTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _initCompass({bool useFallbackStream = false}) async {
    _firstReadingTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    _usedFallbackStream = useFallbackStream;
    if (mounted) {
      setState(() {
        _status = QiblaSensorStatus.checking;
        _smoothSin = null;
        _smoothCos = null;
      });
    }

    if (widget.hasSensorsOverride == null && widget.compassStreamOverride == null) {
      await QiblaCompassService.ensureIosTrueHeadingPermissionIfPromptable();
    }

    final hasSensor = await (widget.hasSensorsOverride?.call() ??
        QiblaCompassService.hasCompassSensor());
    if (!mounted) return;

    if (!hasSensor && widget.compassStreamOverride == null) {
      setState(() => _status = QiblaSensorStatus.unavailable);
      return;
    }

    final stream = widget.compassStreamOverride ??
        QiblaCompassService.compassEvents(
          options: CompassUpdateOptions.balanced,
          latitude: widget.latitude,
          longitude: widget.longitude,
          preferPluginFallback: useFallbackStream,
        );
    if (stream == null) {
      setState(() => _status = QiblaSensorStatus.unavailable);
      return;
    }

    setState(() => _status = QiblaSensorStatus.active);

    if (widget.compassStreamOverride == null && !useFallbackStream) {
      _firstReadingTimer = Timer(const Duration(seconds: 3), () {
        if (!mounted || _currentHeading != null || _usedFallbackStream) return;
        _initCompass(useFallbackStream: true);
      });
    }

    _subscription = stream.listen(
      (event) {
        if (!mounted) return;
        final heading = event.heading;
        if (heading == null || !heading.isFinite) {
          return;
        }
        _firstReadingTimer?.cancel();
        _rawHeading = ((heading % 360.0) + 360.0) % 360.0;
        final rawNormalized =
            ((heading + _headingOffset) % 360.0 + 360.0) % 360.0;
        final double effectiveHeading;
        if (widget.compassStreamOverride != null) {
          // Keep deterministic instantaneous readings when driven by unit-test streams.
          effectiveHeading = rawNormalized;
        } else {
          final filtered = QiblaCompassService.smoothCircularHeading(
            prevSin: _smoothSin,
            prevCos: _smoothCos,
            rawHeadingDeg: rawNormalized,
            alpha: 0.25,
          );
          _smoothSin = filtered.sinVal;
          _smoothCos = filtered.cosVal;
          effectiveHeading = filtered.headingDeg;
        }

        final nextUnwrapped = _unwrappedHeading == null
            ? (effectiveHeading > 180.0
                ? effectiveHeading - 360.0
                : effectiveHeading)
            : QiblaCompassService.smoothCompassAngle(
                _unwrappedHeading,
                effectiveHeading,
              );

        final bearing = PrayerCalculator.calculateQiblaBearing(
          widget.latitude,
          widget.longitude,
        );
        final delta = QiblaCompassService.shortestAngleDelta(
          bearing,
          effectiveHeading,
        );
        final isAligned = delta.abs() <= 3.5;

        if (isAligned && !_wasAligned && widget.hapticsEnabled) {
          final now = DateTime.now();
          if (now.difference(_lastHapticAt).inMilliseconds > 1500) {
            _lastHapticAt = now;
            HapticFeedback.mediumImpact();
          }
        }
        _wasAligned = isAligned;

        setState(() {
          _status = QiblaSensorStatus.active;
          _currentHeading = effectiveHeading;
          _unwrappedHeading = nextUnwrapped;
          _accuracy = event.accuracy;
          final rawField = event.headingForCameraMode;
          _magFieldUt = (widget.compassStreamOverride == null &&
                  rawField != null &&
                  rawField > 0 &&
                  rawField < 1000)
              ? rawField
              : null;
        });
      },
      onError: (_) {
        if (!mounted) return;
        if (widget.compassStreamOverride == null && !_usedFallbackStream) {
          _initCompass(useFallbackStream: true);
          return;
        }
        setState(() => _status = QiblaSensorStatus.unavailable);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;

    final bearing = PrayerCalculator.calculateQiblaBearing(
      widget.latitude,
      widget.longitude,
    );
    final distanceKm = PrayerCalculator.distanceToMeccaKm(
      widget.latitude,
      widget.longitude,
    );
    final cardinal = QiblaCompassService.cardinalDirectionAr(bearing);

    final heading = _currentHeading;
    final hasLiveReading = _status == QiblaSensorStatus.active && heading != null;
    final double? effectiveDisplayHeading = hasLiveReading
        ? heading
        : (_manualPreviewActive ? _manualNorthHeading : null);
    final double? delta = effectiveDisplayHeading != null
        ? QiblaCompassService.shortestAngleDelta(
            bearing,
            effectiveDisplayHeading,
          )
        : null;
    final bool isAligned = delta != null && delta.abs() <= 3.5;
    final bool hasMagneticInterference =
        hasLiveReading && (_accuracy != null && _accuracy! >= 50);
    final bool needsCalibration = hasLiveReading &&
        (_accuracy == null || _accuracy! < 0 || _accuracy! > 30);

    // Dial rotation: rotate the dial by -heading so True North tracks physical North
    // and the Kaaba pointer lines up at 12 o'clock when facing Makkah.
    final dialAngleDeg = hasLiveReading
        ? -(_unwrappedHeading ?? heading)
        : (_manualPreviewActive ? -_manualNorthHeading : 0.0);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isAligned
              ? AppColors.success
              : (isDark ? AppColors.darkBorder : AppColors.border),
          width: isAligned ? 1.6 : 0.85,
        ),
        boxShadow: [
          if (isAligned)
            BoxShadow(
              color: AppColors.success.withValues(alpha: 0.20),
              blurRadius: 22,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Column(
        children: [
          /// Header & Live Status Pill
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'بوصلة القبلة — ${widget.locationLabel}',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'المسافة إلى الكعبة المشرفة: ${distanceKm.toStringAsFixed(0)} كم',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusChip(
                isAligned: isAligned,
                hasLiveReading: hasLiveReading,
                status: _status,
                goldAccent: goldAccent,
              ),
            ],
          ),

          const SizedBox(height: 16),

          /// Alignment Guidance Banner
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isAligned
                  ? AppColors.success.withValues(alpha: isDark ? 0.24 : 0.12)
                  : (hasLiveReading
                      ? goldAccent.withValues(alpha: isDark ? 0.15 : 0.10)
                      : AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.07)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isAligned
                    ? AppColors.success.withValues(alpha: 0.65)
                    : goldAccent.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isAligned
                      ? CupertinoIcons.checkmark_seal_fill
                      : (delta != null
                          ? (delta > 0
                              ? CupertinoIcons.arrow_turn_up_right
                              : CupertinoIcons.arrow_turn_up_left)
                          : CupertinoIcons.compass),
                  size: 18,
                  color: isAligned
                      ? AppColors.success
                      : (delta != null ? goldAccent : primary),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    isAligned
                        ? 'أنت متجه نحو القبلة تماماً'
                        : delta != null
                            ? (delta > 0
                                ? 'أدر الهاتف لليمين بـ ${delta.abs().round()}° نحو القبلة'
                                : 'أدر الهاتف لليسار بـ ${delta.abs().round()}° نحو القبلة')
                            : (_status == QiblaSensorStatus.checking ||
                                    _status == QiblaSensorStatus.active)
                                ? 'جارٍ تهيئة مستشعر البوصلة...'
                                : 'مستشعر البوصلة غير متوفر — وجّه أعلى الهاتف نحو الشمال الجغرافي',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isAligned
                          ? (isDark ? const Color(0xFF6CE5A8) : AppColors.success)
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          /// Fixed Top Phone Pointer + Rotating Compass Dial
          SizedBox(
            width: 268,
            height: 282,
            child: Stack(
              alignment: Alignment.center,
              children: [
                /// Fixed phone-orientation indicator at 12 o'clock
                Positioned(
                  top: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.arrowtriangle_down_fill,
                        size: 18,
                        color: isAligned ? AppColors.success : goldAccent,
                      ),
                    ],
                  ),
                ),

                /// Rotating Compass Dial
                Positioned(
                  top: 16,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: dialAngleDeg * math.pi / 180.0),
                    duration: const Duration(milliseconds: 110),
                    curve: Curves.easeOut,
                    builder: (context, angleRad, child) {
                      return Transform.rotate(
                        angle: angleRad,
                        child: child,
                      );
                    },
                    child: SizedBox(
                      width: 254,
                      height: 254,
                      child: CustomPaint(
                        painter: _SanaaQiblaCompassPainter(
                          bearingDegrees: bearing,
                          isAligned: isAligned,
                          isDark: isDark,
                          primaryColor: AppColors.primary,
                          secondaryColor: AppColors.secondary,
                          goldColor: goldAccent,
                          textColor: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                          subTextColor: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),

                /// Center stationary hub readout
                Positioned(
                  top: 109,
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? AppColors.darkSurface
                          : const Color(0xFFFBF7EF),
                      border: Border.all(
                        color: isAligned ? AppColors.success : goldAccent,
                        width: 2.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _KaabaGlyph(
                          size: 20,
                          goldColor: goldAccent,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${bearing.round()}°',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: isAligned
                                ? AppColors.success
                                : (isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          /// 3-Column Metrics Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkBackground
                  : AppColors.background.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.border,
                width: 0.7,
              ),
            ),
            child: Row(
              children: [
                _MetricItem(
                  label: 'زاوية القبلة',
                  value: '${bearing.toStringAsFixed(1)}°',
                  sub: cardinal,
                  isDark: isDark,
                ),
                _VerticalRule(isDark: isDark),
                _MetricItem(
                  label: 'اتجاه الهاتف',
                  value: effectiveDisplayHeading != null
                      ? '${effectiveDisplayHeading.round()}°'
                      : '—',
                  sub: hasLiveReading
                      ? QiblaCompassService.cardinalDirectionAr(
                          effectiveDisplayHeading!,
                        )
                      : (_manualPreviewActive
                          ? 'معاينة يدوية'
                          : 'وضع ثابت'),
                  isDark: isDark,
                ),
                _VerticalRule(isDark: isDark),
                _MetricItem(
                  label: 'الإحداثيات',
                  value: widget.latitude.toStringAsFixed(2),
                  sub: widget.longitude.toStringAsFixed(2),
                  isDark: isDark,
                ),
              ],
            ),
          ),

          if (hasLiveReading) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _calibrateFacingQibla,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: goldAccent.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    icon: const Icon(CupertinoIcons.scope, size: 16),
                    label: const Text(
                      'أواجه القبلة الآن — اضبط',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                if (_headingOffset != 0.0) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _saveOffset(0.0),
                    child: Text(
                      'إلغاء الضبط (${_headingOffset.round()}°)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'إن كانت البوصلة منحرفة بسبب التشويش المغناطيسي: وجّه الهاتف نحو القبلة المعروفة (محراب مسجد مثلاً) ثم اضغط «اضبط».',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.4,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
          ],

          if (_status == QiblaSensorStatus.unavailable) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: goldAccent.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: goldAccent.withValues(alpha: 0.35),
                  width: 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.compass,
                        size: 15,
                        color: primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _manualPreviewActive
                              ? 'معاينة الاتجاه اليدوي: ${_manualNorthHeading.round()}°'
                              : 'حرّك المؤشر لتجربة اتجاه القبلة يدوياً أو أعد فحص المستشعر:',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: primary,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          setState(() => _manualPreviewActive = false);
                          _initCompass();
                        },
                        icon: const Icon(
                          CupertinoIcons.arrow_clockwise,
                          size: 14,
                        ),
                        label: const Text(
                          'إعادة الفحص',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 12,
                      ),
                      activeTrackColor: primary,
                      thumbColor: goldAccent,
                    ),
                    child: Slider(
                      value: _manualNorthHeading,
                      min: 0,
                      max: 360,
                      divisions: 72,
                      onChanged: (v) {
                        setState(() {
                          _manualPreviewActive = true;
                          _manualNorthHeading = v;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (needsCalibration) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: (hasMagneticInterference
                        ? AppColors.destructive
                        : AppColors.heritageBrown)
                    .withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (hasMagneticInterference
                          ? AppColors.destructive
                          : AppColors.heritageBrown)
                      .withValues(alpha: 0.45),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    hasMagneticInterference
                        ? CupertinoIcons.exclamationmark_triangle_fill
                        : CupertinoIcons.arrow_2_circlepath,
                    size: 16,
                    color: hasMagneticInterference
                        ? AppColors.destructive
                        : AppColors.heritageBrown,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasMagneticInterference
                          ? 'تشويش مغناطيسي قوي${_magFieldUt != null ? ' (${_magFieldUt!.round()} µT)' : ''} — أبعد الهاتف عن اللابتوب أو المعادن أو الغطاء المغناطيسي ثم حرّكه على شكل رقم 8 للمعايرة.'
                          : 'دقة البوصلة منخفضة — حرّك الهاتف في الهواء على شكل رقم 8 بعيداً عن المعادن والأجهزة الإلكترونية.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        fontWeight: hasMagneticInterference
                            ? FontWeight.w700
                            : FontWeight.normal,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool isAligned;
  final bool hasLiveReading;
  final QiblaSensorStatus status;
  final Color goldAccent;

  const _StatusChip({
    required this.isAligned,
    required this.hasLiveReading,
    required this.status,
    required this.goldAccent,
  });

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String text;
    if (isAligned) {
      color = AppColors.success;
      text = 'مطابق للقبلة';
    } else if (hasLiveReading) {
      color = AppColors.primary;
      text = 'بوصلة حية';
    } else if (status == QiblaSensorStatus.checking ||
        status == QiblaSensorStatus.active) {
      color = goldAccent;
      text = 'جارٍ الفحص';
    } else {
      color = AppColors.heritageBrown;
      text = 'دليل ثابت';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final bool isDark;

  const _MetricItem({
    required this.label,
    required this.value,
    required this.sub,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          Text(
            sub,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkGold : AppColors.primary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _VerticalRule extends StatelessWidget {
  final bool isDark;
  const _VerticalRule({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 0.8,
      height: 36,
      color: isDark ? AppColors.darkBorder : AppColors.border,
    );
  }
}

class _KaabaGlyph extends StatelessWidget {
  final double size;
  final Color goldColor;

  const _KaabaGlyph({required this.size, required this.goldColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(3.5),
        border: Border.all(color: goldColor, width: 1.2),
      ),
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: Container(
          height: size * 0.16,
          width: double.infinity,
          color: goldColor,
        ),
      ),
    );
  }
}

class _SanaaQiblaCompassPainter extends CustomPainter {
  final double bearingDegrees;
  final bool isAligned;
  final bool isDark;
  final Color primaryColor;
  final Color secondaryColor;
  final Color goldColor;
  final Color textColor;
  final Color subTextColor;

  const _SanaaQiblaCompassPainter({
    required this.bearingDegrees,
    required this.isAligned,
    required this.isDark,
    required this.primaryColor,
    required this.secondaryColor,
    required this.goldColor,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 4;
    final innerRadius = outerRadius - 24;

    // 1. Soft background disc
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = isDark
            ? const Color(0xFF131D19)
            : const Color(0xFFFDF9F0),
    );

    // 2. Outer ring
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = (isAligned ? AppColors.success : goldColor).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // 3. Inner heritage emerald wash + ring
    canvas.drawCircle(
      center,
      innerRadius,
      Paint()
        ..color = (isAligned ? AppColors.success : primaryColor)
            .withValues(alpha: isDark ? 0.16 : 0.07)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      innerRadius,
      Paint()
        ..color = goldColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 4. Subtle 8-pointed Rub-el-Hizb geometry in the background
    final starPaint = Paint()
      ..color = goldColor.withValues(alpha: isDark ? 0.14 : 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final starSide = innerRadius * 1.15;
    final starRect = Rect.fromCenter(center: center, width: starSide, height: starSide);
    canvas.drawRect(starRect, starPaint);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: starSide, height: starSide),
      starPaint,
    );
    canvas.restore();

    // 5. 72 Degree Ticks (every 5 degrees)
    for (int deg = 0; deg < 360; deg += 5) {
      final angle = (deg - 90) * math.pi / 180.0;
      final isCardinal = deg % 90 == 0;
      final isMajor = deg % 30 == 0;
      final tickLen = isCardinal ? 11.0 : (isMajor ? 8.0 : 4.5);
      final pOuter = Offset(
        center.dx + (outerRadius - 3) * math.cos(angle),
        center.dy + (outerRadius - 3) * math.sin(angle),
      );
      final pInner = Offset(
        center.dx + (outerRadius - 3 - tickLen) * math.cos(angle),
        center.dy + (outerRadius - 3 - tickLen) * math.sin(angle),
      );
      canvas.drawLine(
        pInner,
        pOuter,
        Paint()
          ..color = deg == 0
              ? AppColors.destructive
              : (isMajor ? goldColor : subTextColor.withValues(alpha: 0.35))
          ..strokeWidth = isCardinal ? 2.2 : (isMajor ? 1.5 : 0.9)
          ..strokeCap = StrokeCap.round,
      );
    }

    // 6. Cardinal Arabic Labels (ش، ق، ج، غ)
    const cardinals = [
      (0.0, 'ش', true),
      (90.0, 'ق', false),
      (180.0, 'ج', false),
      (270.0, 'غ', false),
    ];
    for (final c in cardinals) {
      final rad = (c.$1 - 90) * math.pi / 180.0;
      final pos = Offset(
        center.dx + (outerRadius - 20) * math.cos(rad),
        center.dy + (outerRadius - 20) * math.sin(rad),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: c.$2,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: c.$3 ? 13 : 11.5,
            fontWeight: FontWeight.w900,
            color: c.$3 ? AppColors.destructive : subTextColor,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
    }

    // 7. Qibla Needle & Kaaba Beacon along bearingDegrees
    final qiblaRad = (bearingDegrees - 90) * math.pi / 180.0;
    final needleTip = Offset(
      center.dx + (innerRadius - 4) * math.cos(qiblaRad),
      center.dy + (innerRadius - 4) * math.sin(qiblaRad),
    );
    final needleColor = isAligned ? AppColors.success : goldColor;

    // Luminous directional beam
    final beamPath = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(
        center.dx + (innerRadius - 10) * math.cos(qiblaRad - 0.10),
        center.dy + (innerRadius - 10) * math.sin(qiblaRad - 0.10),
      )
      ..lineTo(needleTip.dx, needleTip.dy)
      ..lineTo(
        center.dx + (innerRadius - 10) * math.cos(qiblaRad + 0.10),
        center.dy + (innerRadius - 10) * math.sin(qiblaRad + 0.10),
      )
      ..close();
    canvas.drawPath(
      beamPath,
      Paint()..color = needleColor.withValues(alpha: isAligned ? 0.35 : 0.25),
    );

    // Main needle shaft
    canvas.drawLine(
      center,
      needleTip,
      Paint()
        ..color = needleColor
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round,
    );

    // Arrowhead / Kaaba Marker at tip
    final badgeCenter = Offset(
      center.dx + (innerRadius - 14) * math.cos(qiblaRad),
      center.dy + (innerRadius - 14) * math.sin(qiblaRad),
    );
    canvas.drawCircle(
      badgeCenter,
      11,
      Paint()..color = isAligned ? AppColors.success : primaryColor,
    );
    canvas.drawCircle(
      badgeCenter,
      11,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Miniature Kaaba inside tip badge
    final kaabaRect = Rect.fromCenter(center: badgeCenter, width: 10, height: 10);
    canvas.drawRRect(
      RRect.fromRectAndRadius(kaabaRect, const Radius.circular(2)),
      Paint()..color = const Color(0xFF1A1A1A),
    );
    canvas.drawRect(
      Rect.fromLTWH(kaabaRect.left, kaabaRect.top + 2.2, kaabaRect.width, 1.8),
      Paint()..color = goldColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SanaaQiblaCompassPainter oldDelegate) =>
      oldDelegate.bearingDegrees != bearingDegrees ||
      oldDelegate.isAligned != isAligned ||
      oldDelegate.isDark != isDark ||
      oldDelegate.goldColor != goldColor;
}
