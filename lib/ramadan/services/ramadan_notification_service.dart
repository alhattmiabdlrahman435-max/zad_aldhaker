import '../../services/adhan_service.dart';
import '../../services/notification_service.dart';
import '../models/ramadan_models.dart';
import 'prayer_calculator.dart';
import 'ramadan_database.dart';

/// Schedules and cancels all on-device Ramadan notifications using IDs 1000..1199
/// so they never collide with existing Adhkar notifications (IDs 1..3, 101..103).
class RamadanNotificationService {
  static const Map<String, int> _idByKey = {
    'suhoor': 1001,
    'imsak': 1002,
    'fajr': 1003,
    'pre_iftar': 1004,
    'maghrib': 1005,
    'quran_wird': 1006,
    'quran_wird_evening': 1012,
    'tarawih_qiyam': 1007,
    'charity': 1008,
    'fasting_log': 1009,
    'last_ten': 1010,
    'zakat_fitr': 1011,
    'water': 1050,
  };

  /// Recomputes and reschedules all enabled Ramadan notifications based on current
  /// city, prayer calculation settings, and Hijri adjustments.
  static Future<void> rescheduleAll({bool requestPermissionIfNeeded = true}) async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final reminders = await db.getReminders();
    final notif = await NotificationService.getInstance();

    final anyEnabled = reminders.any((r) => r.enabled);
    if (anyEnabled && requestPermissionIfNeeded) {
      await notif.requestPermissions();
    }

    final todayPrayers = PrayerCalculator.calculateForDate(DateTime.now(), settings);
    final ctx = PrayerCalculator.getRamadanContext(settings);

    for (final r in reminders) {
      final id = _idByKey[r.key];
      if (id == null) continue;

      if (!r.enabled) {
        await notif.cancelNotification(id);
        continue;
      }

      if (r.key == 'last_ten' &&
          !ctx.isLastTenNights &&
          settings.effectiveSeasonMode != AppSeasonMode.ramadan) {
        await notif.cancelNotification(id);
        continue;
      }

      int hour;
      int minute;

      if (r.isRelativeToPrayer) {
        DateTime targetTime;
        switch (r.key) {
          case 'suhoor':
            targetTime = todayPrayers.fajr.subtract(Duration(minutes: r.offsetMinutes));
            break;
          case 'imsak':
            targetTime = todayPrayers.fajr.subtract(Duration(minutes: settings.imsakOffsetMinutes));
            break;
          case 'fajr':
            targetTime = todayPrayers.fajr;
            break;
          case 'pre_iftar':
            targetTime = todayPrayers.maghrib.subtract(Duration(minutes: r.offsetMinutes));
            break;
          case 'maghrib':
          default:
            targetTime = todayPrayers.maghrib;
            break;
        }
        hour = targetTime.hour;
        minute = targetTime.minute;
      } else {
        hour = (r.offsetMinutes ~/ 60).clamp(0, 23);
        minute = (r.offsetMinutes % 60).clamp(0, 59);
      }

      await notif.scheduleDailyNotification(
        id: id,
        title: r.title,
        body: '${r.description} (${settings.cityName})',
        hour: hour,
        minute: minute,
        payload: 'ramadan_${r.key}',
        channelId: 'ramadan_channel_v1',
        channelName: 'تنبيهات رمضان',
        channelDesc: 'تنبيهات السحور والإفطار والأوراد الرمضانية',
      );
    }

    await AdhanService.rescheduleAll(
      requestPermissionIfNeeded: requestPermissionIfNeeded,
    );
  }

  static Future<void> scheduleWaterReminder({required bool enabled, required int hour, required int minute}) async {
    final notif = await NotificationService.getInstance();
    const id = 1050;
    if (!enabled) {
      await notif.cancelNotification(id);
      return;
    }
    await notif.requestPermissions();
    await notif.scheduleDailyNotification(
      id: id,
      title: 'تذكير شرب الماء',
      body: 'تذكر شرب الماء بانتظام بين الإفطار والسحور.',
      hour: hour,
      minute: minute,
      payload: 'ramadan_water',
      channelId: 'ramadan_channel_v1',
      channelName: 'تنبيهات رمضان',
      channelDesc: 'تنبيهات السحور والإفطار والأوراد الرمضانية',
    );
  }

  static Future<void> scheduleDaySpecificIftarReminder({
    required int ramadanDay,
    required DateTime maghribTime,
    required int minutesBefore,
    required bool enabled,
  }) async {
    final notif = await NotificationService.getInstance();
    final id = 1100 + ramadanDay;
    if (!enabled) {
      await notif.cancelNotification(id);
      return;
    }
    await notif.requestPermissions();
    final target = maghribTime.subtract(Duration(minutes: minutesBefore));
    await notif.scheduleAtDateTime(
      id: id,
      title: 'اقترب أذان المغرب — اليوم $ramadanDay',
      body: 'متبقٍ $minutesBefore دقيقة على وقت الإفطار.',
      dateTime: target,
      payload: 'ramadan_imsakiyah_$ramadanDay',
    );
  }

  static Future<void> cancelAllRamadanNotifications() async {
    final notif = await NotificationService.getInstance();
    for (final id in _idByKey.values) {
      await notif.cancelNotification(id);
    }
    for (int d = 1; d <= 30; d++) {
      await notif.cancelNotification(1100 + d);
    }
  }
}
