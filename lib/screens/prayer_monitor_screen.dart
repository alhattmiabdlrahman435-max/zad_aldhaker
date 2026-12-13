import 'package:flutter/material.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/prayer_monitor_section.dart';

/// Primary tab screen dedicated to live time-aware Prayer & Sunan Rawatib tracking,
/// Fiqh prayer time windows, dopamine milestone rewards, and executive reports.
class PrayerMonitorScreen extends StatelessWidget {
  final DateTime? nowOverride;
  final VoidCallback? onOpenReports;

  const PrayerMonitorScreen({
    super.key,
    this.nowOverride,
    this.onOpenReports,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          const SanaaCupertinoSliverNavBar(
            title: 'مراقبة الصلاة والرواتب',
            automaticallyImplyLeading: false,
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              iosTabBarBottomInset(context),
            ),
            sliver: SliverToBoxAdapter(
              child: PrayerMonitorSection(
                nowOverride: nowOverride,
                mode: PrayerMonitorMode.dailyTracker,
                onOpenReports: onOpenReports,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
