import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/prayer_tracker_models.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import 'notification_service.dart';

class AdhanPlaybackState {
  final bool isPlaying;
  final String? prayerName;

  const AdhanPlaybackState({
    this.isPlaying = false,
    this.prayerName,
  });
}

class AdhanConfig {
  final bool enabled;
  final bool loudMode;
  final Map<PrayerId, bool> prayers;

  const AdhanConfig({
    this.enabled = true,
    this.loudMode = true,
    this.prayers = const {
      PrayerId.fajr: true,
      PrayerId.dhuhr: true,
      PrayerId.asr: true,
      PrayerId.maghrib: true,
      PrayerId.isha: true,
    },
  });

  bool isPrayerEnabled(PrayerId p) => enabled && (prayers[p] ?? true);

  AdhanConfig copyWith({
    bool? enabled,
    bool? loudMode,
    Map<PrayerId, bool>? prayers,
  }) {
    return AdhanConfig(
      enabled: enabled ?? this.enabled,
      loudMode: loudMode ?? this.loudMode,
      prayers: prayers ?? this.prayers,
    );
  }
}

class ScheduledAdhanSlot {
  final int requestCode;
  final DateTime triggerAt;
  final PrayerId prayer;
  final String cityName;

  const ScheduledAdhanSlot({
    required this.requestCode,
    required this.triggerAt,
    required this.prayer,
    required this.cityName,
  });

  Map<String, dynamic> toChannelMap() => {
        'requestCode': requestCode,
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
        'prayerKey': prayer.key,
        'prayerName': prayer.nameAr,
        'cityName': cityName,
      };
}

/// Manages full-volume automatic Adhan scheduling and playback across Android & iOS.
///
/// Android uses a native `AlarmManager.setAlarmClock` + `AdhanPlayerService`
/// foreground service (`USAGE_ALARM`) so the full 3-minute Adhan audio plays
/// reliably and loudly even when the app is closed or the screen is locked.
/// iOS schedules Time Sensitive local notifications with the `< 30s` CAF Adhan
/// clip (`adhan_clip.caf`) and plays the full `adhan_full.m4a` via `AVAudioPlayer`
/// when in foreground or opened from the notification.
class AdhanService {
  AdhanService._();

  static const MethodChannel _channel = MethodChannel('com.zadaldhaker.app/adhan');
  static const String _enabledKey = 'adhan_master_enabled_v1';
  static const String _loudModeKey = 'adhan_loud_mode_v1';
  static const String _prayersKey = 'adhan_prayers_v1';

  /// Dedicated ID block `3000..3034` (7 days * 5 prayers) + `3099` test ID.
  static const int baseAlarmId = 3000;
  static const int maxAlarmCount = 35;
  static const int testAlarmId = 3099;
  static const int scheduleDaysAhead = 7;

  static final ValueNotifier<AdhanPlaybackState> playbackNotifier =
      ValueNotifier<AdhanPlaybackState>(const AdhanPlaybackState());

  static final StreamController<String> _tapController =
      StreamController<String>.broadcast();
  static Stream<String> get onAdhanNotificationTap => _tapController.stream;

  static bool _channelBound = false;
  static Timer? _iosForegroundTimer;

  static void ensureInitialized() {
    if (_channelBound) return;
    _channelBound = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onAdhanStateChanged':
          final args = call.arguments as Map?;
          final playing = args?['playing'] == true;
          final prayerName = args?['prayerName'] as String?;
          playbackNotifier.value = AdhanPlaybackState(
            isPlaying: playing,
            prayerName: prayerName,
          );
          break;
        case 'onAdhanNotificationTap':
          final payload = call.arguments as String?;
          if (payload != null && payload.isNotEmpty) {
            _tapController.add(payload);
          }
          break;
      }
    });
    unawaited(syncPlaybackState());
  }

  static Future<String?> consumeLaunchPayload() async {
    ensureInitialized();
    try {
      return await _channel.invokeMethod<String>('consumeLaunchPayload');
    } catch (_) {
      return null;
    }
  }

  static Future<void> syncPlaybackState() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('isAdhanPlaying');
      if (res != null) {
        playbackNotifier.value = AdhanPlaybackState(
          isPlaying: res['playing'] == true,
          prayerName: res['prayerName'] as String?,
        );
      }
    } catch (_) {}
  }

  static Future<String?> _readRaw(String key) async {
    try {
      final db = await RamadanDatabase.getInstance();
      final val = await db.getSettingValue(key);
      if (val != null) return val;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeRaw(String key, String value) async {
    try {
      final db = await RamadanDatabase.getInstance();
      await db.setSettingValue(key, value);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }

  static Future<AdhanConfig> loadConfig() async {
    final enabledRaw = await _readRaw(_enabledKey);
    final loudRaw = await _readRaw(_loudModeKey);
    final prayersRaw = await _readRaw(_prayersKey);

    final enabled = enabledRaw == null ? true : enabledRaw == '1';
    final loudMode = loudRaw == null ? true : loudRaw == '1';
    final prayers = <PrayerId, bool>{
      for (final p in PrayerId.values) p: true,
    };

    if (prayersRaw != null && prayersRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(prayersRaw) as Map<String, dynamic>;
        for (final p in PrayerId.values) {
          if (decoded.containsKey(p.key)) {
            prayers[p] = decoded[p.key] == true;
          }
        }
      } catch (_) {}
    }

    return AdhanConfig(
      enabled: enabled,
      loudMode: loudMode,
      prayers: prayers,
    );
  }

  static Future<void> saveConfig(
    AdhanConfig config, {
    bool requestPermissionIfNeeded = true,
  }) async {
    await _writeRaw(_enabledKey, config.enabled ? '1' : '0');
    await _writeRaw(_loudModeKey, config.loudMode ? '1' : '0');
    await _writeRaw(
      _prayersKey,
      jsonEncode({
        for (final p in PrayerId.values) p.key: config.prayers[p] ?? true,
      }),
    );
    await rescheduleAll(requestPermissionIfNeeded: requestPermissionIfNeeded);
  }

  /// Pure computation of the upcoming Adhan alarm slots over [daysAhead] days.
  static List<ScheduledAdhanSlot> computeUpcomingSlots({
    required RamadanSettings settings,
    required AdhanConfig config,
    DateTime? nowOverride,
    int daysAhead = scheduleDaysAhead,
  }) {
    if (!config.enabled) return const [];
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final slots = <ScheduledAdhanSlot>[];
    int codeOffset = 0;

    for (int d = 0; d < daysAhead; d++) {
      final date = today.add(Duration(days: d));
      final ctx = PrayerCalculator.getRamadanContext(settings, now: date);
      final times = PrayerCalculator.calculateForDate(
        date,
        settings,
        ramadanDay: ctx.ramadanDay,
      );
      final entries = <(PrayerId prayer, DateTime at)>[
        (PrayerId.fajr, times.fajr),
        (PrayerId.dhuhr, times.dhuhr),
        (PrayerId.asr, times.asr),
        (PrayerId.maghrib, times.maghrib),
        (PrayerId.isha, times.isha),
      ];
      for (final entry in entries) {
        if (!config.isPrayerEnabled(entry.$1)) continue;
        if (!entry.$2.isAfter(now)) continue;
        if (codeOffset >= maxAlarmCount) break;
        slots.add(
          ScheduledAdhanSlot(
            requestCode: baseAlarmId + codeOffset,
            triggerAt: entry.$2,
            prayer: entry.$1,
            cityName: settings.cityName,
          ),
        );
        codeOffset++;
      }
    }

    return slots;
  }

  static Future<void> rescheduleAll({
    bool requestPermissionIfNeeded = false,
  }) async {
    ensureInitialized();
    _iosForegroundTimer?.cancel();
    _iosForegroundTimer = null;

    final config = await loadConfig();
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final notif = await NotificationService.getInstance();

    if (!config.enabled) {
      await _cancelAllNative();
      await _cancelAllNotificationBackups(notif);
      return;
    }

    if (requestPermissionIfNeeded) {
      await notif.requestPermissions();
      if (defaultTargetPlatform == TargetPlatform.android) {
        await requestExactAlarmsPermission();
      }
    }

    final slots = computeUpcomingSlots(settings: settings, config: config);

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // On Android, native AlarmManager + AdhanPlayerService handles both
      // exact wake-up and loud full-length playback, so clear any duplicate
      // flutter_local_notifications Adhan alerts.
      await _cancelAllNotificationBackups(notif);
      try {
        await _channel.invokeMethod('scheduleAdhanAlarms', {
          'alarms': slots.map((s) => s.toChannelMap()).toList(),
          'loudMode': config.loudMode,
        });
      } catch (e) {
        debugPrint('Failed to schedule native Android Adhan alarms: $e');
      }
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // On iOS, schedule Time Sensitive local notifications with the <30s CAF clip,
      // and arm a foreground timer for the next upcoming Adhan to play the full audio.
      await _cancelAllNotificationBackups(notif);
      for (final slot in slots) {
        await notif.scheduleAtDateTime(
          id: slot.requestCode,
          title: 'حان الآن وقت أذان ${slot.prayer.nameAr}',
          body: '${slot.cityName} • حيّ على الصلاة، حيّ على الفلاح',
          dateTime: slot.triggerAt,
          payload: 'adhan_${slot.prayer.key}',
          channelId: 'adhan_ios_v1',
          channelName: 'أذان الصلوات الخمس',
          channelDesc: 'صوت الأذان عند دخول وقت الصلاة',
          iosSound: 'adhan_clip.caf',
          timeSensitive: true,
        );
      }

      if (slots.isNotEmpty) {
        final next = slots.first;
        final delay = next.triggerAt.difference(DateTime.now());
        if (delay > Duration.zero && delay <= const Duration(hours: 24)) {
          _iosForegroundTimer = Timer(delay, () {
            unawaited(
              playAdhanNow(
                prayerName: next.prayer.nameAr,
                cityName: next.cityName,
                prayerKey: next.prayer.key,
              ),
            );
            unawaited(rescheduleAll(requestPermissionIfNeeded: false));
          });
        }
      }
    }
  }

  static Future<void> _cancelAllNative() async {
    try {
      await _channel.invokeMethod('cancelAllAdhanAlarms');
    } catch (_) {}
  }

  static Future<void> _cancelAllNotificationBackups(
    NotificationService notif,
  ) async {
    try {
      for (int i = 0; i < maxAlarmCount; i++) {
        await notif.cancelNotification(baseAlarmId + i);
      }
      await notif.cancelNotification(testAlarmId);
    } catch (_) {}
  }

  static Future<void> playAdhanNow({
    String prayerName = 'الصلاة',
    String cityName = '',
    String prayerKey = 'preview',
  }) async {
    ensureInitialized();
    final config = await loadConfig();
    try {
      await _channel.invokeMethod('playAdhanNow', {
        'prayerName': prayerName,
        'cityName': cityName,
        'prayerKey': prayerKey,
        'loudMode': config.loudMode,
      });
    } catch (e) {
      debugPrint('Failed to play Adhan: $e');
    }
  }

  static Future<void> stopAdhanNow() async {
    ensureInitialized();
    try {
      await _channel.invokeMethod('stopAdhanNow');
    } catch (e) {
      debugPrint('Failed to stop Adhan: $e');
    }
  }

  static Future<void> scheduleTestAdhan({
    int seconds = 5,
    String prayerName = 'الظهر',
  }) async {
    ensureInitialized();
    final config = await loadConfig();
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final notif = await NotificationService.getInstance();
    await notif.requestPermissions();

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await requestExactAlarmsPermission();
      try {
        await _channel.invokeMethod('scheduleTestAdhan', {
          'seconds': seconds,
          'prayerName': prayerName,
          'cityName': settings.cityName,
          'loudMode': config.loudMode,
        });
      } catch (e) {
        debugPrint('Failed to schedule native test Adhan: $e');
      }
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await notif.scheduleTestNotification(
        id: testAlarmId,
        title: 'حان الآن وقت أذان $prayerName',
        body: '${settings.cityName} • حيّ على الصلاة',
        seconds: seconds,
        payload: 'adhan_test',
        iosSound: 'adhan_clip.caf',
        timeSensitive: true,
      );
    }
  }

  static Future<bool> canScheduleExactAlarms() async {
    try {
      return (await _channel.invokeMethod<bool>('canScheduleExactAlarms')) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> requestExactAlarmsPermission() async {
    try {
      return (await _channel.invokeMethod<bool>('requestExactAlarmsPermission')) ??
          true;
    } catch (_) {
      return true;
    }
  }
}
