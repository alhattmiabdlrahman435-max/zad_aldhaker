import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad_aldhaker/screens/privacy_policy_screen.dart';

void main() {
  testWidgets('PrivacyPolicyScreen renders policy content, official URL, and copy action',
      (WidgetTester tester) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PrivacyPolicyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('سياسة الخصوصية'), findsWidgets);
    expect(find.text('خصوصيتك محفوظة بالكامل'), findsOneWidget);
    expect(
      find.text(PrivacyPolicyScreen.privacyPolicyUrl),
      findsOneWidget,
    );
    expect(find.text('فتح في المتصفح'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);

    await tester.ensureVisible(find.text('نسخ'));
    await tester.tap(find.text('نسخ'));
    await tester.pumpAndSettle();
    expect(copiedText, PrivacyPolicyScreen.privacyPolicyUrl);
    expect(find.text('تم نسخ رابط سياسة الخصوصية'), findsOneWidget);
  });
}
