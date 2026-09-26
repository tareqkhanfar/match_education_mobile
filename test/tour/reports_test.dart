// Reports on the real response: a teacher's sections, and the office's
// finance on top.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/reports_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> tall(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 3000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('teacher reports ($lang)', (tester) async {
      await tall(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ReportsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      expect(find.text('اللغة العربية'), findsOneWidget);
      expect(find.text('رزان عمر أبو راس 29'), findsOneWidget);
      expect(find.text('توجيهي - أ'), findsOneWidget);
      expect(find.text(ar ? 'أيلول' : 'Sep'), findsOneWidget);
      // No finance for a teacher.
      expect(find.text(ar ? 'التحصيل المالي' : 'Collection'), findsNothing);
      await shoot(tester, 'reports-teacher-$lang');
    });

    testWidgets('office reports with finance ($lang)', (tester) async {
      await tall(tester);
      final server = FakeServer(fixtures: adminLive);
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ReportsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'التحصيل المالي' : 'Collection'), findsOneWidget);
      expect(find.text('46.06%'), findsOneWidget);
      await shoot(tester, 'reports-admin-$lang');
    });
  }
}
