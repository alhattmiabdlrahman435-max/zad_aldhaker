part of 'settings_screen.dart';

Future<CityPreset?> _showSearchableCityPickerImpl(
  BuildContext context, {
  required String currentCityId,
}) {
  return showModalBottomSheet<CityPreset>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      String query = '';
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
          final normQ = normalizeArabic(query.trim());
          final filtered = RamadanContentData.cities.where((c) {
            if (normQ.isEmpty) return true;
            return normalizeArabic(c.nameAr).contains(normQ) ||
                normalizeArabic(c.countryAr).contains(normQ);
          }).toList();

          final yemeniCities =
              filtered.where((c) => c.countryAr == 'اليمن').toList();
          final otherCities =
              filtered.where((c) => c.countryAr != 'اليمن').toList();

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              color: Theme.of(ctx).cardColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'اختر المدينة (اليمن والعالم)',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      onChanged: (v) => setModalState(() => query = v),
                      decoration: InputDecoration(
                        hintText:
                            'ابحث باسم المحافظة أو المدينة (صنعاء، عدن، تعز...)',
                        hintStyle: const TextStyle(fontSize: 12.5),
                        prefixIcon:
                            const Icon(CupertinoIcons.search, size: 18),
                        filled: true,
                        fillColor: isDark
                            ? AppColors.darkBackground
                            : AppColors.background,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: goldAccent.withValues(alpha: 0.35),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.border,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 16),
                      children: [
                        if (yemeniCities.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                            child: Text(
                              'المحافظات والمدن اليمنية (${yemeniCities.length})',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: goldAccent,
                              ),
                            ),
                          ),
                          ...yemeniCities.map((city) {
                            final isCurrent = city.id == currentCityId;
                            return ListTile(
                              leading: Icon(
                                CupertinoIcons.location_solid,
                                color: isCurrent
                                    ? AppColors.primary
                                    : goldAccent,
                                size: 19,
                              ),
                              title: Text(
                                city.nameAr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${city.countryAr} • UTC+${city.timezoneOffset.toStringAsFixed(0)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: isCurrent
                                  ? const Icon(
                                      CupertinoIcons.checkmark_alt,
                                      color: AppColors.primary,
                                    )
                                  : null,
                              onTap: () => Navigator.pop(ctx, city),
                            );
                          }),
                        ],
                        if (otherCities.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                            child: Text(
                              'مدن عربية وإسلامية',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          ...otherCities.map((city) {
                            final isCurrent = city.id == currentCityId;
                            return ListTile(
                              leading: Icon(
                                CupertinoIcons.compass,
                                color: isCurrent
                                    ? AppColors.primary
                                    : AppColors.secondary,
                                size: 19,
                              ),
                              title: Text('${city.nameAr} — ${city.countryAr}'),
                              subtitle: Text(
                                'UTC+${city.timezoneOffset.toStringAsFixed(0)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: isCurrent
                                  ? const Icon(
                                      CupertinoIcons.checkmark_alt,
                                      color: AppColors.primary,
                                    )
                                  : null,
                              onTap: () => Navigator.pop(ctx, city),
                            );
                          }),
                        ],
                        if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text('لم يتم العثور على مدينة مطابقة'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
