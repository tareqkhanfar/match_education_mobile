// A pupil sits a quiz: the paper, answers by option key and in words, the
// hand-in, and the result with the answers revealed.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/screens/quizzes_screen.dart';
import 'package:match_education/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

final _quiz = {
  'id': 'MS-QZ-2026-00001',
  'title': 'اختبار قصير: المشتقات',
  'course': 'رياضيات /12',
  'student_group': 'توجيهي - أ',
  'status': 'Published',
  'status_label': 'منشور',
  'opens_on': '2026-09-20 08:00:00',
  'closes_on': '2026-09-30 20:00:00',
  'time_limit': 15,
  'attempts_allowed': 2,
  'total_marks': 6.0,
  'pass_mark': 50.0,
  'questions': 3,
  'open': true,
  'my_attempts': <Object>[],
  'attempts_left': 2,
  'best': null,
};

final _paper = {
  'attempt': 'MS-QA-2026-00031',
  'quiz': 'MS-QZ-2026-00001',
  'title': 'اختبار قصير: المشتقات',
  'instructions': '<p>أجب عن جميع الأسئلة.</p>',
  'time_limit': 15,
  'total_marks': 6.0,
  'questions': [
    {
      'idx': 1,
      'question_text': 'مشتقة x² هي',
      'question_type': 'Multiple Choice',
      'marks': 2.0,
      'options': [
        {'key': 'A', 'text': '2x'},
        {'key': 'B', 'text': 'x'},
      ],
    },
    {
      'idx': 2,
      'question_text': 'مشتقة الثابت صفر',
      'question_type': 'True/False',
      'marks': 2.0,
      'options': [
        {'key': 'A', 'text': 'صح'},
        {'key': 'B', 'text': 'خطأ'},
      ],
    },
    {
      'idx': 3,
      'question_text': 'ما اسم قاعدة مشتقة حاصل الضرب؟',
      'question_type': 'Short Answer',
      'marks': 2.0,
      'options': <Object>[],
    },
  ],
};

Future<(FakeServer, Api, AppState)> _student() async {
  final me = teacherLive['auth.me'] as Map<String, dynamic>;
  final server = FakeServer(
    fixtures: {
      ...teacherLive,
      'auth.me': {
        ...me,
        'user': 'st1270351@match-edu.ps',
        'role': 'student',
        'name': 'يوسف سامر النجار',
        'scope': {
          'student': 'EDU-STU-2026-00351',
          'instructor': null,
          'guardian': null,
          'students': ['EDU-STU-2026-00351'],
          'children': <Object>[],
        },
      },
      'quizzes.list_quizzes': {
        'items': [_quiz],
        'total': 1,
      },
    },
  );
  server.onPost['quizzes.start_attempt'] = (_) => _paper;
  server.onPost['quizzes.submit_attempt'] = (_) => {
    'attempt': 'MS-QA-2026-00031',
    'score': 4.0,
    'total': 6.0,
    'percentage': 66.7,
    'passed': true,
    'needs_review': true,
    'correct': 2,
    'questions': 3,
    'answers_revealed': true,
    'answers': [
      {
        'idx': 1,
        'question': 'مشتقة x² هي',
        'given': 'A',
        'correct_answer': 'A',
        'is_correct': true,
      },
      {
        'idx': 2,
        'question': 'مشتقة الثابت صفر',
        'given': 'B',
        'correct_answer': 'A',
        'is_correct': false,
      },
    ],
  };
  final api = server.api();
  final app = AppState(api: api);
  await app.signIn('st1270351@match-edu.ps', 'x');
  await app.loadPeriod();
  return (server, api, app);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('a pupil sits a quiz and sees the result ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final (server, api, app) = await _student();
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: QuizzesScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'student-quiz-list-$lang');
      await tester.tap(find.text(ar ? 'ابدأ الاختبار' : 'Start quiz'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(server.posts.single.body, {'quiz': 'MS-QZ-2026-00001'});
      expect(find.text('مشتقة x² هي'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      await tester.tap(find.text('2x'));
      await tester.pump();
      await tester.tap(find.text(ar ? 'السؤال التالي' : 'Next question'));
      await tester.pump();
      await tester.tap(find.text('خطأ'));
      await tester.pump();
      await tester.tap(find.text(ar ? 'السؤال التالي' : 'Next question'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'قاعدة الضرب');
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('14:58'), findsOneWidget);
      await shoot(tester, 'student-quiz-room-$lang');
      await tester.tap(find.text(ar ? 'تسليم' : 'Hand in').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(ar ? 'تسليم' : 'Hand in').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(server.posts.last.method, 'quizzes.submit_attempt');
      expect(server.posts.last.body, {
        'attempt': 'MS-QA-2026-00031',
        'answers': [
          {'idx': 1, 'answer': 'A'},
          {'idx': 2, 'answer': 'B'},
          {'idx': 3, 'answer': 'قاعدة الضرب'},
        ],
      });
      expect(find.text('4 / 6'), findsOneWidget);
      // «B» is shown as the option's words.
      expect(
        find.textContaining(ar ? 'الصحيحة: صح' : 'correct: صح'),
        findsOneWidget,
      );
      await shoot(tester, 'student-quiz-result-$lang');
      await tester.tap(find.text(ar ? 'إغلاق' : 'Close'));
      await tester.pumpAndSettle();
    });
  }
}
