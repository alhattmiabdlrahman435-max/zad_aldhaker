import 'dart:async';
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static NotificationService? _instance;
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const Color _androidNotificationColor = Color(0xFF0A2E1C);

  /// Stream controller for notification tap events.
  /// The payload string indicates which adhkar type to navigate to.
  static final StreamController<String> _onNotificationTapController =
      StreamController<String>.broadcast();
  static Stream<String> get onNotificationTap => _onNotificationTapController.stream;

  /// Holds the payload if the app was launched from a notification tap
  static String? launchPayload;

  NotificationService._();

  static Future<NotificationService> getInstance() async {
    _instance ??= NotificationService._();
    return _instance!;
  }

  Future<void> init() async {
    if (_initialized) return;

    // 1. Initialize timezone database
    tz.initializeTimeZones();
    try {
      final TimezoneInfo timeZoneInfo = await FlutterTimezone.getLocalTimezone();
      final String timeZoneName = timeZoneInfo.identifier;
      tz.setLocalLocation(tz.getLocation(timeZoneName));
      debugPrint('Local timezone set to: $timeZoneName');
    } catch (e) {
      debugPrint('Failed to get local timezone, defaulting to UTC: $e');
    }

    // 2. Setup initialization settings (monochrome drawable for Android status bar)
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('ic_stat_notify');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    // 3. Initialize plugin
    await _flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        debugPrint('Notification clicked: ${details.payload}');
        final payload = details.payload;
        if (payload != null && payload.isNotEmpty) {
          _onNotificationTapController.add(payload);
        }
      },
    );

    _initialized = true;

    // 4. Check if app was launched from a notification tap
    final NotificationAppLaunchDetails? launchDetails =
        await _flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse?.payload != null) {
      launchPayload = launchDetails.notificationResponse!.payload;
      debugPrint('App launched from notification with payload: $launchPayload');
      if (launchPayload != null && launchPayload!.isNotEmpty) {
        _onNotificationTapController.add(launchPayload!);
      }
    }
  }

  /// Request notification display permissions for iOS and Android (API 33+).
  /// Does not forcibly open Android's exact-alarm System Settings screen.
  Future<bool> requestPermissions() async {
    bool granted = false;

    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      final bool? androidGranted =
          await androidImplementation.requestNotificationsPermission();
      granted = androidGranted ?? false;
    }

    final IOSFlutterLocalNotificationsPlugin? iosImplementation =
        _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (iosImplementation != null) {
      final bool? iosGranted = await iosImplementation.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      granted = granted || (iosGranted ?? false);
    }

    return granted;
  }

  /// Explicitly requests Android 12+ exact alarm permission when user opts in.
  Future<bool> requestExactAlarmsPermissionIfNeeded() async {
    final androidImplementation =
        _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation == null) return true;
    try {
      final canExact = await androidImplementation.canScheduleExactNotifications();
      if (canExact == true) return true;
      return (await androidImplementation.requestExactAlarmsPermission()) ?? false;
    } catch (e) {
      debugPrint('Failed to request exact alarms permission: $e');
      return false;
    }
  }

  NotificationDetails _buildDetails({
    required String channelId,
    required String channelName,
    required String channelDesc,
    String? iosSound,
    bool timeSensitive = false,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDesc,
        icon: 'ic_stat_notify',
        color: _androidNotificationColor,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: iosSound,
        interruptionLevel: timeSensitive
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      ),
    );
  }

  /// Schedules a zoned notification using exact alarms if permitted,
  /// automatically falling back to inexact alarms on Android 14+ when denied.
  Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    await init();

    final androidImplementation =
        _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    bool canExact = false;
    if (androidImplementation != null) {
      try {
        canExact = (await androidImplementation.canScheduleExactNotifications()) ?? false;
      } catch (_) {
        canExact = false;
      }
    }

    final primaryMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    try {
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        payload: payload,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: primaryMode,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    } catch (e) {
      if (primaryMode == AndroidScheduleMode.exactAllowWhileIdle) {
        debugPrint('Exact schedule failed for $id ($e), falling back to inexact.');
        await _flutterLocalNotificationsPlugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          payload: payload,
          scheduledDate: scheduledDate,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchDateTimeComponents,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Schedule a daily recurring notification
  Future<void> scheduleDailyNotification({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    String? payload,
    String channelId = 'adhkar_channel_v1',
    String channelName = 'أذكار المسلم',
    String channelDesc = 'تنبيهات أذكار الصباح والمساء والورد اليومي',
  }) async {
    await cancelNotification(id);

    try {
      await init();
      final tz.TZDateTime scheduledDate = _nextInstanceOfTime(hour, minute);

      await _zonedScheduleWithFallback(
        id: id,
        title: title,
        body: body,
        payload: payload,
        scheduledDate: scheduledDate,
        notificationDetails: _buildDetails(
          channelId: channelId,
          channelName: channelName,
          channelDesc: channelDesc,
        ),
        matchDateTimeComponents: DateTimeComponents.time,
      );
      debugPrint('Scheduled notification $id at $hour:$minute with payload=$payload successfully.');
    } catch (e) {
      debugPrint('Error scheduling notification $id: $e');
    }
  }

  /// Schedule a one-time notification at an exact future DateTime.
  Future<void> scheduleAtDateTime({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    String? payload,
    String channelId = 'ramadan_channel_v1',
    String channelName = 'تنبيهات رمضان',
    String channelDesc = 'تنبيهات السحور والإفطار والأوراد الرمضانية',
    String? iosSound,
    bool timeSensitive = false,
  }) async {
    await cancelNotification(id);
    if (dateTime.isBefore(DateTime.now())) return;
    try {
      await init();
      final tzDate = tz.TZDateTime.from(dateTime, tz.local);
      await _zonedScheduleWithFallback(
        id: id,
        title: title,
        body: body,
        payload: payload,
        scheduledDate: tzDate,
        notificationDetails: _buildDetails(
          channelId: channelId,
          channelName: channelName,
          channelDesc: channelDesc,
          iosSound: iosSound,
          timeSensitive: timeSensitive,
        ),
      );
    } catch (e) {
      debugPrint('Error scheduling at datetime $id: $e');
    }
  }

  /// Schedule a one-time test notification after [seconds]
  Future<void> scheduleTestNotification({
    required int id,
    required String title,
    required String body,
    int seconds = 3,
    String? payload,
    String? iosSound,
    bool timeSensitive = false,
  }) async {
    try {
      await init();
      final tz.Location localLocation = tz.local;
      final tz.TZDateTime now = tz.TZDateTime.now(localLocation);
      final tz.TZDateTime scheduledDate = now.add(Duration(seconds: seconds));

      await _zonedScheduleWithFallback(
        id: id + 100, // offset test IDs to not overwrite real ones
        title: title,
        body: '$body (تنبيه تجريبي)',
        payload: payload,
        scheduledDate: scheduledDate,
        notificationDetails: _buildDetails(
          channelId: 'adhkar_test_channel',
          channelName: 'تجربة التنبيهات',
          channelDesc: 'قناة اختبار التنبيهات الفورية',
          iosSound: iosSound,
          timeSensitive: timeSensitive,
        ),
      );
      debugPrint('Scheduled test notification $id in $seconds seconds.');
    } catch (e) {
      debugPrint('Error scheduling test notification: $e');
    }
  }

  /// Cancel a specific notification
  Future<void> cancelNotification(int id) async {
    await _flutterLocalNotificationsPlugin.cancel(id: id);
    await _flutterLocalNotificationsPlugin.cancel(id: id + 100); // cancel corresponding test
    debugPrint('Canceled notification $id.');
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await _flutterLocalNotificationsPlugin.cancelAll();
    debugPrint('Canceled all notifications.');
  }

  /// Calculate the next instance of a specific time of day in the local timezone
  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final tz.Location localLocation = tz.local;

    final tz.TZDateTime now = tz.TZDateTime.now(localLocation);
    tz.TZDateTime scheduledDate =
        tz.TZDateTime(localLocation, now.year, now.month, now.day, hour, minute);

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }
}
