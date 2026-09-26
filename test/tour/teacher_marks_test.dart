// The teacher's mark sheet and assessment plan, rendered against test3 data.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/teacher/assessment_plan_screen.dart';
import 'package:match_education/screens/teacher/marks_screen.dart';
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
    testWidgets('mark sheet: columns, entry, validation and save ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherMarksScreen(), locale: lang),
      );
      await tester.pumpAndSettle();

      // The section and subject from the teacher's real load.
      expect(find.textContaining('توجيهي - أ'), findsWidgets);
      expect(find.text('رياضيات /12'), findsWidgets);
      // The plan's first assessment is selected, with its saved mark.
      expect(find.text('اختبار قصير (1)'), findsWidgets);
      expect(find.text('يوسف سامر النجار'), findsOneWidget);
      await shoot(tester, 'teacher-marks-1-$lang');

      // A mark out of range is flagged and cannot be saved.
      await tester.tap(find.text('اختبار قصير (2)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '25');
      await tester.pumpAndSettle();
      expect(
        find.textContaining(lang == 'ar' ? 'أكبر من' : 'Over'),
        findsOneWidget,
      );
      await shoot(tester, 'teacher-marks-2-invalid-$lang');

      // A valid half mark saves as one column of the grid.
      await tester.enterText(find.byType(TextField).last, '17.5');
      await tester.pumpAndSettle();
      await tester.tap(
        find.textContaining(lang == 'ar' ? 'حفظ العلامات' : 'Save marks'),
      );
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == 'gradebook.save_grid',
      );
      final payload = save.body['payload'] as Map<String, dynamic>;
      expect(payload['student_group'], 'توجيهي - أ');
      expect(payload['course'], 'رياضيات /12');
      final columns = payload['columns'] as List;
      expect(columns, hasLength(1));
      expect((columns.single as Map)['component_name'], 'اختبار قصير (2)');
      expect((columns.single as Map)['max_score'], 20.0);
      expect((columns.single as Map)['marks'], [
        {'student': 'EDU-STU-2026-00351', 'score': 17.5},
      ]);
      expect(
        server.misses,
        isEmpty,
        reason: 'unrecorded reads: ${server.misses}',
      );
    });

    testWidgets('mark sheet: column actions and reference sheets ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherMarksScreen(), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await shoot(tester, 'teacher-marks-3-actions-$lang');
      // Published already (the seeded quiz): the action withdraws it.
      await tester.tap(find.text(lang == 'ar' ? 'سحب النشر' : 'Unpublish'));
      await tester.pumpAndSettle();
      final pub = server.posts.singleWhere(
        (p) => p.method == 'gradebook.publish_component',
      );
      expect(pub.body['published'], 0);
      expect(pub.body['component_name'], 'اختبار قصير (1)');

      for (final (label, name) in [
        (lang == 'ar' ? 'علامات الفصل' : 'Term results', 'summary'),
        (lang == 'ar' ? 'ترحيل الواجبات' : 'Import homework', 'import'),
        (lang == 'ar' ? 'سجل التعديلات' : 'Change log', 'log'),
      ]) {
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
        await shoot(tester, 'teacher-marks-4-$name-$lang');
        await tester.tapAt(const Offset(20, 120));
        await tester.pumpAndSettle();
      }
      expect(
        server.misses,
        isEmpty,
        reason: 'unrecorded reads: ${server.misses}',
      );
    });

    testWidgets('assessment plan: loads, edits and saves ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const AssessmentPlanScreen(
            course: 'رياضيات /12',
            program: 'توجيهي علمي',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الربع الأول'), findsOneWidget);
      expect(find.text('40 / 40'), findsOneWidget);
      await shoot(tester, 'teacher-plan-1-$lang');

      await tester.tap(find.text(lang == 'ar' ? 'حفظ الخطة' : 'Save plan'));
      await tester.pumpAndSettle();
      expect(
        server.posts.map((p) => p.method),
        contains("assessment_plan.save_plan"),
        reason: "posts: ${server.posts}",
      );
      final save = server.posts.singleWhere(
        (p) => p.method == "assessment_plan.save_plan",
      );
      expect(save.body['course'], 'رياضيات /12');
      final cats = save.body['categories'] as List;
      expect(cats, hasLength(6));
      expect((cats.first as Map)['children'], [
        {'name': 'اختبار قصير (1)', 'maxScore': 20.0},
        {'name': 'اختبار قصير (2)', 'maxScore': 20.0},
      ]);
    });

    // A subject out of 200: the quarters become shares of 200 and every
    // weight follows, so the plan still adds up and saves with its scale.
    testWidgets('plan: a subject out of 200 ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const AssessmentPlanScreen(
            course: 'رياضيات /12',
            program: 'توجيهي علمي',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '200').first);
      await tester.pumpAndSettle();
      expect(find.text('80 / 80'), findsOneWidget);
      // The fields show the doubled weights, not the ones they were built with.
      Finder field(String v) => find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == v,
      );
      // The first category (10 of 40) now reads 20 of 80; its two quizzes
      // stay out of 20. The field was seeded with 10 and must not keep it.
      expect(field('10'), findsNothing);
      expect(field('20'), findsNWidgets(3));
      await shoot(tester, 'teacher-plan-200-$lang');
      await tester.tap(find.text(lang == 'ar' ? 'حفظ الخطة' : 'Save plan'));
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == "assessment_plan.save_plan",
      );
      expect(save.body['term_total'], 200.0);
      expect(save.body['certificate_max'], 100.0);
      final firstQuarter = (save.body['categories'] as List)
          .cast<Map>()
          .where((c) => c['quarter'] == 'الربع الأول')
          .fold<double>(0, (a, c) => a + (c['weight'] as num).toDouble());
      expect(firstQuarter, closeTo(80, 0.01));
    });
  }
}
