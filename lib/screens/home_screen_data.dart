part of 'home_screen.dart';

const List<Map<String, String>> _homeQuotes = [
  {
    'text': 'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
    'source': 'سورة الرعد - الآية 28',
  },
  {
    'text': 'فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ',
    'source': 'سورة البقرة - الآية 152',
  },
  {
    'text':
        'مَثَلُ الَّذِي يَذْكُرُ رَبَّهُ وَالَّذِي لا يَذْكُرُ رَبِّهِ، مَثَلُ الحَيِّ وَالمَيِّتِ',
    'source': 'حديث شريف - رواه البخاري',
  },
  {
    'text':
        'كَلِمَتَانِ خَفِيفَتَانِ عَلَى اللِّسَانِ، ثَقِيلَتَانِ فِي الْمِيزَانِ، حَبِيبَتَانِ إِلَى الرَّحْمَنِ: سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
    'source': 'حديث شريف - متفق عليه',
  },
  {
    'text':
        'وَالذَّاكِرِينَ اللَّهَ كَثِيرًا وَالذَّاكِرَاتِ أَعَدَّ اللَّهُ لَهُمْ مَغْفِرَةً وَأَجْرًا عَظِيمًا',
    'source': 'سورة الأحزاب - الآية 35',
  },
  {
    'text':
        'أَحَبُّ الكَلامِ إلى اللهِ أرْبَعٌ: سُبْحانَ اللهِ، والْحَمْدُ لِلَّهِ، ولا إلَهَ إلَّا اللَّهُ، واللَّهُ أكْبَرُ',
    'source': 'حديث شريف - رواه مسلم',
  },
  {
    'text':
        'يَا أَيُّهَا الَّذِينَ آمَنُوا اذْكُرُوا اللَّهَ ذِكْرًا كَثِيرًا * وَسَبِّحُوهُ بُكْرَةً وَأَصِيلًا',
    'source': 'سورة الأحزاب - الآيات 41-42',
  },
  {
    'text':
        'سَبَقَ الْمُفَرِّدُونَ. قَالُوا: وَمَا الْمُفَرِّدُونَ يَا رَسُولَ اللهِ؟ قَالَ: الذَّاكِرُونَ اللهَ كَثِيرًا وَالذَّاكِرَاتُ',
    'source': 'حديث شريف - رواه مسلم',
  },
  {
    'text': 'لَا يَزَالُ لِسَانُكَ رَطْبًا مِنْ ذِكْرِ اللَّهِ',
    'source': 'حديث شريف - رواه الترمذي',
  },
  {
    'text':
        'مَنْ قَالَ: سُبْحَانَ اللَّهِ وَبِحَمْدِهِ فِي يَوْمٍ مِائَةَ مَرَّةٍ، حُطَّتْ خَطَايَاهُ وَإِنْ كَانَتْ مِثْلَ زَبَدِ الْبَحْرِ',
    'source': 'حديث شريف - متفق عليه',
  },
];

extension _HomeScreenData on _HomeScreenState {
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
            matchedSnippet = cleaned.length > 72
                ? '${cleaned.substring(0, 72)}...'
                : cleaned;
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
}
