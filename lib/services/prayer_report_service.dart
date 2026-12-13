import 'dart:convert';
import '../models/prayer_tracker_models.dart';
import '../utils/arabic_utils.dart';
import '../utils/hijri_utils.dart';

/// Generates print-ready Arabic RTL A4 executive HTML reports and plain-text
/// summaries for Weekly (7d), Monthly (30d), and Quarterly (90d / 3 months)
/// Prayer & Sunan Rawatib tracking.
class PrayerReportService {
  const PrayerReportService._();

  static const List<String> weekDayNamesSatToFri = [
    'السبت',
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  static String _statusSymbol(PrayerStatus st) => switch (st) {
        PrayerStatus.onTime => '✓',
        PrayerStatus.late => '⏱',
        PrayerStatus.missed => '✕',
        PrayerStatus.none => '—',
      };

  static String _statusCssClass(PrayerStatus st) => switch (st) {
        PrayerStatus.onTime => 'st-on',
        PrayerStatus.late => 'st-late',
        PrayerStatus.missed => 'st-miss',
        PrayerStatus.none => 'st-none',
      };

  /// Builds a rich executive, print-ready RTL Arabic HTML A4 report.
  static String buildPrintableHtml({
    required PrayerAnalyticsSummary summary,
    required String cityName,
    DateTime? generatedAt,
    int hijriOffsetDays = 0,
  }) {
    final now = generatedAt ?? DateTime.now();
    final hijri = HijriDate.fromGregorian(now.add(Duration(days: hijriOffsetDays)));
    final dateIso =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final esc = const HtmlEscape().convert;
    final eval = summary.masteryEvaluation;

    final weekHeaders = StringBuffer();
    for (int i = 0; i < summary.recentRecords.length; i++) {
      final label = weekDayNamesSatToFri[i % 7];
      final iso = summary.recentRecords[i].dateIso;
      weekHeaders.write(
        '<th>$label<div class="subdate">${esc(iso.substring(5))}</div></th>',
      );
    }

    final weekRows = StringBuffer();
    for (final p in PrayerId.values) {
      final rowTitle = p.displayNameForDate(dateIso);
      weekRows.write('<tr><td class="prayer-col">${esc(rowTitle)}</td>');
      for (final rec in summary.recentRecords) {
        final st = rec.statuses[p]!;
        weekRows.write(
          '<td class="${_statusCssClass(st)}">${_statusSymbol(st)}</td>',
        );
      }
      weekRows.write('</tr>');
    }
    weekRows.write('<tr><td class="prayer-col">الرواتب</td>');
    for (final rec in summary.recentRecords) {
      weekRows.write(
        '<td class="rawatib-cell">${rec.rawatibRakaatDone}/${rec.rawatibTargetRakaat}</td>',
      );
    }
    weekRows.write('</tr>');

    final trendRows = StringBuffer();
    if (summary.weeklyTrendBuckets.length > 1) {
      for (final b in summary.weeklyTrendBuckets) {
        final pct = b.onTimePercent.round();
        final barColor = pct >= 85
            ? '#1E7E4E'
            : pct >= 60
                ? '#C6A15B'
                : '#D97706';
        trendRows.write('''
          <tr>
            <td class="prayer-col">${esc(b.label)} <span class="subinline">(${esc(b.rangeLabel)})</span></td>
            <td>
              <div class="bar-wrap">
                <div class="bar-fill" style="width:$pct%;background:$barColor"></div>
              </div>
              <span class="pct-lbl">$pct%</span>
            </td>
            <td>${b.onTimeCount}</td>
            <td>${b.lateCount}</td>
            <td>${b.totalRawatibRakaat} ركعة (${b.rawatibFullDays} يوم كامل)</td>
          </tr>
        ''');
      }
    }

    final perPrayerRows = StringBuffer();
    for (final p in PrayerId.values) {
      final stat = summary.perPrayer[p]!;
      final rowTitle = p.displayNameForDate(dateIso);
      final pct = stat.onTimePercent.round();
      perPrayerRows.write('''
        <tr>
          <td class="prayer-col">${esc(rowTitle)}</td>
          <td>${stat.onTimeCount}</td>
          <td>${stat.lateCount}</td>
          <td>${stat.missedCount}</td>
          <td>${stat.sunnahCompletedSessions}</td>
          <td>
            <div class="bar-wrap"><div class="bar-fill" style="width:$pct%;background:#174C3C"></div></div>
            <span class="pct-lbl">$pct%</span>
          </td>
        </tr>
      ''');
    }

    final lateDaysHtml = StringBuffer();
    if (summary.lateDays.isEmpty) {
      lateDaysHtml.write(
        '<p class="clean-note">سجلك ناصع في هذه الفترة — لم تُسجّل أي صلاة متأخرة أو فائتة.</p>',
      );
    } else {
      lateDaysHtml.write('<ul class="late-list">');
      for (final d in summary.lateDays.take(25)) {
        final parts = <String>[];
        if (d.latePrayers.isNotEmpty) {
          final names = d.latePrayers
              .map((p) => p.displayNameForDate(d.dateIso))
              .join('، ');
          parts.add('متأخرة: $names');
        }
        if (d.missedPrayers.isNotEmpty) {
          final names = d.missedPrayers
              .map((p) => p.displayNameForDate(d.dateIso))
              .join('، ');
          parts.add('فاتت: $names');
        }
        lateDaysHtml.write(
          '<li><strong>${esc(formatFriendlyArabicDate(d.dateIso))}</strong> — ${esc(parts.join(' | '))}</li>',
        );
      }
      lateDaysHtml.write('</ul>');
    }

    final unlockedBadges = summary.badges.where((b) => b.unlocked).toList();
    final badgesHtml = unlockedBadges.isEmpty
        ? '<span class="meta">لا توجد أوسمة مفتوحة بعد — واصل التزامك اليومي.</span>'
        : unlockedBadges
            .map((b) => '<span class="badge-pill">🏅 ${esc(b.title)}</span>')
            .join(' ');

    final delayedCallout = summary.mostDelayedPrayer != null
        ? '<div class="callout"><strong>تشخيص التأخير:</strong> أكثر صلاة تحتاج إلى انتباه وتبكير هي <strong>${esc(summary.mostDelayedPrayer!.displayNameForDate(dateIso))}</strong> (تأخرت ${summary.perPrayer[summary.mostDelayedPrayer!]!.lateCount} مرة خلال الفترة).</div>'
        : '';

    return '''<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>${esc(summary.periodTitleAr)} — زاد الذاكر</title>
  <style>
    @page { size: A4; margin: 14mm; }
    body {
      font-family: "Cairo", "Geeza Pro", "Tahoma", sans-serif;
      background: #FAF6EE;
      color: #222823;
      margin: 0;
      padding: 18px;
      line-height: 1.55;
    }
    .sheet {
      max-width: 820px;
      margin: 0 auto;
      background: #FFFFFF;
      border: 1.5px solid #C6A15B;
      border-radius: 16px;
      padding: 24px 28px;
    }
    .header {
      border-bottom: 2px solid #E2D8C5;
      padding-bottom: 14px;
      margin-bottom: 16px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 12px;
    }
    .header h1 { margin: 0; color: #174C3C; font-size: 21px; }
    .meta { color: #666D68; font-size: 12.5px; }
    .grade-box {
      background: linear-gradient(135deg, #174C3C, #286B52);
      color: #FFF;
      border-radius: 12px;
      padding: 10px 16px;
      text-align: center;
      min-width: 110px;
    }
    .grade-box .code { font-size: 24px; font-weight: 900; color: #F5ECD8; line-height: 1.1; }
    .grade-box .lbl { font-size: 11px; opacity: 0.9; }
    .advice-banner {
      background: #F6F0E4;
      border-right: 4px solid #174C3C;
      padding: 10px 14px;
      border-radius: 8px;
      margin-bottom: 16px;
      font-size: 13px;
    }
    .kpis {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 10px;
      margin-bottom: 16px;
    }
    .kpi {
      background: #FAF6EE;
      border: 1px solid #E2D8C5;
      border-radius: 10px;
      padding: 10px 12px;
      text-align: center;
    }
    .kpi .val { font-size: 19px; font-weight: 900; color: #174C3C; }
    .kpi .lbl { font-size: 11.5px; color: #666D68; }
    h2 { color: #174C3C; font-size: 15.5px; margin: 16px 0 8px; border-bottom: 1px solid #EFE7D6; padding-bottom: 4px; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 12px; font-size: 12.5px; }
    th, td { border: 1px solid #E2D8C5; padding: 6px; text-align: center; }
    th { background: #174C3C; color: #FFFFFF; }
    .subdate { font-size: 10px; font-weight: 400; opacity: 0.85; }
    .subinline { font-size: 10.5px; font-weight: 400; color: #666D68; }
    .prayer-col { font-weight: 700; text-align: right; padding-right: 10px; background: #FAF6EE; }
    .st-on { color: #1E7E4E; font-weight: 900; background: #EAF7F0; }
    .st-late { color: #B45309; font-weight: 900; background: #FEF3C7; }
    .st-miss { color: #B54434; font-weight: 900; background: #FEE2E2; }
    .st-none { color: #9CA3AF; }
    .rawatib-cell { font-weight: 700; color: #806047; }
    .bar-wrap { display: inline-block; width: 70px; height: 8px; background: #EDE4D3; border-radius: 6px; overflow: hidden; vertical-align: middle; }
    .bar-fill { height: 100%; border-radius: 6px; }
    .pct-lbl { font-size: 11.5px; font-weight: 800; margin-right: 5px; }
    .callout {
      background: #FEF3C7;
      border: 1px solid #F59E0B;
      border-radius: 10px;
      padding: 10px 14px;
      margin-bottom: 14px;
      font-size: 12.5px;
    }
    .clean-note {
      background: #EAF7F0;
      color: #174C3C;
      padding: 10px 14px;
      border-radius: 10px;
      font-weight: 700;
    }
    .badge-pill {
      display: inline-block;
      background: #F5ECD8;
      border: 1px solid #C6A15B;
      color: #174C3C;
      font-weight: 700;
      font-size: 12px;
      padding: 4px 10px;
      border-radius: 14px;
      margin: 2px;
    }
    .late-list { margin: 6px 0; padding-right: 20px; font-size: 12.5px; }
    .footer {
      margin-top: 18px;
      padding-top: 10px;
      border-top: 1px solid #E2D8C5;
      font-size: 11.5px;
      color: #666D68;
      text-align: center;
    }
    @media print {
      body { background: #FFFFFF; padding: 0; }
      .sheet { border: none; }
    }
  </style>
</head>
<body>
  <div class="sheet">
    <div class="header">
      <div>
        <h1>${esc(summary.periodTitleAr)} — مراقبة الصلاة والسنن</h1>
        <div class="meta">المدينة: ${esc(cityName)} • ${esc(hijri.formatted)} (${esc(formatFriendlyArabicDate(dateIso))})</div>
        <div class="meta"><strong>الرتبة:</strong> ${esc(summary.rank.title)} • <strong>الرصيد:</strong> ${summary.totalPoints} نقطة همّة • <strong>السلسلة الحالية:</strong> ${summary.currentOnTimeStreak} يوم</div>
      </div>
      <div class="grade-box">
        <div class="code">${esc(eval.code)}</div>
        <div class="lbl">${esc(eval.title)}</div>
      </div>
    </div>

    <div class="advice-banner"><strong>توصية المداومة:</strong> ${esc(eval.advice)}</div>

    <div class="kpis">
      <div class="kpi"><div class="val">${summary.onTimeOverallPercent.round()}%</div><div class="lbl">نسبة الصلاة في وقتها (${summary.totalOnTime} صلاة)</div></div>
      <div class="kpi"><div class="val">${summary.windowRawatibFullDaysCount} بيتاً</div><div class="lbl">إتمام الرواتب (${summary.windowRawatibRakaatTotal} ركعة)</div></div>
      <div class="kpi"><div class="val">${summary.windowDuhaDays} ضحى • ${summary.windowWitrDays} وتر</div><div class="lbl">النوافل المكمّلة في الفترة</div></div>
      <div class="kpi"><div class="val">${summary.daysWithLateOrMissed}</div><div class="lbl">أيام تأخير (${summary.totalLate} متأخرة • ${summary.totalMissed} فاتت)</div></div>
      <div class="kpi"><div class="val">${summary.windowPerfectDaysCount}</div><div class="lbl">أيام مثالية (٥/٥ في وقتها)</div></div>
      <div class="kpi"><div class="val">${summary.bestOnTimeStreak} يوم</div><div class="lbl">أطول سلسلة التزام متتالية</div></div>
    </div>

    $delayedCallout

    ${trendRows.isNotEmpty ? '''
    <h2>مسار التطوّر عبر الأسابيع</h2>
    <table>
      <thead><tr><th>الأسبوع (السبت ← الجمعة)</th><th>نسبة الالتزام</th><th>في وقتها</th><th>متأخرة</th><th>السنن الرواتب</th></tr></thead>
      <tbody>${trendRows.toString()}</tbody>
    </table>
    ''' : ''}

    <h2>جدول الأسبوع الحالي (من السبت إلى الجمعة)</h2>
    <table>
      <thead><tr><th>الصلاة</th>${weekHeaders.toString()}</tr></thead>
      <tbody>${weekRows.toString()}</tbody>
    </table>

    <h2>تحليل كل صلاة والسنن التابعة لها</h2>
    <table>
      <thead><tr><th>الصلاة</th><th>في وقتها</th><th>متأخرة</th><th>فاتت</th><th>مرات السنة</th><th>الالتزام</th></tr></thead>
      <tbody>${perPrayerRows.toString()}</tbody>
    </table>

    <h2>الأوسمة المفتوحة</h2>
    <div>$badgesHtml</div>

    <h2>الأيام التي صُلّي فيها متأخراً أو فاتت صلاة</h2>
    ${lateDaysHtml.toString()}

    <div class="footer">تقرير زاد الذاكر الاحترافي — «أَحَبُّ الْعَمَلِ إِلَى اللَّهِ الصَّلَاةُ عَلَى وَقْتِهَا» • «مَنْ صَلَّى اثْنَتَيْ عَشْرَةَ رَكْعَةً بُنِيَ لَهُ بِهِنَّ بَيْتٌ فِي الْجَنَّةِ»</div>
  </div>
</body>
</html>''';
  }

  /// Builds a rich executive Arabic plain-text report suitable for sharing or copy.
  static String buildPlainTextReport({
    required PrayerAnalyticsSummary summary,
    required String cityName,
    DateTime? generatedAt,
    int hijriOffsetDays = 0,
  }) {
    final now = generatedAt ?? DateTime.now();
    final hijri = HijriDate.fromGregorian(now.add(Duration(days: hijriOffsetDays)));
    final dateIso =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final eval = summary.masteryEvaluation;

    final buf = StringBuffer()
      ..writeln('📊 ${summary.periodTitleAr} — زاد الذاكر')
      ..writeln('المدينة: $cityName | ${hijri.formatted} ($dateIso)')
      ..writeln('التقدير: ${eval.code} (${eval.title}) | الرتبة: ${summary.rank.title} (${summary.totalPoints} نقطة)')
      ..writeln('────────────────────')
      ..writeln('• الصلاة في وقتها: ${summary.onTimeOverallPercent.round()}% (${summary.totalOnTime} في وقتها، ${summary.totalLate} متأخرة، ${summary.totalMissed} فاتت)')
      ..writeln('• السنن الرواتب: ${summary.windowRawatibRakaatTotal} ركعة (${summary.windowRawatibFullDaysCount} يوم كامل = بيوت في الجنة بإذن الله)')
      ..writeln('• النوافل: الضحى ${summary.windowDuhaDays} مرة • الوتر ${summary.windowWitrDays} ليلة • نافلة العصر ${summary.windowAsrNafilaDays} مرة')
      ..writeln('• أفضل سلسلة ٥/٥: ${summary.bestOnTimeStreak} يوم | أيام التأخير: ${summary.daysWithLateOrMissed}');

    if (summary.weeklyTrendBuckets.length > 1) {
      buf.writeln();
      buf.writeln('📈 مسار الأسابيع:');
      for (final b in summary.weeklyTrendBuckets) {
        buf.writeln(
          '- ${b.label} (${b.rangeLabel}): ${b.onTimePercent.round()}% في وقتها • ${b.totalRawatibRakaat} ركعة رواتب',
        );
      }
    }

    buf.writeln();
    buf.writeln('📅 جدول الأسبوع (السبت ← الجمعة):');
    for (int i = 0; i < summary.recentRecords.length; i++) {
      final rec = summary.recentRecords[i];
      final dayName = weekDayNamesSatToFri[i % 7];
      final symbols = PrayerId.values
          .map((p) => '${p.displayNameForDate(rec.dateIso)}:${_statusSymbol(rec.statuses[p]!)}')
          .join(' | ');
      buf.writeln('- $dayName (${rec.dateIso.substring(5)}): $symbols • رواتب ${rec.rawatibRakaatDone}/${rec.rawatibTargetRakaat}');
    }

    if (summary.mostDelayedPrayer != null) {
      final md = summary.mostDelayedPrayer!;
      buf.writeln();
      buf.writeln(
        '⚠️ أكثر صلاة تأخيراً: ${md.displayNameForDate(dateIso)} (${summary.perPrayer[md]!.lateCount} مرة)',
      );
    }

    if (summary.lateDays.isNotEmpty) {
      buf.writeln();
      buf.writeln('⏱ الأيام التي وقع فيها تأخير:');
      for (final d in summary.lateDays.take(15)) {
        final lateStr = d.latePrayers
            .map((p) => p.displayNameForDate(d.dateIso))
            .join('، ');
        buf.writeln('- ${formatFriendlyArabicDate(d.dateIso)}: $lateStr');
      }
    }

    buf.writeln();
    buf.writeln('💡 توصية المداومة: ${eval.advice}');
    return buf.toString().trim();
  }
}
