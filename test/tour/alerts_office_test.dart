// The office handles alerts and keeps the rules that raise them.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/alerts_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('resolve an alert, run and preview a rule ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['alerts.resolve_alert'] = (_) => {'status': 'Resolved'};
      server.onPost['alerts.run_rules'] = (_) => {'matched': 3};
      server.onPost['alerts.preview_rule'] = (_) => {
        'scope': 338,
        'matched': 7,
        'sample': [],
      };
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: AlertsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(ar ? 'معالجة' : 'Handle').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'تم التواصل مع الأهل',
      );
      await tester.tap(find.text(ar ? 'تمت المعالجة' : 'Resolved'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'alerts.resolve_alert')
            .body,
        {'alert': 'MS-ALR-2026-00112', 'notes': 'تم التواصل مع الأهل'},
      );

      await tester.tap(find.text(ar ? 'القواعد' : 'Rules'));
      await tester.pumpAndSettle();
      await shoot(tester, 'alert-rules-$lang');
      await tester.tap(find.text('تأخر سداد الرسوم'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تشغيل الآن' : 'Run now'));
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'alerts.run_rules').body,
        {'rule': 'K12-RUL-2026-00001'},
      );

      await tester.tap(find.text(ar ? 'قاعدة جديدة' : 'New rule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أيام الغياب'));
      await tester.enterText(find.byType(TextField).at(1), '5');
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text(ar ? 'كم طالباً تنطبق عليهم الآن؟' : 'How many pupils now?'),
      );
      await tester.tap(
        find.text(ar ? 'كم طالباً تنطبق عليهم الآن؟' : 'How many pupils now?'),
      );
      await tester.pumpAndSettle();
      final preview =
          server.posts
                  .singleWhere((p) => p.method == 'alerts.preview_rule')
                  .body['payload']
              as Map;
      expect(preview['trigger'], 'Absence Days');
      expect(preview['threshold'], 5.0);
      expect(find.textContaining('338'), findsOneWidget);
      await shoot(tester, 'alert-rule-form-$lang');
    });
  }
}
