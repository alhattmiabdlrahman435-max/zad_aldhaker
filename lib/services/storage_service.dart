import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static StorageService? _instance;
  static SharedPreferences? _prefs;

  StorageService._();

  static Future<StorageService> getInstance() async {
    if (_instance == null) {
      _instance = StorageService._();
      _prefs = await SharedPreferences.getInstance();
    }
    return _instance!;
  }

  // --- Favorites ---
  static const String _favoritesKey = 'favorites';

  bool isFavorite(String type, int id) {
    final favorites = _prefs?.getStringList(_favoritesKey) ?? [];
    return favorites.contains('${type}_$id');
  }

  Future<void> toggleFavorite(String type, int id) async {
    final favorites = _prefs?.getStringList(_favoritesKey) ?? [];
    final key = '${type}_$id';
    if (favorites.contains(key)) {
      favorites.remove(key);
    } else {
      favorites.add(key);
    }
    await _prefs?.setStringList(_favoritesKey, favorites);
  }

  List<String> getFavoritesKeys() {
    return _prefs?.getStringList(_favoritesKey) ?? [];
  }

  // --- Reminders ---
  static const String _morningEnabledKey = 'morning_enabled';
  static const String _morningTimeKey = 'morning_time';
  static const String _eveningEnabledKey = 'evening_enabled';
  static const String _eveningTimeKey = 'evening_time';
  static const String _customEnabledKey = 'custom_enabled';
  static const String _customTimeKey = 'custom_time';

  bool getMorningEnabled() => _prefs?.getBool(_morningEnabledKey) ?? false;
  Future<void> setMorningEnabled(bool val) async => await _prefs?.setBool(_morningEnabledKey, val);

  String getMorningTime() => _prefs?.getString(_morningTimeKey) ?? '05:00';
  Future<void> setMorningTime(String time) async => await _prefs?.setString(_morningTimeKey, time);

  bool getEveningEnabled() => _prefs?.getBool(_eveningEnabledKey) ?? false;
  Future<void> setEveningEnabled(bool val) async => await _prefs?.setBool(_eveningEnabledKey, val);

  String getEveningTime() => _prefs?.getString(_eveningTimeKey) ?? '17:00';
  Future<void> setEveningTime(String time) async => await _prefs?.setString(_eveningTimeKey, time);

  bool getCustomEnabled() => _prefs?.getBool(_customEnabledKey) ?? false;
  Future<void> setCustomEnabled(bool val) async => await _prefs?.setBool(_customEnabledKey, val);

  String getCustomTime() => _prefs?.getString(_customTimeKey) ?? '22:00';
  Future<void> setCustomTime(String time) async => await _prefs?.setString(_customTimeKey, time);

  // --- Progress & Streak ---
  static const String _completionsKey = 'completions_list'; // Stores list of ISO dates when completed
  static const String _totalCompletionsKey = 'total_completions';
  static const String _currentStreakKey = 'current_streak';
  static const String _lastCompletionDateKey = 'last_completion_date';

  List<String> getCompletionDates() {
    return _prefs?.getStringList(_completionsKey) ?? [];
  }

  int getTotalCompletions() {
    return _prefs?.getInt(_totalCompletionsKey) ?? 0;
  }

  int getCurrentStreak() {
    _auditStreak();
    return _prefs?.getInt(_currentStreakKey) ?? 0;
  }

  void _auditStreak() {
    final lastDateStr = _prefs?.getString(_lastCompletionDateKey);
    if (lastDateStr == null) return;

    try {
      final lastDate = DateTime.parse(lastDateStr);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));

      if (lastDate.isBefore(yesterday)) {
        _prefs?.setInt(_currentStreakKey, 0);
      }
    } catch (_) {}
  }

  Future<void> recordCompletion() async {
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final completionsList = _prefs?.getStringList(_completionsKey) ?? [];
    if (!completionsList.contains(todayStr)) {
      completionsList.add(todayStr);
      await _prefs?.setStringList(_completionsKey, completionsList);
    }

    final total = getTotalCompletions() + 1;
    await _prefs?.setInt(_totalCompletionsKey, total);

    final lastDateStr = _prefs?.getString(_lastCompletionDateKey);
    int currentStreak = _prefs?.getInt(_currentStreakKey) ?? 0;

    if (lastDateStr == null) {
      currentStreak = 1;
    } else {
      if (lastDateStr == todayStr) {
        // Already completed today, streak remains same
      } else {
        try {
          final lastDate = DateTime.parse(lastDateStr);
          final today = DateTime(now.year, now.month, now.day);
          final yesterday = today.subtract(const Duration(days: 1));

          if (lastDate.year == yesterday.year && lastDate.month == yesterday.month && lastDate.day == yesterday.day) {
            currentStreak += 1;
          } else {
            currentStreak = 1;
          }
        } catch (_) {
          currentStreak = 1;
        }
      }
    }

    await _prefs?.setInt(_currentStreakKey, currentStreak);
    await _prefs?.setString(_lastCompletionDateKey, todayStr);
  }

  // --- App Settings & Tasbeeh ---
  static const String _darkModeKey = 'dark_mode_enabled';
  static const String _fontSizeScaleKey = 'font_size_scale';
  static const String _hapticsEnabledKey = 'haptics_enabled';
  static const String _onboardingSeenKey = 'onboarding_seen_v1';
  static const String _lastTasbeehCountKey = 'last_tasbeeh_count';
  static const String _lastTasbeehTargetKey = 'last_tasbeeh_target';
  static const String _lastTasbeehZekrKey = 'last_tasbeeh_zekr';
  static const String _totalTasbeehCountKey = 'total_tasbeeh_count';
  static const String _customTasbeehAdhkarKey = 'custom_tasbeeh_adhkar';

  bool isDarkMode() => _prefs?.getBool(_darkModeKey) ?? false;
  Future<void> setDarkMode(bool val) async => await _prefs?.setBool(_darkModeKey, val);

  bool hasSeenOnboarding() => _prefs?.getBool(_onboardingSeenKey) ?? false;
  Future<void> setOnboardingSeen(bool val) async => await _prefs?.setBool(_onboardingSeenKey, val);

  double getFontSizeScale() => _prefs?.getDouble(_fontSizeScaleKey) ?? 1.0;
  Future<void> setFontSizeScale(double val) async => await _prefs?.setDouble(_fontSizeScaleKey, val);

  bool isHapticsEnabled() => _prefs?.getBool(_hapticsEnabledKey) ?? true;
  Future<void> setHapticsEnabled(bool val) async => await _prefs?.setBool(_hapticsEnabledKey, val);

  int getLastTasbeehCount() => _prefs?.getInt(_lastTasbeehCountKey) ?? 0;
  Future<void> setLastTasbeehCount(int val) async => await _prefs?.setInt(_lastTasbeehCountKey, val);

  int getLastTasbeehTarget() => _prefs?.getInt(_lastTasbeehTargetKey) ?? 33; // 0 means unlimited
  Future<void> setLastTasbeehTarget(int val) async => await _prefs?.setInt(_lastTasbeehTargetKey, val);

  String getLastTasbeehZekr() => _prefs?.getString(_lastTasbeehZekrKey) ?? 'سبحان الله';
  Future<void> setLastTasbeehZekr(String val) async => await _prefs?.setString(_lastTasbeehZekrKey, val);

  int getTotalTasbeehCount() => _prefs?.getInt(_totalTasbeehCountKey) ?? 0;
  Future<void> incrementTotalTasbeehCount() async {
    final current = getTotalTasbeehCount();
    await _prefs?.setInt(_totalTasbeehCountKey, current + 1);
  }

  List<String> getCustomTasbeehAdhkar() => _prefs?.getStringList(_customTasbeehAdhkarKey) ?? [];
  Future<void> addCustomTasbeehZekr(String zekr) async {
    final list = List<String>.from(getCustomTasbeehAdhkar());
    if (!list.contains(zekr)) {
      list.add(zekr);
      await _prefs?.setStringList(_customTasbeehAdhkarKey, list);
    }
  }

  Future<void> resetProgressStats() async {
    await _prefs?.remove(_completionsKey);
    await _prefs?.setInt(_totalCompletionsKey, 0);
    await _prefs?.setInt(_currentStreakKey, 0);
    await _prefs?.remove(_lastCompletionDateKey);
    await _prefs?.setInt(_totalTasbeehCountKey, 0);
  }
}
