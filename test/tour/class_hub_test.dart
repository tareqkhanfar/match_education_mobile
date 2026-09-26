// My sections, and one section's hub: every screen opens on that section.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/class_hub_screen.dart';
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
    testWidgets('a section hub opens its screens on that section ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const Scaffold(body: TeacherClassesScreen()),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('توجيهي - أ'), findsOneWidget);
      expect(find.text(ar ? 'مربّية الصف' : 'Homeroom'), findsOneWidget);
      await shoot(tester, 'classes-teacher-$lang');

      await tester.tap(find.text('توجيهي - أ'));
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      expect(find.text('التدريس'), findsOneWidget);
      expect(find.text(ar ? '4 حالياً' : '4 now'), findsNWidgets(2));
      expect(find.text(ar ? '5 حالياً' : '5 now'), findsOneWidget);
      await shoot(tester, 'class-hub-$lang');

      await tester.tap(find.text('الامتحانات'));
      await tester.pumpAndSettle();
      expect(find.textContaining('الامتحانات — توجيهي - أ'), findsOneWidget);
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'توجيهي - أ'),
      );
      expect(chip.selected, isTrue);
      await shoot(tester, 'class-hub-exams-$lang');
    });
  }
}
