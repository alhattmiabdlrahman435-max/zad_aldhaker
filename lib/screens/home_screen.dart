import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../models/prayer_tracker_models.dart';
import '../models/zekr_model.dart';
import '../ramadan/models/ramadan_models.dart';
import '../quran/screens/quran_hub_screen.dart';
import '../ramadan/screens/ramadan_adhkar_qibla_screen.dart';
import 'favorites_screen.dart';
import 'qibla_compass_screen.dart';
import '../ramadan/screens/ramadan_charity_screen.dart';
import '../ramadan/screens/ramadan_fasting_screen.dart';
import '../ramadan/screens/ramadan_imsakiyah_screen.dart';
import '../ramadan/screens/ramadan_khatma_screen.dart';
import '../ramadan/screens/ramadan_worship_screen.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/services/ramadan_notification_service.dart';
import '../ramadan/widgets/ramadan_share_cards.dart';
import '../services/prayer_tracker_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../utils/arabic_utils.dart';
import '../utils/hijri_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/sanaa_home_hero.dart';
import '../widgets/section_card.dart';
import '../widgets/yemeni_ornaments.dart';
import 'asma_husna_screen.dart';
import 'hisn_almuslim_screen.dart';
import 'islamic_calendar_screen.dart';
import 'verified_duas_screen.dart';
import 'virtues_hadiths_screen.dart';
import 'reminders_screen.dart';
import 'settings_screen.dart';
import 'tasbeeh_screen.dart';
import 'zekr_details_screen.dart';
import '../data/morning_adhkar.dart';
import '../data/evening_adhkar.dart';
import '../data/sleep_adhkar.dart';
import '../data/wakeup_adhkar.dart';
import '../data/prayer_adhkar.dart';
import '../data/post_prayer_adhkar.dart';
import '../data/tasbeeh_adhkar.dart';
import '../data/prophet_adhkar.dart';
import '../data/jawame_adhkar.dart';
import '../data/quran_adhkar.dart';
import '../data/prophets_quran_adhkar.dart';
import '../data/misc_adhkar.dart';
import '../data/athan_adhkar.dart';
import '../data/mosque_adhkar.dart';
import '../data/wudu_adhkar.dart';
import '../data/house_adhkar.dart';
import '../data/toilet_adhkar.dart';
import '../data/food_drink_adhkar.dart';
import '../data/hajj_umrah_adhkar.dart';
import '../data/quran_completion_adhkar.dart';
import '../data/prayer_virtues_adhkar.dart';
import '../data/dhikr_virtues_adhkar.dart';
import '../data/surah_virtues_adhkar.dart';
import '../data/quran_virtues_adhkar.dart';
import '../data/deceased_adhkar.dart';
import '../data/ruqyah_adhkar.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateToTab;

  const HomeScreen({super.key, this.onNavigateToTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _adhkarSectionKey = GlobalKey();
  final ValueNotifier<DateTime> _clockNotifier = ValueNotifier(DateTime.now());

  String _searchQuery = '';
  int _quoteOffset = 0;
  int _selectedCategoryIndex = 0;

  int _totalCompletions = 0;
  bool _completedToday = false;
  int _todayOnTimePrayers = 0;

  RamadanSettings _ramadanSettings = const RamadanSettings();
  RamadanContextInfo? _ramadanCtx;
  PrayerTimesDay? _todayPrayers;
  double _ramadanDailyPct = 0.0;
  double _khatmaPct = 0.0;
  int _enabledRemindersCount = 0;

  Timer? _clockTimer;

  final List<Map<String, String>> _quotes = [
    {
      'text': 'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
      'source': 'سورة الرعد - الآية 28'
    },
    {
      'text': 'فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ',
      'source': 'سورة البقرة - الآية 152'
    },
    {
      'text': 'مَثَلُ الَّذِي يَذْكُرُ رَبَّهُ وَالَّذِي لا يَذْكُرُ رَبِّهِ، مَثَلُ الحَيِّ وَالمَيِّتِ',
      'source': 'حديث شريف - رواه البخاري'
    },
    {
      'text': 'كَلِمَتَانِ خَفِيفَتَانِ عَلَى اللِّسَانِ، ثَقِيلَتَانِ فِي الْمِيزَانِ، حَبِيبَتَانِ إِلَى الرَّحْمَنِ: سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      'source': 'حديث شريف - متفق عليه'
    },
    {
      'text': 'وَالذَّاكِرِينَ اللَّهَ كَثِيرًا وَالذَّاكِرَاتِ أَعَدَّ اللَّهُ لَهُمْ مَغْفِرَةً وَأَجْرًا عَظِيمًا',
      'source': 'سورة الأحزاب - الآية 35'
    },
    {
      'text': 'أَحَبُّ الكَلامِ إلى اللهِ أرْبَعٌ: سُبْحانَ اللهِ، والْحَمْدُ لِلَّهِ، ولا إلَهَ إلَّا اللَّهُ، واللَّهُ أكْبَرُ',
      'source': 'حديث شريف - رواه مسلم'
    },
    {
      'text': 'يَا أَيُّهَا الَّذِينَ آمَنُوا اذْكُرُوا اللَّهَ ذِكْرًا كَثِيرًا * وَسَبِّحُوهُ بُكْرَةً وَأَصِيلًا',
      'source': 'سورة الأحزاب - الآيات 41-42'
    },
    {
      'text': 'سَبَقَ الْمُفَرِّدُونَ. قَالُوا: وَمَا الْمُفَرِّدُونَ يَا رَسُولَ اللهِ؟ قَالَ: الذَّاكِرُونَ اللهَ كَثِيرًا وَالذَّاكِرَاتُ',
      'source': 'حديث شريف - رواه مسلم'
    },
    {
      'text': 'لَا يَزَالُ لِسَانُكَ رَطْبًا مِنْ ذِكْرِ اللَّهِ',
      'source': 'حديث شريف - رواه الترمذي'
    },
    {
      'text': 'مَنْ قَالَ: سُبْحَانَ اللَّهِ وَبِحَمْدِهِ فِي يَوْمٍ مِائَةَ مَرَّةٍ، حُطَّتْ خَطَايَاهُ وَإِنْ كَانَتْ مِثْلَ زَبَدِ الْبَحْرِ',
      'source': 'حديث شريف - متفق عليه'
    },
  ];

  late Map<String, String> _dailyQuote;
  Timer? _quoteTimer;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    appDataRefreshNotifier.addListener(_loadProgressSummary);
    ramadanDataChangedNotifier.addListener(_loadProgressSummary);
    _updateQuote();
    _initDefaultPrayers();
    _loadProgressSummary();

    _quoteTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      _updateQuote();
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _clockNotifier.value = DateTime.now();
    });
  }

  void _initDefaultPrayers() {
    _ramadanCtx = PrayerCalculator.getRamadanContext(_ramadanSettings);
    _todayPrayers = PrayerCalculator.calculateForDate(
      DateTime.now(),
      _ramadanSettings,
      ramadanDay: _ramadanCtx?.ramadanDay,
    );
  }

  @override
  void dispose() {
    _quoteTimer?.cancel();
    _clockTimer?.cancel();
    _clockNotifier.dispose();
    _scrollController.dispose();
    appDataRefreshNotifier.removeListener(_loadProgressSummary);
    ramadanDataChangedNotifier.removeListener(_loadProgressSummary);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProgressSummary() async {
    final storage = await StorageService.getInstance();
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    RamadanSettings rSettings = _ramadanSettings;
    RamadanContextInfo rCtx = PrayerCalculator.getRamadanContext(rSettings);
    PrayerTimesDay rPrayers = PrayerCalculator.calculateForDate(
      now,
      rSettings,
      ramadanDay: rCtx.ramadanDay,
    );
    double rPct = _ramadanDailyPct;
    double kPct = _khatmaPct;
    int remindersCount = 0;
    int todayOnTime = 0;

    if (storage.getMorningEnabled()) remindersCount++;
    if (storage.getEveningEnabled()) remindersCount++;
    if (storage.getCustomEnabled()) remindersCount++;

    try {
      final db = await RamadanDatabase.getInstance();
      final results = await Future.wait<dynamic>([
        db.getSettings(),
        db.getDailyCompletionPercent(todayStr),
        db.getKhatmaPlans(),
        db.getReminders(),
        PrayerTrackerService.isEarlyRemindersEnabled(),
        PrayerTrackerService.getRecordForIso(todayStr),
      ]);
      rSettings = results[0] as RamadanSettings;
      rCtx = PrayerCalculator.getRamadanContext(rSettings);
      rPrayers = PrayerCalculator.calculateForDate(
        now,
        rSettings,
        ramadanDay: rCtx.ramadanDay,
      );
      rPct = results[1] as double;
      final khatmas = results[2] as List<KhatmaPlan>;
      final activeK =
          khatmas.where((k) => k.status == KhatmaStatus.active).firstOrNull;
      kPct = activeK?.completionPercent ?? 0.0;
      final reminders = results[3] as List<RamadanReminderConfig>;
      remindersCount += reminders.where((r) => r.enabled).length;
      if (results[4] as bool) remindersCount++;
      todayOnTime = (results[5] as DailyPrayerRecord).onTimeCount;
    } catch (_) {
      // Safe fallback when SQLite is unavailable
    }

    if (!mounted) return;
    setState(() {
      _totalCompletions = storage.getTotalCompletions();
      _completedToday = storage.getCompletionDates().contains(todayStr);
      _todayOnTimePrayers = todayOnTime;
      _ramadanSettings = rSettings;
      _ramadanCtx = rCtx;
      _todayPrayers = rPrayers;
      _ramadanDailyPct = rPct;
      _khatmaPct = kPct;
      _enabledRemindersCount = remindersCount;
    });
  }

  void _updateQuote() {
    final now = DateTime.now();
    final baseIndex = now.millisecondsSinceEpoch ~/ (1000 * 60 * 30);
    final index = (baseIndex + _quoteOffset) % _quotes.length;
    setState(() {
      _dailyQuote = _quotes[index];
    });
  }

  void _nextQuote() {
    _quoteOffset++;
    _updateQuote();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    final wasEmpty = _searchQuery.isEmpty;
    setState(() {
      _searchQuery = next;
    });
    if (wasEmpty && next.isNotEmpty && _scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(
            _scrollController.offset.clamp(0.0, 240.0),
          );
        }
      });
    }
  }

  String get _timeGreeting {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 12) {
      return 'أصبحنا وأصبح الملك لله';
    } else if (hour >= 12 && hour < 17) {
      return 'طاب يومك بذكر الله';
    } else {
      return 'أمسينا وأمسى الملك لله';
    }
  }

  void _copyQuote() {
    Clipboard.setData(
      ClipboardData(text: '${_dailyQuote['text']} (${_dailyQuote['source']})'),
    );
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(CupertinoIcons.checkmark_circle_fill, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('تم نسخ النفحة الإيمانية'),
          ],
        ),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<Map<String, dynamic>> get _allSectionCards => [
    // --- Daily Core ---
    {
      'title': 'أذكار الصباح والتسبيح',
      'subtitle': 'ابدأ وردك الصباحي بحصن الذكر',
      'icon': CupertinoIcons.sun_max_fill,
      'iconColor': AppColors.accent,
      'category': 'daily',
      'adhkarList': morningAdhkar,
    },
    {
      'title': 'أذكار المساء والتسبيح',
      'subtitle': 'اختم يومك بورد المساء والتحصين',
      'icon': CupertinoIcons.moon_stars_fill,
      'iconColor': AppColors.evening,
      'category': 'daily',
      'adhkarList': eveningAdhkar,
    },
    {
      'title': 'أذكار النوم والاسترخاء',
      'subtitle': 'ورد النوم والطمأنينة قبل المنام',
      'icon': CupertinoIcons.bed_double_fill,
      'iconColor': const Color(0xFF5A4E8C),
      'category': 'daily',
      'adhkarList': sleepAdhkar,
    },
    {
      'title': 'أذكار الاستيقاظ',
      'subtitle': 'الحمد والدعاء عند الاستيقاظ من النوم',
      'icon': CupertinoIcons.sunrise_fill,
      'iconColor': AppColors.heritageBrown,
      'category': 'daily',
      'adhkarList': wakeupAdhkar,
    },
    {
      'title': 'تسابيح وأذكار عظيمة',
      'subtitle': 'تسابيح يومية مأثورة وعظيمة الأجر',
      'icon': CupertinoIcons.sparkles,
      'iconColor': AppColors.secondary,
      'category': 'daily',
      'adhkarList': tasbeehAdhkar,
    },
    {
      'title': 'مسبحة إلكترونية',
      'subtitle': 'عداد تسبيح تفاعلي بهوية صنعانية',
      'icon': CupertinoIcons.circle_grid_hex_fill,
      'iconColor': AppColors.primary,
      'category': 'daily',
      'isTasbeehScreen': true,
    },

    // --- Prayer & Mosque ---
    {
      'title': 'أذكار وأدعية الصلاة',
      'subtitle': 'سنن وأدعية الصلاة المختلفة',
      'icon': CupertinoIcons.clock_fill,
      'iconColor': AppColors.primary,
      'category': 'prayer',
      'adhkarList': prayerAdhkar,
    },
    {
      'title': 'أذكار بعد الصلاة',
      'subtitle': 'ورد الاستغفار والتسبيح بعد السلام',
      'icon': CupertinoIcons.checkmark_seal_fill,
      'iconColor': AppColors.secondary,
      'category': 'prayer',
      'adhkarList': postPrayerAdhkar,
    },
    {
      'title': 'أذكار سماع الأذان',
      'subtitle': 'سنن وأدعية الأذان والإقامة',
      'icon': CupertinoIcons.bell_fill,
      'iconColor': AppColors.accent,
      'category': 'prayer',
      'adhkarList': athanAdhkar,
    },
    {
      'title': 'أذكار المسجد',
      'subtitle': 'أدعية الذهاب والدخول والخروج من المسجد',
      'icon': CupertinoIcons.building_2_fill,
      'iconColor': AppColors.primary,
      'category': 'prayer',
      'adhkarList': mosqueAdhkar,
    },
    {
      'title': 'أذكار الوضوء',
      'subtitle': 'أذكار ما قبل وبعد الوضوء',
      'icon': CupertinoIcons.drop_fill,
      'iconColor': const Color(0xFF286B8C),
      'category': 'prayer',
      'adhkarList': wuduAdhkar,
    },

    // --- Duas & Ruqyah ---
    {
      'title': 'الأدعية والأذكار الموثّقة (الدرر السنية)',
      'subtitle': '١٤٢ دعاءً صحيحاً وحسناً + ٣٤ ذكراً بالفضل والتدقيق',
      'icon': CupertinoIcons.checkmark_shield_fill,
      'iconColor': AppColors.success,
      'category': 'duas',
      'customCount': 176,
      'openScreen': 'verified_duas',
    },
    {
      'title': 'حصن المسلم (موثّق بالتخريج)',
      'subtitle': '١٣٣ باباً و٣٠٢ ذكراً ودعاءً بالتكرار والمصادر',
      'icon': CupertinoIcons.shield_fill,
      'iconColor': AppColors.primary,
      'category': 'duas',
      'customCount': 302,
      'openScreen': 'hisn',
    },
    {
      'title': 'أسماء الله الحسنى ومعانيها',
      'subtitle': 'الأسماء الـ ٩٩ بالأدلة القرآنية والنبوية والشرح',
      'icon': CupertinoIcons.sparkles,
      'iconColor': AppColors.accent,
      'category': 'duas',
      'customCount': 99,
      'openScreen': 'asma',
    },
    {
      'title': 'أدعية النبي ﷺ',
      'subtitle': 'الدعوات المأثورة والسنن النبوية',
      'icon': CupertinoIcons.book_fill,
      'iconColor': AppColors.heritageBrown,
      'category': 'duas',
      'adhkarList': prophetAdhkar,
    },
    {
      'title': 'جوامع الدعاء',
      'subtitle': 'أدعية جامعة للخير مأثورة وعامة',
      'icon': CupertinoIcons.layers_alt_fill,
      'iconColor': AppColors.primary,
      'category': 'duas',
      'adhkarList': jawameAdhkar,
    },
    {
      'title': 'الأدعية القرآنية',
      'subtitle': 'أدعية مأثورة من القرآن الكريم',
      'icon': CupertinoIcons.text_quote,
      'iconColor': AppColors.secondary,
      'category': 'duas',
      'adhkarList': quranAdhkar,
    },
    {
      'title': 'أدعية الأنبياء في القرآن',
      'subtitle': 'دعوات الأنبياء عليهم السلام المستجابة',
      'icon': CupertinoIcons.person_2_fill,
      'iconColor': AppColors.evening,
      'category': 'duas',
      'adhkarList': prophetsQuranAdhkar,
    },
    {
      'title': 'الرّقية الشرعية',
      'subtitle': 'الرُّقية الشرعية كاملة من القرآن والسنة',
      'icon': CupertinoIcons.shield_lefthalf_fill,
      'iconColor': AppColors.primary,
      'category': 'duas',
      'adhkarList': ruqyahAdhkar,
    },
    {
      'title': 'أدعية للميّت',
      'subtitle': 'أدعية للمتوفى والرحمة لأهله',
      'icon': CupertinoIcons.heart_fill,
      'iconColor': AppColors.heritageBrown,
      'category': 'duas',
      'adhkarList': deceasedAdhkar,
    },

    // --- Virtues & Others ---
    {
      'title': 'موسوعة الفضائل والأحاديث النبوية',
      'subtitle': '٩٧٢ حديثاً من الصحيحين والأربعين النووية والقدسية',
      'icon': CupertinoIcons.collections_solid,
      'iconColor': AppColors.primary,
      'category': 'virtues',
      'customCount': 972,
      'openScreen': 'virtues',
    },
    {
      'title': 'فضل الدعاء',
      'subtitle': 'معاني الدعاء وفضله ومكانته في السنة',
      'icon': CupertinoIcons.heart_circle_fill,
      'iconColor': AppColors.heritageBrown,
      'category': 'virtues',
      'adhkarList': prayerVirtuesAdhkar,
    },
    {
      'title': 'فضل الذكر',
      'subtitle': 'آيات وأحاديث وفضائل الذكر لابن القيم',
      'icon': CupertinoIcons.star_fill,
      'iconColor': AppColors.accent,
      'category': 'virtues',
      'adhkarList': dhikrVirtuesAdhkar,
    },
    {
      'title': 'فضائل السور',
      'subtitle': 'أحاديث في فضل سور القرآن الكريم',
      'icon': CupertinoIcons.doc_text_fill,
      'iconColor': AppColors.secondary,
      'category': 'virtues',
      'adhkarList': surahVirtuesAdhkar,
    },
    {
      'title': 'فضائل القرآن الكريم',
      'subtitle': 'آيات وأحاديث في فضل تلاوة القرآن وتدبره',
      'icon': CupertinoIcons.book_circle_fill,
      'iconColor': AppColors.primary,
      'category': 'virtues',
      'adhkarList': quranVirtuesAdhkar,
    },
    {
      'title': 'أذكار دخول وخروج المنزل',
      'subtitle': 'أدعية الدخول والخروج من البيت',
      'icon': CupertinoIcons.house_fill,
      'iconColor': AppColors.secondary,
      'category': 'virtues',
      'adhkarList': houseAdhkar,
    },
    {
      'title': 'الذكر عند الخلاء',
      'subtitle': 'أذكار الدخول والخروج من الخلاء',
      'icon': CupertinoIcons.hand_raised_fill,
      'iconColor': const Color(0xFF286B8C),
      'category': 'virtues',
      'adhkarList': toiletAdhkar,
    },
    {
      'title': 'الذكر عند الطعام والشراب',
      'subtitle': 'سنن وأدعية الطعام والشراب والضيف',
      'icon': CupertinoIcons.tray_fill,
      'iconColor': AppColors.heritageBrown,
      'category': 'virtues',
      'adhkarList': foodDrinkAdhkar,
    },
    {
      'title': 'أذكار الحج والعمرة',
      'subtitle': 'أدعية ومناسك الحج والعمرة وزيارة الحرمين',
      'icon': CupertinoIcons.compass_fill,
      'iconColor': AppColors.primary,
      'category': 'virtues',
      'adhkarList': hajjUmrahAdhkar,
    },
    {
      'title': 'دعاء ختم القرآن الكريم',
      'subtitle': 'أدعية جامعة عند ختم المصحف الشريف',
      'icon': CupertinoIcons.bookmark_fill,
      'iconColor': AppColors.secondary,
      'category': 'virtues',
      'adhkarList': quranCompletionAdhkar,
    },
    {
      'title': 'أذكار متفرقة',
      'subtitle': 'أدعية وسنن لمختلف المناسبات والأوقات',
      'icon': CupertinoIcons.square_grid_2x2_fill,
      'iconColor': const Color(0xFF5A4E8C),
      'category': 'virtues',
      'adhkarList': miscAdhkar,
    },
  ];

  List<Map<String, dynamic>> _getSearchResults() {
    if (_searchQuery.isEmpty) return [];
    final normQuery = normalizeArabic(_searchQuery);
    if (normQuery.isEmpty) return [];

    final List<Map<String, dynamic>> results = [];

    for (final section in _allSectionCards) {
      final normTitle = normalizeArabic(section['title'].toString());
      final normSubtitle = normalizeArabic(section['subtitle'].toString());

      if (normTitle.contains(normQuery) || normSubtitle.contains(normQuery)) {
        results.add(section);
        continue;
      }

      if (section['adhkarList'] != null) {
        final List<ZekrModel> list = section['adhkarList'] as List<ZekrModel>;
        String matchedSnippet = '';
        int matchedIndex = -1;

        for (int i = 0; i < list.length; i++) {
          final z = list[i];
          if (normalizeArabic(z.text).contains(normQuery)) {
            matchedIndex = i;
            final cleaned = z.text.replaceAll('\n', ' ').trim();
            matchedSnippet = cleaned.length > 72 ? '${cleaned.substring(0, 72)}...' : cleaned;
            break;
          }
        }

        if (matchedIndex >= 0) {
          results.add({
            ...section,
            'matchSnippet': matchedSnippet,
            'matchedIndex': matchedIndex,
          });
        }
      }
    }

    return results;
  }

  void _openZekrList(List<ZekrModel> list, {int initialIndex = 0}) {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => ZekrDetailsScreen(
          fullAdhkarList: list,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  void _openTasbeeh() {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(builder: (_) => const TasbeehScreen()),
    );
  }

  void _openCustomScreen(String? key) {
    final Widget screen;
    switch (key) {
      case 'asma':
        screen = const AsmaHusnaScreen();
        break;
      case 'hisn':
        screen = const HisnAlmuslimScreen();
        break;
      case 'verified_duas':
        screen = const VerifiedDuasScreen();
        break;
      case 'virtues':
        screen = const VirtuesHadithsScreen();
        break;
      default:
        return;
    }
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(builder: (_) => screen),
    );
  }

  void _openCalendar() {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(builder: (_) => const IslamicCalendarScreen()),
    );
  }

  Future<void> _quickPickCity() async {
    final selected = await SettingsScreen.showSearchableCityPicker(
      context,
      currentCityId: _ramadanSettings.cityId,
    );
    if (selected != null) {
      final updated = _ramadanSettings.copyWith(
        cityId: selected.id,
        cityName: selected.nameAr,
        latitude: selected.latitude,
        longitude: selected.longitude,
        timezoneOffset: selected.timezoneOffset,
        calculationMethod: selected.defaultMethod,
      );
      try {
        final db = await RamadanDatabase.getInstance();
        await db.saveSettings(updated);
        await RamadanNotificationService.rescheduleAll();
      } catch (_) {}
      await _loadProgressSummary();
    }
  }

  void _pushRoot(Widget screen) {
    Navigator.of(context, rootNavigator: true)
        .push(CupertinoPageRoute(builder: (_) => screen))
        .then((_) => _loadProgressSummary());
  }

  void _scrollToAdhkar() {
    final targetCtx = _adhkarSectionKey.currentContext;
    if (targetCtx != null) {
      Scrollable.ensureVisible(
        targetCtx,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else if (_scrollController.hasClients) {
      _scrollController.animateTo(
        520,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  ({String label, Duration remaining, int activePrayerIndex}) _computeCountdown(
    DateTime now,
    PrayerTimesDay prayers,
  ) {
    final season = _ramadanCtx?.activeSeason ?? ActiveSeason.yearRound;
    final isFastingSeason =
        season == ActiveSeason.ramadan || season == ActiveSeason.dhulHijjah;
    final list = <({String label, DateTime time})>[
      (label: 'الفجر', time: prayers.fajr),
      (label: 'الشروق', time: prayers.sunrise),
      (label: 'الظهر', time: prayers.dhuhr),
      (label: 'العصر', time: prayers.asr),
      (label: 'المغرب', time: prayers.maghrib),
      (label: 'العشاء', time: prayers.isha),
    ];

    for (int i = 0; i < list.length; i++) {
      if (now.isBefore(list[i].time)) {
        final label = (isFastingSeason && i == 4)
            ? 'متبقي على الإفطار'
            : (isFastingSeason && i == 0)
                ? 'متبقي على الفجر'
                : 'متبقي على ${list[i].label}';
        return (
          label: label,
          remaining: list[i].time.difference(now),
          activePrayerIndex: i,
        );
      }
    }

    final tomorrowFajr = prayers.fajr.add(const Duration(days: 1));
    return (
      label: 'متبقي على الفجر',
      remaining: tomorrowFajr.difference(now),
      activePrayerIndex: 0,
    );
  }

  static String _shortPrayerTime(DateTime dt) {
    final h = dt.hour;
    final m = dt.minute.toString().padLeft(2, '0');
    final displayH = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$displayH:$m';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final searchResults = _getSearchResults();
    final now = DateTime.now();
    final hijri = _ramadanCtx?.adjustedHijri ?? HijriDate.fromGregorian(now);
    final prayers = _todayPrayers ??
        PrayerCalculator.calculateForDate(now, _ramadanSettings);
    final topPad = MediaQuery.paddingOf(context).top;
    final activeSeason = _ramadanCtx?.activeSeason ?? ActiveSeason.yearRound;
    final inRamadan = activeSeason == ActiveSeason.ramadan;
    final inDhulHijjah = activeSeason == ActiveSeason.dhulHijjah;

    final String heroTitle;
    final String heroSubtitle;
    if (inRamadan) {
      heroTitle = 'رمضان كريم';
      heroSubtitle = 'تقبل الله منا ومنكم';
    } else if (inDhulHijjah) {
      if (_ramadanCtx?.isAdhaEidWindow == true) {
        heroTitle = 'عيد أضحى مبارك';
        heroSubtitle = 'تقبل الله منا ومنكم';
      } else if (_ramadanCtx?.isArafahDay == true) {
        heroTitle = 'يوم عرفة';
        heroSubtitle = 'خير الدعاء دعاء يوم عرفة';
      } else {
        heroTitle = 'عشر ذي الحجة';
        heroSubtitle = 'خير أيام الدنيا عند الله';
      }
    } else {
      heroTitle = 'زاد الذاكر';
      heroSubtitle = _timeGreeting;
    }

    final String progressCardTitle = inRamadan
        ? 'إنجازك في رمضان'
        : (inDhulHijjah ? 'إنجازك في العشر' : 'إنجازك اليومي');

    // Combined daily achievement percentage for ring gauge (real independent metrics)
    final double prayerShare = (_todayOnTimePrayers / 5.0).clamp(0.0, 1.0);
    final double basePct =
        (((_khatmaPct > 0 ? 1.0 : 0.0) +
                (_completedToday ? 1.0 : 0.0) +
                prayerShare) /
            3.0)
            .clamp(0.0, 1.0);
    final achievementPct = inRamadan && _ramadanDailyPct > 0
        ? _ramadanDailyPct
        : basePct;

    final formattedGregorian = HijriDate.formatGregorian(now);
    final gregParts = formattedGregorian.split('،');
    final weekdayName = gregParts.isNotEmpty ? gregParts.first.trim() : '';
    final dateOnlyGreg =
        gregParts.length > 1 ? gregParts.sublist(1).join('،').trim() : formattedGregorian;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            /// ── 1. Full-Bleed Sana'a Architectural Twilight Hero ──
            SliverToBoxAdapter(
              child: SizedBox(
                height: 254 + topPad,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      bottom: 18,
                      child: ClipPath(
                        clipper: const SanaaHeroArchClipper(archRise: 24),
                        child: CustomPaint(
                          painter: SanaaHomeSkylinePainter(isDark: isDark),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),

                    /// Top Controls (Unified Notifications Bell + Centered Yemeni City Pill)
                    Positioned(
                      top: topPad + 6,
                      left: 14,
                      right: 14,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => _pushRoot(const RemindersScreen()),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.22),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.goldLight.withValues(alpha: 0.35),
                                      width: 0.7,
                                    ),
                                  ),
                                  child: const Icon(
                                    CupertinoIcons.bell,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                if (_enabledRemindersCount > 0)
                                  Positioned(
                                    top: -2,
                                    right: -2,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.terracotta,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.white, width: 1),
                                      ),
                                      child: Text(
                                        '$_enabledRemindersCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: _quickPickCity,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.24),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.goldLight.withValues(alpha: 0.40),
                                  width: 0.7,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    CupertinoIcons.location_solid,
                                    color: AppColors.goldLight,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _ramadanSettings.cityName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 36),
                        ],
                      ),
                    ),

                    /// Hero Title & Greeting (aligned over right sky above countdown)
                    Positioned(
                      top: topPad + 36,
                      right: 22,
                      width: 214,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            heroTitle,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFF5DA95),
                              height: 1.15,
                              shadows: [
                                Shadow(
                                  color: Color(0x66000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            heroSubtitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.90),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 22,
                                height: 1,
                                color: AppColors.goldLight.withValues(alpha: 0.55),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5),
                                child: Icon(
                                  CupertinoIcons.rhombus_fill,
                                  size: 6,
                                  color: AppColors.goldLight.withValues(alpha: 0.8),
                                ),
                              ),
                              Container(
                                width: 22,
                                height: 1,
                                color: AppColors.goldLight.withValues(alpha: 0.55),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    /// Floating Parchment Countdown Box on the right under title (houses stay clear on left)
                    Positioned(
                      right: 16,
                      bottom: 0,
                      child: ValueListenableBuilder<DateTime>(
                        valueListenable: _clockNotifier,
                        builder: (context, currentNow, _) {
                          final info = _computeCountdown(currentNow, prayers);
                          final formatted = PrayerCalculator.formatCountdown(info.remaining);
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 214,
                                padding: const EdgeInsets.fromLTRB(26, 10, 16, 10),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkSurface
                                      : const Color(0xFFFBF7EF),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: goldAccent.withValues(alpha: 0.55),
                                    width: 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.14),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      info.label,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? AppColors.darkGold
                                            : AppColors.heritageBrown,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        formatted,
                                        style: TextStyle(
                                          fontSize: 25,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.0,
                                          height: 1.15,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                        children: ['ساعة', 'دقيقة', 'ثانية'].map((u) {
                                          return Text(
                                            u,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              color: isDark
                                                  ? AppColors.darkTextSecondary
                                                  : AppColors.textSecondary,
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                left: -4,
                                top: -18,
                                child: SizedBox(
                                  width: 30,
                                  height: 66,
                                  child: CustomPaint(
                                    painter: SanaaMiniLanternPainter(
                                      metalColor: goldAccent,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            /// ── 2. Date Bar (Hijri | Gregorian) ──
            SliverToBoxAdapter(
              child: GestureDetector(
                onTap: _openCalendar,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.calendar,
                        size: 16,
                        color: isDark ? AppColors.darkGold : AppColors.primary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          '$weekdayName ${hijri.formatted}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                      ),
                      Text(
                        dateOnlyGreg,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (_searchQuery.isEmpty) ...[
              /// ── 3. 6-Column Prayer Times Strip ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: ValueListenableBuilder<DateTime>(
                    valueListenable: _clockNotifier,
                    builder: (context, currentNow, _) {
                      final info = _computeCountdown(currentNow, prayers);
                      final entries = [
                        ('الفجر', prayers.fajr, CupertinoIcons.sunrise),
                        ('الشروق', prayers.sunrise, CupertinoIcons.sun_haze),
                        ('الظهر', prayers.dhuhr, CupertinoIcons.sun_max),
                        ('العصر', prayers.asr, CupertinoIcons.sun_dust),
                        ('المغرب', prayers.maghrib, CupertinoIcons.sunset),
                        ('العشاء', prayers.isha, CupertinoIcons.moon_stars),
                      ];

                      return GestureDetector(
                        onTap: () => _pushRoot(
                          const RamadanImsakiyahScreen(
                            initialCurrentMonth: true,
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.border,
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            children: List.generate(entries.length, (i) {
                              final item = entries[i];
                              final isActive = i == info.activePrayerIndex;
                              return Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? (isDark
                                            ? AppColors.darkGold.withValues(alpha: 0.22)
                                            : const Color(0xFFEBD8B8))
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        item.$3,
                                        size: 14,
                                        color: isActive
                                            ? (isDark ? AppColors.darkGold : AppColors.primaryDark)
                                            : (isDark
                                                ? AppColors.darkTextSecondary
                                                : AppColors.primary),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        item.$1,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                                          color: isActive
                                              ? (isDark
                                                  ? AppColors.darkTextPrimary
                                                  : AppColors.primaryDark)
                                              : (isDark
                                                  ? AppColors.darkTextSecondary
                                                  : AppColors.textSecondary),
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        _shortPrayerTime(item.$2),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              /// ── 4. Daily / Ramadan Achievement Progress Card ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: GestureDetector(
                    onTap: () => widget.onNavigateToTab?.call(3),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFFBF7EF),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: goldAccent.withValues(alpha: 0.40),
                            width: 0.8,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: 112,
                              child: Opacity(
                                opacity: isDark ? 0.45 : 0.72,
                                child: CustomPaint(
                                  painter: SanaaCardSilhouettePainter(
                                    wallColor: isDark
                                        ? AppColors.darkGold
                                        : const Color(0xFFA77A57),
                                    trimColor: isDark
                                        ? AppColors.darkSurface
                                        : const Color(0xFFFDFBF6),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              CupertinoIcons.rosette,
                                              size: 18,
                                              color: goldAccent,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                progressCardTitle,
                                                style: TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w900,
                                                  color: isDark
                                                      ? AppColors.darkTextPrimary
                                                      : AppColors.textPrimary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        _HabitCheckLine(
                                          label: 'قراءة القرآن والختمة',
                                          checked: _khatmaPct > 0,
                                          isDark: isDark,
                                        ),
                                        const SizedBox(height: 4),
                                        _HabitCheckLine(
                                          label: _totalCompletions > 0
                                              ? 'الأذكار اليومية ($_totalCompletions مكتمل)'
                                              : 'الأذكار اليومية',
                                          checked: _completedToday,
                                          isDark: isDark,
                                        ),
                                        const SizedBox(height: 4),
                                        _HabitCheckLine(
                                          label: 'الصلاة في وقتها ($_todayOnTimePrayers/٥)',
                                          checked: _todayOnTimePrayers >= 5,
                                          isDark: isDark,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 74,
                                    height: 74,
                                    child: CustomPaint(
                                      painter: SanaaProgressRingPainter(
                                        progress: achievementPct,
                                        activeColor: isDark
                                            ? AppColors.secondary
                                            : AppColors.primary,
                                        trackColor: isDark
                                            ? AppColors.darkBorder
                                            : const Color(0xFFE5DAC7),
                                        strokeWidth: 8.0,
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${(achievementPct * 100).round()}%',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w900,
                                            color: isDark
                                                ? AppColors.darkTextPrimary
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 72),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              /// ── 5. 3x2 Heritage Feature Grid (Adaptive by Active Season, Zero Tab Duplication) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _HeritageGridCard(
                            label: 'القرآن الكريم',
                            icon: CupertinoIcons.book_fill,
                            color: AppColors.accent,
                            onTap: () => _pushRoot(const QuranHubScreen()),
                          ),
                          const SizedBox(width: 8),
                          _HeritageGridCard(
                            label: inRamadan
                                ? 'الختمة الرمضانية'
                                : (inDhulHijjah ? 'ختمة العشر' : 'ختمة القرآن'),
                            icon: CupertinoIcons.bookmark_fill,
                            color: AppColors.primary,
                            onTap: () => _pushRoot(const RamadanKhatmaScreen()),
                          ),
                          const SizedBox(width: 8),
                          if (inRamadan)
                            _HeritageGridCard(
                              label: 'متابعة الصيام',
                              icon: CupertinoIcons.calendar_today,
                              color: AppColors.secondary,
                              onTap: () => _pushRoot(const RamadanFastingScreen()),
                            )
                          else if (inDhulHijjah)
                            _HeritageGridCard(
                              label: 'عشر ذي الحجة',
                              icon: CupertinoIcons.sparkles,
                              color: AppColors.secondary,
                              onTap: () => widget.onNavigateToTab?.call(1),
                            )
                          else
                            _HeritageGridCard(
                              label: 'المواقيت والقبلة',
                              icon: CupertinoIcons.compass_fill,
                              color: AppColors.secondary,
                              onTap: () =>
                                  _pushRoot(const QiblaCompassScreen()),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _HeritageGridCard(
                            label: 'الأذكار المفضلة',
                            icon: CupertinoIcons.heart_fill,
                            color: AppColors.primary,
                            onTap: () => _pushRoot(
                              FavoritesScreen(
                                onBrowseHome: () {
                                  Navigator.pop(context);
                                  _scrollToAdhkar();
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (inRamadan)
                            _HeritageGridCard(
                              label: 'التراويح والقيام',
                              icon: CupertinoIcons.moon_stars_fill,
                              color: AppColors.evening,
                              onTap: () => _pushRoot(
                                  const RamadanWorshipScreen(initialTab: 1)),
                            )
                          else
                            _HeritageGridCard(
                              label: 'التقويم الهجري',
                              icon: CupertinoIcons.calendar,
                              color: AppColors.evening,
                              onTap: _openCalendar,
                            ),
                          const SizedBox(width: 8),
                          _HeritageGridCard(
                            label: inDhulHijjah
                                ? 'الأضحية والصدقة'
                                : 'الصدقة والزكاة',
                            icon: CupertinoIcons.gift_fill,
                            color: AppColors.heritageBrown,
                            onTap: () => _pushRoot(const RamadanCharityScreen()),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              /// ── 6. Dua of the Day / Spiritual Quote Banner ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          if (inRamadan) {
                            _pushRoot(const RamadanAdhkarQiblaScreen());
                          } else {
                            _openZekrList(jawameAdhkar);
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isDark
                                  ? const [Color(0xFF103026), Color(0xFF0A2019)]
                                  : const [Color(0xFF103A2E), Color(0xFF1D5846)],
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: goldAccent.withValues(alpha: 0.45),
                              width: 0.85,
                            ),
                          ),
                          child: Stack(
                            children: [
                              YemeniQamariyaBackdrop(
                                color: AppColors.goldLight,
                                opacity: isDark ? 0.08 : 0.11,
                              ),
                              Positioned(
                                right: 8,
                                top: 2,
                                bottom: 2,
                                child: SizedBox(
                                  width: 34,
                                  child: CustomPaint(
                                    painter: SanaaMiniLanternPainter(
                                      metalColor: AppColors.goldLight,
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(14, 13, 48, 13),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                'دعاء اليوم',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.goldLight,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              GestureDetector(
                                                onTap: _nextQuote,
                                                child: Icon(
                                                  CupertinoIcons.refresh,
                                                  size: 13,
                                                  color: Colors.white.withValues(alpha: 0.78),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              GestureDetector(
                                                onTap: _copyQuote,
                                                child: Icon(
                                                  CupertinoIcons.doc_on_doc,
                                                  size: 13,
                                                  color: Colors.white.withValues(alpha: 0.78),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              GestureDetector(
                                                onTap: () {
                                                  showShareCardPreviewSheet(
                                                    context: context,
                                                    title: 'مشاركة نفحة إيمانية',
                                                    fileName: 'daily_ayah_dua',
                                                    shareMessage:
                                                        '«${_dailyQuote['text']!}» — ${_dailyQuote['source']!}',
                                                    cardContent: SanaaShareCardFrame(
                                                      badge:
                                                          'نفحة اليوم • ${_ramadanSettings.cityName}',
                                                      headline: _dailyQuote['source']!,
                                                      body: '« ${_dailyQuote['text']!} »',
                                                      footer: 'زاد الذاكر — أذكار المسلم',
                                                    ),
                                                  );
                                                },
                                                child: Icon(
                                                  CupertinoIcons.share,
                                                  size: 13,
                                                  color: Colors.white.withValues(alpha: 0.78),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '« ${_dailyQuote['text']!} »',
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                              height: 1.5,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.55),
                                          width: 1,
                                        ),
                                      ),
                                      child: const Icon(
                                        CupertinoIcons.chevron_back,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],

            /// ── Adhkar Search & Categories ──
            SliverToBoxAdapter(
              key: _adhkarSectionKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _searchQuery.isNotEmpty
                              ? goldAccent
                              : (isDark ? AppColors.darkBorder : AppColors.border),
                          width: 0.8,
                        ),
                      ),
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'ابحث عن ذكر أو دعاء أو قسم (بدون تشكيل)...',
                          hintStyle: TextStyle(
                            fontSize: 12.5,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                          prefixIcon: Icon(
                            CupertinoIcons.search,
                            size: 18,
                            color: _searchQuery.isNotEmpty
                                ? AppColors.primary
                                : (isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary),
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    CupertinoIcons.clear_thick_circled,
                                    size: 17,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    FocusScope.of(context).unfocus();
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            /// ── Sana'a Heritage Sliding Segmented Control for Categories ──
            if (_searchQuery.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SanaaSegmentedControl<int>(
                    groupValue: _selectedCategoryIndex,
                    onChanged: (val) => setState(() => _selectedCategoryIndex = val),
                    options: const [
                      SanaaSegmentOption(
                        value: 0,
                        label: 'اليومية',
                        icon: CupertinoIcons.sun_max_fill,
                      ),
                      SanaaSegmentOption(
                        value: 1,
                        label: 'الصلاة',
                        icon: CupertinoIcons.clock_fill,
                      ),
                      SanaaSegmentOption(
                        value: 2,
                        label: 'الأدعية',
                        icon: CupertinoIcons.book_fill,
                      ),
                      SanaaSegmentOption(
                        value: 3,
                        label: 'الفضائل',
                        icon: CupertinoIcons.star_fill,
                      ),
                    ],
                  ),
                ),
              ),

            /// ── Sections List / Search Results ──
            if (_searchQuery.isNotEmpty)
              _buildSearchSliver(searchResults, isDark)
            else
              _buildCategorySliver(),

            /// Bottom clearance for floating Liquid Glass tab bar
            SliverToBoxAdapter(
              child: SizedBox(height: iosTabBarBottomInset(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySliver() {
    final String categoryKey;
    switch (_selectedCategoryIndex) {
      case 0:
        categoryKey = 'daily';
        break;
      case 1:
        categoryKey = 'prayer';
        break;
      case 2:
        categoryKey = 'duas';
        break;
      case 3:
      default:
        categoryKey = 'virtues';
        break;
    }

    final cards = _allSectionCards.where((c) => c['category'] == categoryKey).toList();

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      sliver: SliverList.builder(
        itemCount: cards.length,
        itemBuilder: (context, index) {
          final card = cards[index];
          final adhkarList = card['adhkarList'] as List<ZekrModel>?;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              title: card['title'] as String,
              subtitle: card['subtitle'] as String,
              icon: card['icon'] as IconData,
              iconColor: card['iconColor'] as Color,
              itemCount: (card['customCount'] as int?) ?? adhkarList?.length,
              onTap: () {
                if (card['openScreen'] != null) {
                  _openCustomScreen(card['openScreen'] as String?);
                } else if (card['isTasbeehScreen'] == true) {
                  _openTasbeeh();
                } else if (adhkarList != null) {
                  _openZekrList(adhkarList);
                }
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchSliver(List<Map<String, dynamic>> results, bool isDark) {
    if (results.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: Column(
            children: [
              YemeniStarBadge(
                size: 72,
                fillColor: (isDark ? AppColors.darkGold : AppColors.accent).withValues(alpha: 0.1),
                borderColor: (isDark ? AppColors.darkGold : AppColors.accent).withValues(alpha: 0.5),
                child: Icon(
                  CupertinoIcons.search,
                  size: 30,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'لا توجد نتائج بحث مطابقة',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'جرّب البحث بكلمة أقصر أو مختلفة من متن الذكر أو اسم القسم.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      sliver: SliverList.builder(
        itemCount: results.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10, right: 4),
              child: Text(
                'نتائج البحث (${results.length})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                ),
              ),
            );
          }

          final card = results[index - 1];
          final adhkarList = card['adhkarList'] as List<ZekrModel>?;
          final matchSnippet = card['matchSnippet'] as String?;
          final matchedIndex = (card['matchedIndex'] as int?) ?? 0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              title: card['title'] as String,
              subtitle: card['subtitle'] as String,
              icon: card['icon'] as IconData,
              iconColor: card['iconColor'] as Color,
              itemCount: (card['customCount'] as int?) ?? adhkarList?.length,
              matchSnippet: matchSnippet,
              onTap: () {
                if (card['openScreen'] != null) {
                  _openCustomScreen(card['openScreen'] as String?);
                } else if (card['isTasbeehScreen'] == true) {
                  _openTasbeeh();
                } else if (adhkarList != null) {
                  _openZekrList(adhkarList, initialIndex: matchedIndex);
                }
              },
            ),
          );
        },
      ),
    );
  }
}

class _HabitCheckLine extends StatelessWidget {
  final String label;
  final bool checked;
  final bool isDark;

  const _HabitCheckLine({
    required this.label,
    required this.checked,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          checked ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
          size: 14,
          color: checked
              ? (isDark ? AppColors.darkGold : AppColors.primary)
              : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _HeritageGridCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HeritageGridCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Material(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.border,
                width: 0.7,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
