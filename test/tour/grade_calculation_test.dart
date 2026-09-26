// How a section's marks are counted: the per-category rule and the
// breakdown it produces for each pupil.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/teacher/grade_calculation_screen.dart';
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
    testWidgets('set "best of" for a category ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const GradeCalculationScreen(
            group: 'توجيهي - أ',
            course: 'رياضيات /12',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      expect(find.text('الاختبارات القصيرة'), findsOneWidget);
      // No change yet, nothing to apply.
      expect(find.text(ar ? 'تطبيق' : 'Apply'), findsNothing);
      await shoot(tester, 'grade-calc-1-$lang');

      await tester.tap(find.text(ar ? 'احتساب الجميع' : 'Count all').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'أعلى N' : 'Best N').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تطبيق' : 'Apply'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'assessment_plan.save_rule')
            .body,
        {
          'student_group': 'توجيهي - أ',
          'course': 'رياضيات /12',
          'category': 'الاختبارات القصيرة',
          'quarter': 'الربع الأول',
          'count_mode': 'best',
          'count_n': 1,
        },
      );
    });

    testWidgets('a pupil\'s breakdown ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const GradeCalculationScreen(
            group: 'توجيهي - أ',
            course: 'رياضيات /12',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('يوسف سامر النجار'));
      await tester.pumpAndSettle();
      expect(find.textContaining('88.75'), findsOneWidget);
      expect(find.textContaining('= 8.88'), findsOneWidget);
      // An unmarked test is shown, flagged, and counted as zero.
      expect(
        find.textContaining(ar ? 'غير مرصود' : 'not marked'),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
      await shoot(tester, 'grade-calc-2-$lang');
    });
  }
}
