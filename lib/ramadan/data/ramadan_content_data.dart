import '../models/ramadan_models.dart';

class RamadanContentData {
  static const List<CityPreset> cities = [
    // ── جميع المحافظات والمدن اليمنية (22 محافظة) ──
    CityPreset(
      id: 'sanaa',
      nameAr: 'صنعاء',
      countryAr: 'اليمن',
      latitude: 15.3694,
      longitude: 44.1910,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'aden',
      nameAr: 'عدن',
      countryAr: 'اليمن',
      latitude: 12.7855,
      longitude: 45.0187,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'taiz',
      nameAr: 'تعز',
      countryAr: 'اليمن',
      latitude: 13.5789,
      longitude: 44.0219,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'ibb',
      nameAr: 'إب',
      countryAr: 'اليمن',
      latitude: 13.9667,
      longitude: 44.1833,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'hodeidah',
      nameAr: 'الحديدة',
      countryAr: 'اليمن',
      latitude: 14.7979,
      longitude: 42.9545,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'mukalla',
      nameAr: 'المكلا (حضرموت)',
      countryAr: 'اليمن',
      latitude: 14.5425,
      longitude: 49.1242,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'seiyun',
      nameAr: 'سيئون (وادي حضرموت)',
      countryAr: 'اليمن',
      latitude: 15.9432,
      longitude: 48.7872,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'dhamar',
      nameAr: 'ذمار',
      countryAr: 'اليمن',
      latitude: 14.5427,
      longitude: 44.4051,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'marib',
      nameAr: 'مأرب',
      countryAr: 'اليمن',
      latitude: 15.4622,
      longitude: 45.3258,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'hajjah',
      nameAr: 'حجة',
      countryAr: 'اليمن',
      latitude: 15.6917,
      longitude: 43.6028,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'amran',
      nameAr: 'عمران',
      countryAr: 'اليمن',
      latitude: 15.6594,
      longitude: 43.9439,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'saada',
      nameAr: 'صعدة',
      countryAr: 'اليمن',
      latitude: 16.9402,
      longitude: 43.7639,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'al_bayda',
      nameAr: 'البيضاء',
      countryAr: 'اليمن',
      latitude: 13.9852,
      longitude: 45.5727,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'al_dhale',
      nameAr: 'الضالع',
      countryAr: 'اليمن',
      latitude: 13.6957,
      longitude: 44.7314,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'lahj',
      nameAr: 'لحج (الحوطة)',
      countryAr: 'اليمن',
      latitude: 13.0567,
      longitude: 44.8819,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'abyan',
      nameAr: 'أبين (زنجبار)',
      countryAr: 'اليمن',
      latitude: 13.1287,
      longitude: 45.3806,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'shabwah',
      nameAr: 'شبوة (عتق)',
      countryAr: 'اليمن',
      latitude: 14.5377,
      longitude: 46.8319,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'al_mahrah',
      nameAr: 'المهرة (الغيضة)',
      countryAr: 'اليمن',
      latitude: 16.2079,
      longitude: 52.1760,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'al_mahwit',
      nameAr: 'المحويت',
      countryAr: 'اليمن',
      latitude: 15.4701,
      longitude: 43.5448,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'raymah',
      nameAr: 'ريمة (الجبين)',
      countryAr: 'اليمن',
      latitude: 14.6828,
      longitude: 43.7131,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'al_jawf',
      nameAr: 'الجوف (الحزم)',
      countryAr: 'اليمن',
      latitude: 16.1667,
      longitude: 44.7667,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'socotra',
      nameAr: 'سقطرى (حديبو)',
      countryAr: 'اليمن',
      latitude: 12.6486,
      longitude: 54.0189,
      timezoneOffset: 3.0,
    ),
    // ── مدن عربية وإسلامية ──
    CityPreset(
      id: 'makkah',
      nameAr: 'مكة المكرمة',
      countryAr: 'السعودية',
      latitude: 21.3891,
      longitude: 39.8579,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'madinah',
      nameAr: 'المدينة المنورة',
      countryAr: 'السعودية',
      latitude: 24.5247,
      longitude: 39.5692,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'riyadh',
      nameAr: 'الرياض',
      countryAr: 'السعودية',
      latitude: 24.7136,
      longitude: 46.6753,
      timezoneOffset: 3.0,
    ),
    CityPreset(
      id: 'cairo',
      nameAr: 'القاهرة',
      countryAr: 'مصر',
      latitude: 30.0444,
      longitude: 31.2357,
      timezoneOffset: 2.0,
      defaultMethod: 'egypt',
    ),
    CityPreset(
      id: 'dubai',
      nameAr: 'دبي',
      countryAr: 'الإمارات',
      latitude: 25.2048,
      longitude: 55.2708,
      timezoneOffset: 4.0,
      defaultMethod: 'gulf',
    ),
    CityPreset(
      id: 'doha',
      nameAr: 'الدوحة',
      countryAr: 'قطر',
      latitude: 25.2854,
      longitude: 51.5310,
      timezoneOffset: 3.0,
      defaultMethod: 'gulf',
    ),
    CityPreset(
      id: 'amman',
      nameAr: 'عمّان',
      countryAr: 'الأردن',
      latitude: 31.9454,
      longitude: 35.9284,
      timezoneOffset: 3.0,
      defaultMethod: 'mwl',
    ),
  ];

  static const Map<String, String> calculationMethodNames = {
    'umm_al_qura': 'أم القرى (مكة المكرمة)',
    'mwl': 'رابطة العالم الإسلامي',
    'egypt': 'الهيئة المصرية العامة للمساحة',
    'karachi': 'جامعة العلوم الإسلامية (كراتشي)',
    'isna': 'الجمعية الإسلامية بأمريكا الشمالية',
    'gulf': 'تقويم الخليج',
  };

  static const List<WorshipGoalItem> defaultWorshipGoals = [
    WorshipGoalItem(key: 'fajr', title: 'صلاة الفجر في وقتها', category: 'الصلاة', targetCount: 1, sortOrder: 1),
    WorshipGoalItem(key: 'morning_adhkar', title: 'أذكار الصباح', category: 'الأذكار', targetCount: 1, sortOrder: 2),
    WorshipGoalItem(key: 'quran', title: 'ورد القرآن الكريم', category: 'القرآن', targetCount: 1, sortOrder: 3),
    WorshipGoalItem(key: 'dhuhr', title: 'صلاة الظهر', category: 'الصلاة', targetCount: 1, sortOrder: 4),
    WorshipGoalItem(key: 'asr', title: 'صلاة العصر', category: 'الصلاة', targetCount: 1, sortOrder: 5),
    WorshipGoalItem(key: 'maghrib', title: 'صلاة المغرب', category: 'الصلاة', targetCount: 1, sortOrder: 6),
    WorshipGoalItem(key: 'evening_adhkar', title: 'أذكار المساء', category: 'الأذكار', targetCount: 1, sortOrder: 7),
    WorshipGoalItem(key: 'isha', title: 'صلاة العشاء', category: 'الصلاة', targetCount: 1, sortOrder: 8),
    WorshipGoalItem(key: 'iftar_saem', title: 'إفطار صائم / خدمة الأسرة', category: 'الإحسان', targetCount: 1, sortOrder: 9),
    WorshipGoalItem(key: 'tarawih', title: 'صلاة التراويح', category: 'القيام', targetCount: 1, sortOrder: 10),
    WorshipGoalItem(key: 'qiyam', title: 'قيام الليل', category: 'القيام', targetCount: 1, sortOrder: 11),
    WorshipGoalItem(key: 'witr', title: 'صلاة الوتر', category: 'القيام', targetCount: 1, sortOrder: 12),
    WorshipGoalItem(key: 'dua_istighfar', title: 'الدعاء والاستغفار', category: 'الذكر', targetCount: 1, sortOrder: 13),
    WorshipGoalItem(key: 'sadaqah', title: 'الصدقة اليومية', category: 'الإحسان', targetCount: 1, sortOrder: 14),
    WorshipGoalItem(key: 'silat_rahm', title: 'صلة الرحم', category: 'الإحسان', targetCount: 1, sortOrder: 15),
  ];

  static const List<RamadanChallengeItem> defaultChallenges = [
    RamadanChallengeItem(id: 'ch_quran', title: 'قراءة ورد القرآن يومياً', targetDays: 30),
    RamadanChallengeItem(id: 'ch_adhkar', title: 'المحافظة على أذكار الصباح والمساء', targetDays: 30),
    RamadanChallengeItem(id: 'ch_sadaqah', title: 'صدقة يومية ولو بالقليل', targetDays: 30),
    RamadanChallengeItem(id: 'ch_qiyam', title: 'المحافظة على قيام الليل والوتر', targetDays: 30),
    RamadanChallengeItem(id: 'ch_dua', title: 'دعاء واستغفار قبل الإفطار وفي السحر', targetDays: 30),
  ];

  static const List<RamadanReminderConfig> defaultReminders = [
    RamadanReminderConfig(
      key: 'suhoor',
      title: 'تذكير السحور',
      description: 'تنبيه قبل أذان الفجر للاستيقاظ للسحور',
      offsetMinutes: 45,
      isRelativeToPrayer: true,
    ),
    RamadanReminderConfig(
      key: 'imsak',
      title: 'تنبيه الإمساك الاحتياطي',
      description: 'تنبيه قبل الفجر بالمدة المحددة في الإعدادات',
      offsetMinutes: 10,
      isRelativeToPrayer: true,
    ),
    RamadanReminderConfig(
      key: 'fajr',
      title: 'تنبيه دخول الفجر',
      description: 'تنبيه عند وقت أذان الفجر وبدء الصيام',
      offsetMinutes: 0,
      isRelativeToPrayer: true,
    ),
    RamadanReminderConfig(
      key: 'pre_iftar',
      title: 'تنبيه قبل الإفطار',
      description: 'تذكير بالدعاء والاستعداد للإفطار قبل المغرب',
      offsetMinutes: 15,
      isRelativeToPrayer: true,
    ),
    RamadanReminderConfig(
      key: 'maghrib',
      title: 'تنبيه دخول المغرب (الإفطار)',
      description: 'تنبيه عند غروب الشمس ودخول وقت الإفطار',
      offsetMinutes: 0,
      isRelativeToPrayer: true,
    ),
    RamadanReminderConfig(
      key: 'quran_wird',
      title: 'تذكير ورد القرآن (صباحاً)',
      description: 'تذكير يومي صباحي بقراءة ورد الختمة',
      offsetMinutes: 6 * 60, // 6:00 AM
      isRelativeToPrayer: false,
    ),
    RamadanReminderConfig(
      key: 'quran_wird_evening',
      title: 'تذكير ورد القرآن (مساءً)',
      description: 'تذكير يومي مسائي بقراءة ورد الختمة',
      offsetMinutes: 17 * 60, // 5:00 PM
      isRelativeToPrayer: false,
    ),
    RamadanReminderConfig(
      key: 'tarawih_qiyam',
      title: 'تذكير التراويح والقيام والوتر',
      description: 'تذكير مسائي بأداء التراويح أو قيام الليل',
      offsetMinutes: 20 * 60 + 30, // 8:30 PM
      isRelativeToPrayer: false,
    ),
    RamadanReminderConfig(
      key: 'charity',
      title: 'تذكير الصدقة اليومية',
      description: 'ابدأ يومك بصدقة — تذكير يومي بالإنفاق والصدقة',
      offsetMinutes: 7 * 60, // 7:00 AM
      isRelativeToPrayer: false,
    ),
    RamadanReminderConfig(
      key: 'fasting_log',
      title: 'تذكير تسجيل الصيام والعبادات',
      description: 'تذكير مسائي بتوثيق يومك في السجل',
      offsetMinutes: 21 * 60 + 30, // 9:30 PM
      isRelativeToPrayer: false,
    ),
    RamadanReminderConfig(
      key: 'last_ten',
      title: 'تذكير الاجتهاد في العشر الأواخر',
      description: 'تنبيه خاص في الليالي العشر الأواخر وتحري ليلة القدر',
      offsetMinutes: 23 * 60, // 11:00 PM
      isRelativeToPrayer: false,
    ),
    RamadanReminderConfig(
      key: 'zakat_fitr',
      title: 'تذكير زكاة الفطر',
      description: 'تذكير بإخراج زكاة الفطر قبل الخروج لصلاة عيد الفطر',
      offsetMinutes: 4 * 60, // 4:00 AM
      isRelativeToPrayer: false,
    ),
  ];

  static const List<RamadanDuaItem> ramadanDuas = [
    RamadanDuaItem(
      id: 'iftar_1',
      category: 'iftar',
      title: 'دعاء الإفطار الثابت',
      text: 'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ',
      source: 'سنن أبي داود (2357)',
      grade: 'حسنه الألباني',
      note: 'يُقال بعد الإفطار؛ أما صيغة «اللهم لك صمت...» ففي إسنادها ضعف ولذا قُدِّم الثابت الصحيح.',
    ),
    RamadanDuaItem(
      id: 'iftar_2',
      category: 'iftar',
      title: 'دعاء استضافة المفطرين',
      text: 'أَفْطَرَ عِنْدَكُمُ الصَّائِمُونَ، وَأَكَلَ طَعَامَكُمُ الْأَبْرَارُ، وَصَلَّتْ عَلَيْكُمُ الْمَلَائِكَةُ',
      source: 'سنن أبي داود (3854)',
      grade: 'صحيح',
    ),
    RamadanDuaItem(
      id: 'suhoor_1',
      category: 'suhoor',
      title: 'تسمية الله وحمدُه عند السحور',
      text: 'بِسْمِ اللَّهِ (في أول الطعام) — الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
      source: 'سنن الترمذي (3458) وأبو داود (4023)',
      grade: 'حسن',
      note: 'لم يثبت ذكر مخصوص مقيد بالسحور دون سائر الطعام، وإنما يُشرع عند السحور ما يُشرع عند الطعام والاستغفار بالأسحار.',
    ),
    RamadanDuaItem(
      id: 'laylat_qadr_1',
      category: 'laylat_qadr',
      title: 'دعاء ليلة القدر والعشر الأواخر',
      text: 'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
      source: 'سنن الترمذي (3513) وابن ماجه (3850)',
      grade: 'صحيح',
      recommendedRepeat: 3,
      note: 'سألت أم المؤمنين عائشة رضي الله عنها النبي ﷺ: إن علمتُ أي ليلة ليلة القدر ما أقول فيها؟ فأرشدها إلى هذا الدعاء.',
    ),
    RamadanDuaItem(
      id: 'qiyam_1',
      category: 'qiyam',
      title: 'دعاء الاستفتاح في قيام الليل',
      text: 'اللَّهُمَّ رَبَّ جِبْرَائِيلَ وَمِيكَائِيلَ وَإِسْرَافِيلَ، فَاطِرَ السَّمَاوَاتِ وَالْأَرْضِ، عَالِمَ الْغَيْبِ وَالشَّهَادَةِ، أَنْتَ تَحْكُمُ بَيْنَ عِبَادِكَ فِيمَا كَانُوا فِيهِ يَخْتَلِفُونَ، اهْدِنِي لِمَا اخْتُلِفَ فِيهِ مِنَ الْحَقِّ بِإِذْنِكَ، إِنَّكَ تَهْدِي مَنْ تَشَاءُ إِلَى صِرَاطٍ مُسْتَقِيمٍ',
      source: 'صحيح مسلم (770)',
      grade: 'صحيح',
    ),
    RamadanDuaItem(
      id: 'qiyam_2',
      category: 'qiyam',
      title: 'دعاء قنوت الوتر',
      text: 'اللَّهُمَّ اهْدِنِي فِيمَنْ هَدَيْتَ، وَعَافِنِي فِيمَنْ عَافَيْتَ، وَتَوَلَّنِي فِيمَنْ تَوَلَّيْتَ، وَبَارِكْ لِي فِيمَا أَعْطَيْتَ، وَقِنِي شَرَّ مَا قَضَيْتَ، إِنَّكَ تَقْضِي وَلَا يُقْضَى عَلَيْكَ، إِنَّهُ لَا يَذِلُّ مَنْ وَالَيْتَ، وَلَا يَعِزُّ مَنْ عَادَيْتَ، تَبَارَكْتَ رَبَّنَا وَتَعَالَيْتَ',
      source: 'سنن أبي داود (1425) والترمذي (464)',
      grade: 'صحيح',
    ),
    RamadanDuaItem(
      id: 'qiyam_3',
      category: 'qiyam',
      title: 'الذكر بعد السلام من الوتر',
      text: 'سُبْحَانَ الْمَلِكِ الْقُدُّوسِ',
      source: 'سنن النسائي (1732) وأبو داود (1430)',
      grade: 'صحيح',
      recommendedRepeat: 3,
      note: 'ثلاث مرات، ويمدّ صوته في الثالثة.',
    ),
    RamadanDuaItem(
      id: 'sujood_1',
      category: 'qiyam',
      title: 'دعاء السجود الجامع',
      text: 'اللَّهُمَّ اغْفِرْ لِي ذَنْبِي كُلَّهُ: دِقَّهُ وَجِلَّهُ، وَأَوَّلَهُ وَآخِرَهُ، وَعَلَانِيَتَهُ وَسِرَّهُ',
      source: 'صحيح مسلم (483)',
      grade: 'صحيح',
    ),
    RamadanDuaItem(
      id: 'general_1',
      category: 'general',
      title: 'دعاء جوامع الخير من القرآن',
      text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
      source: 'سورة البقرة - الآية 201',
      grade: 'قرآن كريم',
    ),
    RamadanDuaItem(
      id: 'general_2',
      category: 'general',
      title: 'دعاء الهداية والتقوى',
      text: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى',
      source: 'صحيح مسلم (2721)',
      grade: 'صحيح',
    ),
    RamadanDuaItem(
      id: 'general_3',
      category: 'general',
      title: 'دعاء الإعانة على الذكر والشكر',
      text: 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ، وَشُكْرِكَ، وَحُسْنِ عِبَادَتِكَ',
      source: 'سنن أبي داود (1522)',
      grade: 'صحيح',
    ),
    RamadanDuaItem(
      id: 'general_4',
      category: 'general',
      title: 'سيد الاستغفار',
      text: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ لَكَ بِذَنْبِي فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
      source: 'صحيح البخاري (6306)',
      grade: 'صحيح',
      note: 'من أذكار الصباح والمساء والأدعية الجامعة؛ من قالها موقناً بها حين يمسي أو يصبح فمات من ليلته أو يومه دخل الجنة.',
    ),
  ];

  static const List<MealIdeaItem> mealIdeas = [
    MealIdeaItem(
      id: 's1',
      title: 'زبادي مع تمر وشوفان وبذور الشيا',
      mealTime: 'suhoor',
      category: 'خفيفة',
      ingredients: 'كوب زبادي، ٣ تمرات، ملعقتا شوفان، رشة قرفة أو عسل',
    ),
    MealIdeaItem(
      id: 's2',
      title: 'بيض مسلوق مع خبز بر وجبن وخيار',
      mealTime: 'suhoor',
      category: 'مشبعة',
      ingredients: 'بيضتان، رغيف بر أسمر، شرائح خيار وطماطم، كوب ماء',
    ),
    MealIdeaItem(
      id: 's3',
      title: 'عصيد أو فتة تمر يمنية خفيفة بالسمن والعسل',
      mealTime: 'suhoor',
      category: 'مشبعة',
      ingredients: 'خبز بر دافئ مهروس مع تمر، ملعقة صغيرة سمن بلدي وعسل',
    ),
    MealIdeaItem(
      id: 's4',
      title: 'توست أسمر بزبدة الفول السوداني والموز',
      mealTime: 'suhoor',
      category: 'سريعة',
      ingredients: 'شريحتا توست، ملعقة زبدة فول سوداني، شرائح موز',
    ),
    MealIdeaItem(
      id: 's5',
      title: 'فول مدمس بزيت الزيتون مع خضار طازجة',
      mealTime: 'suhoor',
      category: 'مشبعة',
      ingredients: 'فول، زيت زيتون، كمون، ليمون، خبز، خيار',
    ),
    MealIdeaItem(
      id: 'i1',
      title: 'تمر وماء دافئ وشوربة شوفان أو عدس',
      mealTime: 'iftar',
      category: 'خفيفة',
      ingredients: '٣ تمرات، كوب ماء، طبق شوربة دافئة، سلطة خضراء',
    ),
    MealIdeaItem(
      id: 'i2',
      title: 'شفوت يمني باللبن والسلطة والسمبوسة المشوية',
      mealTime: 'iftar',
      category: 'خفيفة',
      ingredients: 'لحوح، لبن رايب بالنعناع والكزبرة، خيار، سمبوسة فرن',
    ),
    MealIdeaItem(
      id: 'i3',
      title: 'صدر دجاج مشوي مع أرز بني وخضار سوتيه',
      mealTime: 'iftar',
      category: 'مشبعة',
      ingredients: 'دجاج متبل بالليمون والكمون، أرز، خضار مطهوة على البخار',
    ),
    MealIdeaItem(
      id: 'i4',
      title: 'سلتة يمنية أو فحسة خفيفة بالخبز',
      mealTime: 'iftar',
      category: 'مشبعة',
      ingredients: 'خضار مطهوة مع مرق ولحم خفيف، حلبة مخفوقة، خبز طازج',
    ),
    MealIdeaItem(
      id: 'i5',
      title: 'ساندويتش تونة أو دجاج مع سلطة سريعة',
      mealTime: 'iftar',
      category: 'سريعة',
      ingredients: 'تونة مصفاة، خبز بر، خس، عصرة ليمون، حساء سريع',
    ),
  ];

  static const List<String> iftarPrepChecklist = [
    'تجهيز التمر والماء قبل الأذان',
    'تحضير مائدة بسيطة دون إسراف',
    'الدعاء قبل الإفطار وعند الغروب',
    'تقديم وجبة إفطار صائم أو مشاركة الجار',
    'الاستعداد لصلاة المغرب في أول وقتها',
  ];

  static const String eidTakbeeratText =
      'اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، لَا إِلَهَ إِلَّا اللَّهُ،\n'
      'وَاللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، وَلِلَّهِ الْحَمْدُ.\n\n'
      'اللَّهُ أَكْبَرُ كَبِيرًا، وَالْحَمْدُ لِلَّهِ كَثِيرًا،\n'
      'وَسُبْحَانَ اللَّهِ بُكْرَةً وَأَصِيلًا.';

  static const List<Map<String, String>> eidEtiquette = [
    {
      'title': 'إخراج زكاة الفطر قبل صلاة العيد',
      'detail': 'تجب على كل مسلم وتُخرج قبل الخروج إلى مصلى العيد، ويجوز تقديمها قبل العيد بيوم أو يومين.',
    },
    {
      'title': 'الأكل قبل الخروج في عيد الفطر',
      'detail': 'يُستحب أكل تمرات وتراً قبل الخروج إلى صلاة عيد الفطر اقتداءً بسنة النبي ﷺ.',
    },
    {
      'title': 'الاغتسال والتطيّب ولبس أحسن الثياب',
      'detail': 'إظهار الفرح والسرور والنظافة في يوم العيد.',
    },
    {
      'title': 'التكبير من غروب شمس ليلة العيد',
      'detail': 'يُسن الجهر بالتكبير في البيوت والطرقات والمساجد حتى يحضر الإمام لصلاة العيد.',
    },
    {
      'title': 'مخالفة الطريق وصلة الرحم',
      'detail': 'الذهاب إلى المصلى من طريق والرجوع من طريق آخر، وتبادل التهاني وصلة الأرحام.',
    },
  ];

  static const List<String> eidPrepChecklist = [
    'إخراج زكاة الفطر في وقتها',
    'تجهيز ملابس العيد والطيّب',
    'تجهيز التمر للإفطار قبل الصلاة',
    'التواصل وصلة الرحم وتهنئة الأهل',
    'حضور صلاة العيد في المصلى',
  ];

  // ── محتوى العشر من ذي الحجة وعيد الأضحى ──

  static const String dhulHijjahTakbeerFormula =
      'اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، لَا إِلَهَ إِلَّا اللَّهُ،\n'
      'وَاللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، وَلِلَّهِ الْحَمْدُ.';

  static const List<RamadanDuaItem> dhulHijjahDuas = [
    RamadanDuaItem(
      id: 'dh_arafah_1',
      category: 'dhul_hijjah',
      title: 'أفضل الدعاء يوم عرفة',
      text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      source: 'سنن الترمذي (3585)',
      grade: 'حسن',
      recommendedRepeat: 100,
      note: 'قال النبي ﷺ: «خَيْرُ الدُّعَاءِ دُعَاءُ يَوْمِ عَرَفَةَ، وَخَيْرُ مَا قُلْتُ أَنَا وَالنَّبِيُّونَ مِنْ قَبْلِي...».',
    ),
    RamadanDuaItem(
      id: 'dh_takbeer_1',
      category: 'dhul_hijjah',
      title: 'صيغة التكبير والتهليل والتحميد',
      text: 'اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، لَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، وَلِلَّهِ الْحَمْدُ',
      source: 'مأثور عن الصحابة (ابن مسعود رضي الله عنه)',
      grade: 'صحيح موقوف',
      recommendedRepeat: 33,
      note: 'يُسن الجهر به للرجال في المساجد والأسواق والبيوت من دخول العشر حتى غروب شمس الثالث عشر.',
    ),
    RamadanDuaItem(
      id: 'dh_talbiyah_1',
      category: 'dhul_hijjah',
      title: 'التلبية',
      text: 'لَبَّيْكَ اللَّهُمَّ لَبَّيْكَ، لَبَّيْكَ لَا شَرِيكَ لَكَ لَبَّيْكَ، إِنَّ الْحَمْدَ وَالنِّعْمَةَ لَكَ وَالْمُلْكَ، لَا شَرِيكَ لَكَ',
      source: 'متفق عليه (البخاري 1549 ومسلم 1184)',
      grade: 'صحيح',
      recommendedRepeat: 3,
    ),
    RamadanDuaItem(
      id: 'dh_jawame_1',
      category: 'dhul_hijjah',
      title: 'دعاء جوامع الخير في عرفة والعشر',
      text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
      source: 'سورة البقرة - الآية 201',
      grade: 'قرآن كريم',
    ),
    RamadanDuaItem(
      id: 'dh_udhiyah_1',
      category: 'dhul_hijjah',
      title: 'ما يُقال عند ذبح الأضحية',
      text: 'بِسْمِ اللَّهِ وَاللَّهُ أَكْبَرُ، اللَّهُمَّ هَذَا مِنْكَ وَلَكَ، اللَّهُمَّ تَقَبَّلْ مِنِّي (أو: عَنِّي وَعَنْ أَهْلِ بَيْتِي)',
      source: 'صحيح مسلم (1967) وسنن أبي داود (2795)',
      grade: 'صحيح',
    ),
  ];

  static const List<Map<String, String>> dhulHijjahDeedsChecklist = [
    {
      'key': 'dh_takbeer',
      'title': 'التكبير والتهليل والتحميد',
      'detail': 'الإكثار من التكبير المطلق في كل وقت، والمقيد أدبار الصلوات من فجر عرفة',
    },
    {
      'key': 'dh_fasting',
      'title': 'صيام الأيام التسعة ويوم عرفة',
      'detail': 'صيام ما تيسر من 1 إلى 9 ذي الحجة، وآكدها يوم عرفة يكفر سنتين',
    },
    {
      'key': 'dh_quran',
      'title': 'ورد القرآن الكريم (ختمة العشر)',
      'detail': '3 أجزاء يومياً لإتمام ختمة كاملة خلال العشر المباركات',
    },
    {
      'key': 'dh_prayers',
      'title': 'المحافظة على الصلوات والسنن والقيام',
      'detail': 'تكبيرة الإحرام والسنن الرواتب والوتر وقيام الليل',
    },
    {
      'key': 'dh_sadaqah',
      'title': 'الصدقة وصلة الرحم وبر الوالدين',
      'detail': 'أحب الأعمال الصالحة إلى الله في هذه الأيام العشر',
    },
  ];

  static const List<Map<String, String>> udhiyahEtiquette = [
    {
      'title': 'الإمساك عن الشعر والأظفار للمضحي',
      'detail': 'إذا دخلت العشر وأراد أحدكم أن يضحي فلا يأخذ من شعره ولا من أظفاره شيئاً حتى يضحي (صحيح مسلم 1977).',
    },
    {
      'title': 'وقت ذبح الأضحية',
      'detail': 'يبدأ من بعد صلاة عيد الأضحى يوم العاشر ويمتد حتى غروب شمس ثالث أيام التشريق (13 ذو الحجة).',
    },
    {
      'title': 'شروط الأضحية وسلامتها',
      'detail': 'أن تكون من بهيمة الأنعام (الإبل، البقر، الغنم)، بالغة للسن المعتبر شرعاً، سليمة من العيوب المانعة.',
    },
    {
      'title': 'توزيع الأضحية',
      'detail': 'يُستحب أن يأكل منها، ويُهدي للأقارب والجيران، ويتصدق على الفقراء والمحتاجين.',
    },
    {
      'title': 'الإمساك عن الأكل صباح عيد الأضحى',
      'detail': 'يُستحب ألا يطعم يوم النحر حتى يرجع من مصلى العيد فيأكل من أضحيته إن تيسر.',
    },
  ];

  // ── محتوى وضع طوال السنة (السنن اليومية والأسبوعية) ──

  static const List<Map<String, String>> yearRoundSunanChecklist = [
    {
      'key': 'yr_fajr_sunnah',
      'title': 'سنة الفجر (ركعتان قبل الفريضة)',
      'detail': '«ركعتا الفجر خير من الدنيا وما فيها» — رواه مسلم',
    },
    {
      'key': 'yr_duha',
      'title': 'صلاة الضحى',
      'detail': 'تُجزئ عن صدقة 360 مفصلاً؛ أقلها ركعتان من بعد الشروق بربع ساعة حتى قبيل الظهر',
    },
    {
      'key': 'yr_rawatib',
      'title': 'السنن الرواتب (12 ركعة)',
      'detail': 'من ثابر عليها بنى الله له بيتاً في الجنة — رواه مسلم',
    },
    {
      'key': 'yr_mulk',
      'title': 'قراءة سورة الملك قبل النوم',
      'detail': 'سورة ثلاثون آية شفعت لرجل حتى غُفر له',
    },
    {
      'key': 'yr_witr',
      'title': 'قيام الليل وصلاة الوتر',
      'detail': 'اجعلوا آخر صلاتكم بالليل وتراً — متفق عليه',
    },
  ];
}
