// The teacher's quizzes: list, builder, results and manual review.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/teacher/quizzes_screen.dart';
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
    testWidgets('quiz list ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherQuizzesScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('اختبار قصير: المشتقات'), findsNWidgets(2));
      await shoot(tester, 'teacher-quiz-1-list-$lang');
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('new quiz: questions of every type ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const QuizBuilderScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'اختبار النهايات');
      final ar = lang == 'ar';
      // Question 1: multiple choice.
      await tester.enterText(
        await fieldByHint(tester, ar ? 'نص السؤال' : 'Question'),
        'نهاية س عندما س→٢؟',
      );
      await tester.enterText(
        await fieldByHint(tester, ar ? 'الخيار A' : 'Option A'),
        '١',
      );
      await tester.enterText(
        await fieldByHint(tester, ar ? 'الخيار B' : 'Option B'),
        '٢',
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'teacher-quiz-2-builder-$lang');
      // Question 2: true/false.
      await tapVisible(tester, find.text(ar ? 'إضافة سؤال' : 'Add question'));
      await tapVisible(
        tester,
        find.text(ar ? 'صح أو خطأ' : 'True / false'),
        index: 1,
      );
      await tester.enterText(
        await fieldByHint(tester, ar ? 'نص السؤال' : 'Question', index: 1),
        'النهاية موجودة دائماً.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'نشر للطلاب' : 'Publish'));
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == 'quizzes.save_quiz',
      );
      final p = save.body['payload'] as Map<String, dynamic>;
      expect(p['title'], 'اختبار النهايات');
      expect(p['status'], 'Published');
      expect(p['student_group'], 'توجيهي - أ');
      expect(p['course'], 'رياضيات /12');
      final qs = p['questions'] as List;
      expect(qs, hasLength(2));
      expect((qs[0] as Map)['question_type'], 'Multiple Choice');
      expect((qs[0] as Map)['option_a'], '١');
      expect((qs[1] as Map)['question_type'], 'True/False');
      // The web's own format for true/false.
      expect((qs[1] as Map)['option_a'], 'صح');
      expect((qs[1] as Map)['option_b'], 'خطأ');
      expect((qs[1] as Map)['correct_answer'], 'A');
    });

    testWidgets('edit an existing quiz ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const QuizBuilderScreen(quizId: 'MS-QZ-2026-00004'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('اختبار قصير: المشتقات'), findsOneWidget);
      await shoot(tester, 'teacher-quiz-3-edit-$lang');
      await tester.tap(find.text(lang == 'ar' ? 'حفظ مسودة' : 'Save draft'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'quizzes.save_quiz')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['id'], 'MS-QZ-2026-00004');
      expect((p['questions'] as List), hasLength(4));
      expect(p['time_limit_minutes'], 15);
    });

    testWidgets('results and reviewing an attempt ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const QuizResultsScreen(
            quizId: 'MS-QZ-2026-00004',
            title: 'اختبار قصير: المشتقات',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('يوسف سامر النجار'), findsOneWidget);
      await shoot(tester, 'teacher-quiz-4-results-$lang');
      await tester.tap(find.text('يوسف سامر النجار'));
      await tester.pumpAndSettle();
      await shoot(tester, 'teacher-quiz-5-attempt-$lang');
      // Give the fourth question its mark back.
      await tester.enterText(find.byType(TextField).last, '1');
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'حفظ التصحيح' : 'Save review'));
      await tester.pumpAndSettle();
      final r = server.posts.singleWhere(
        (x) => x.method == 'quizzes.review_attempt',
      );
      expect(r.body, {
        'attempt': 'MS-QAT-2026-00005',
        'marks': [
          {'idx': 4, 'marks_awarded': 1.0},
        ],
      });
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });
  }
}
