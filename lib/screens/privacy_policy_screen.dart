import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';
import '../widgets/yemeni_ornaments.dart';

/// Displays the full offline privacy policy along with the official public URL
/// hosted on GitHub Pages so reviewers and users can inspect it anytime.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const String privacyPolicyUrl =
      'https://alhattmiabdlrahman435-max.github.io/zad-aldhaker-privacy./';
  static const String developerEmail = 'alhattmiabdlrahman435@gmail.com';
  static const MethodChannel _systemChannel =
      MethodChannel('com.zadaldhaker.app/system');

  Future<void> _openInBrowser(BuildContext context) async {
    var opened = false;
    try {
      opened = await _systemChannel.invokeMethod<bool>(
            'openExternalUrl',
            {'url': privacyPolicyUrl},
          ) ??
          false;
    } catch (_) {
      opened = false;
    }

    if (!opened) {
      await Clipboard.setData(const ClipboardData(text: privacyPolicyUrl));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'تم نسخ رابط سياسة الخصوصية لفتحه في المتصفح',
            ),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  Future<void> _copyText(
    BuildContext context, {
    required String value,
    required String message,
  }) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final primaryColor = isDark ? AppColors.darkGold : AppColors.primary;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          YemeniQamariyaBackdrop(
            color: goldAccent,
            opacity: isDark ? 0.04 : 0.06,
          ),
          CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SanaaCupertinoSliverNavBar(
                title: 'سياسة الخصوصية',
                leading: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.pop(context),
                  child: Icon(
                    CupertinoIcons.chevron_forward,
                    color: primaryColor,
                    size: 22,
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  14,
                  16,
                  MediaQuery.paddingOf(context).bottom + 32,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceVariant
                            : AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: goldAccent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            CupertinoIcons.shield_lefthalf_fill,
                            color: primaryColor,
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'خصوصيتك محفوظة بالكامل',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'تطبيق «زاد الذاكر» (com.zadaldhaker.app) يعمل بالكامل بدون إنترنت وبدون إعلانات أو أدوات تتبع، ولا يجمع أو يرسل أي بيانات إلى أي خادم خارجي.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.6,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    IosInsetGroup(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الرابط الرسمي لسياسة الخصوصية',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: SelectableText(
                                  privacyPolicyUrl,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _openInBrowser(context),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(0, 42),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      icon: const Icon(
                                        CupertinoIcons.globe,
                                        size: 17,
                                      ),
                                      label: const Text('فتح في المتصفح'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton.icon(
                                    onPressed: () => _copyText(
                                      context,
                                      value: privacyPolicyUrl,
                                      message: 'تم نسخ رابط سياسة الخصوصية',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 42),
                                      side: BorderSide(
                                        color:
                                            goldAccent.withValues(alpha: 0.6),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: Icon(
                                      CupertinoIcons.doc_on_doc,
                                      size: 16,
                                      color: primaryColor,
                                    ),
                                    label: Text(
                                      'نسخ',
                                      style: TextStyle(color: primaryColor),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    IosInsetGroup(
                      children: [
                        _PolicyBlock(
                          title: '1. البيانات التي لا نجمعها',
                          body:
                              'لا يتطلب التطبيق إنشاء حساب أو تسجيل دخول، ولا يجمع أو ينقل الاسم أو البريد الإلكتروني أو رقم الهاتف أو معرّفات الإعلانات أو أي تحليلات استخدام أو أعطال. كما لا يطلب التطبيق صلاحية الاتصال بالإنترنت في نسخة أندرويد.',
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        _PolicyBlock(
                          title: '2. البيانات المحفوظة محلياً على جهازك فقط',
                          body:
                              'تُحفظ المدينة المختارة، وطريقة حساب المواقيت، والأذكار المفضلة، وعداد التسبيح، وعلامات المصحف، وسجل الصلوات والختمة والمواسم الإيمانية داخل جهازك فقط عبر التخزين المحلي (SQLite وSharedPreferences).',
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        _PolicyBlock(
                          title: '3. أذونات الجهاز وكيفية استخدامها',
                          body:
                              '• الموقع الجغرافي (اختياري): يُستخدم لحظياً داخل الجهاز فقط عند طلبك تحديد القبلة عبر GPS ولا يُرسل أو يُشارك، ويمكنك اختيار المدينة يدوياً دون منحه.\n'
                              '• الإشعارات والمنبهات الدقيقة وإعادة التشغيل: تُستخدم حصراً لتنبيهات الأذكار ومواقيت الصلاة والأذان في أوقاتها.\n'
                              '• خدمة الصوت في المقدمة (Media Playback): تُستخدم فقط لتشغيل الأذان وقت الصلاة مع إشعار ظاهر يتيح لك إيقافه فوراً.\n'
                              '• مستشعرات البوصلة: تُستخدم محلياً لتوجيه سهم القبلة.',
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        _PolicyBlock(
                          title: '4. مشاركة البيانات والنسخ الاحتياطي',
                          body:
                              'لا نبيع ولا نؤجر ولا نشارك بياناتك مع أي طرف ثالث. عند استخدامك اختيارياً لميزة تصدير نسخة احتياطية (JSON) أو مشاركة ذكر أو تقرير، تفتح نافذة المشاركة الرسمية في جهازك تحت تحكمك الكامل.',
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        _PolicyBlock(
                          title: '5. حذف البيانات وخصوصية الأطفال',
                          body:
                              'يمكنك تصفير الإحصائيات أو حذف جميع بيانات المواسم المحلية في أي وقت من شاشة الإعدادات، أو إزالة التطبيق لحذف جميع البيانات. وبما أن التطبيق لا يجمع أي بيانات شخصية، فإنه لا يجمع بيانات من الأطفال دون سن 13 عاماً.',
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    IosInsetGroup(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          leading: YemeniStarBadge(
                            size: 40,
                            fillColor: AppColors.primary.withValues(alpha: 0.12),
                            borderColor: goldAccent.withValues(alpha: 0.45),
                            child: Icon(
                              CupertinoIcons.mail_solid,
                              color: primaryColor,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            'التواصل حول الخصوصية',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          subtitle: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                developerEmail,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: textSecondary,
                                ),
                              ),
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'نسخ البريد الإلكتروني',
                            icon: Icon(
                              CupertinoIcons.doc_on_doc,
                              size: 18,
                              color: primaryColor,
                            ),
                            onPressed: () => _copyText(
                              context,
                              value: developerEmail,
                              message: 'تم نسخ البريد الإلكتروني',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PolicyBlock extends StatelessWidget {
  final String title;
  final String body;
  final Color textPrimary;
  final Color textSecondary;

  const _PolicyBlock({
    required this.title,
    required this.body,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              fontSize: 13,
              height: 1.7,
              color: textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
