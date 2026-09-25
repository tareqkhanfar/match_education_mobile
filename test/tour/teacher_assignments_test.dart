// The teacher's homework: list, create, edit, grading, questions and transfer.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/teacher/assignment_form_screen.dart';
import 'package:match_education/screens/teacher/assignments_screen.dart';
import 'package:match_education/widgets/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _asg = 'MS-ASG-2026-00010';

/// The recorded data, plus one pupil question (test3 has none yet).
Map<String, dynamic> _withQuestion() => {
  ...teacherLive,
  'assignments.questions?assignment=$_asg': {
    'questions': [
      {
        'id': 'Q-1',
        'student': 'EDU-STU-2026-00351',
        'student_name': 'يوسف سامر النجار',
        'body': 'هل نكتب الحل في الدفتر أم نرفعه صورة؟',
        'asked_on': '2026-09-24 10:00:00',
        'answer': null,
      },
    ],
    'unanswered': 1,
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('homework list ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherAssignmentsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      // One homework, set for both sections: a card for each.
      expect(find.text('حل تمارين الاشتقاق — الوحدة الأولى'), findsNWidgets(2));
      expect(find.text('1/1'), findsWidgets);
      await shoot(tester, 'teacher-hw-1-list-$lang');
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('grading: marks, note, validation and save ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _withQuestion());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const AssignmentGradingScreen(assignmentId: _asg, title: 'x'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('يوسف سامر النجار'), findsOneWidget);
      await shoot(tester, 'teacher-hw-2-grading-$lang');

      // Over the maximum: flagged.
      await tester.enterText(find.byType(TextField).first, '25');
      await tester.pumpAndSettle();
      expect(
        find.textContaining(lang == 'ar' ? 'أكبر من 20' : 'Over 20'),
        findsOneWidget,
      );
      // A valid mark and a note, saved together.
      await tester.enterText(find.byType(TextField).first, '19');
      await tester.enterText(find.byType(TextField).at(1), 'أحسنت');
      await tester.pumpAndSettle();
      await tester.tap(
        find.textContaining(lang == 'ar' ? 'حفظ (1)' : 'Save (1)'),
      );
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == 'assignments.save_grades',
      );
      expect(save.body['payload'], {
        'assignment': _asg,
        'rows': {
          'EDU-STU-2026-00351': {'score': 19.0, 'teacher_note': 'أحسنت'},
        },
      });

      // What the pupil handed in.
      await tester.tap(
        find.text(lang == 'ar' ? 'ما سلّمه الطالب' : 'What was handed in'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('تم حل جميع التمارين'), findsOneWidget);
      await shoot(tester, 'teacher-hw-3-submission-$lang');

      // Questions: reply publicly.
      await tester.tap(find.text(lang == 'ar' ? 'الاستفسارات' : 'Questions'));
      await tester.pumpAndSettle();
      expect(
        find.text('هل نكتب الحل في الدفتر أم نرفعه صورة؟'),
        findsOneWidget,
      );
      await shoot(tester, 'teacher-hw-4-questions-$lang');
      await tester.tap(find.text(lang == 'ar' ? 'رد' : 'Reply'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'ارفعه صورة واضحة.');
      await tester.tap(find.text(lang == 'ar' ? 'إرسال' : 'Send'));
      await tester.pumpAndSettle();
      final reply = server.posts.singleWhere(
        (p) => p.method == 'assignments.answer_question',
      );
      expect(reply.body, {
        'question': 'Q-1',
        'answer': 'ارفعه صورة واضحة.',
        'is_public': 1,
      });

      // Menu: show the model answer, and transfer marks to the plan.
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          lang == 'ar' ? 'إظهار الحل للطلاب' : 'Show the answer to pupils',
        ),
      );
      await tester.pumpAndSettle();
      final sol = server.posts.singleWhere(
        (p) => p.method == 'assignments.publish_solution',
      );
      expect(sol.body, {'assignment': _asg, 'published': 1});

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          lang == 'ar'
              ? 'ترحيل العلامات إلى خطة التقييم'
              : 'Transfer marks to the plan',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('الواجبات'));
      await tester.pumpAndSettle();
      await shoot(tester, 'teacher-hw-5-transfer-$lang');
      await tester.tap(find.text(lang == 'ar' ? 'ترحيل' : 'Transfer'));
      await tester.pumpAndSettle();
      final tr = server.posts.singleWhere(
        (p) => p.method == 'gradebook.transfer_assignment_marks',
      );
      expect(tr.body, {'assignment': _asg, 'component_name': 'الواجبات'});
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('new homework: required fields and payload ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const AssignmentFormScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'teacher-hw-6-new-$lang');

      // Nothing filled: refused before any request.
      await tester.tap(find.text(lang == 'ar' ? 'نشر الواجب' : 'Publish'));
      await tester.pumpAndSettle();
      expect(
        server.posts.where((p) => p.method == 'assignments.save_assignment'),
        isEmpty,
      );
      // Let the message about the missing fields go.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'ورقة عمل النهايات');
      await tester.tap(find.text('توجيهي - أ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('رياضيات /12'));
      await tester.tap(find.byIcon(Icons.event_rounded));
      await tester.pumpAndSettle();
      // The date picker's confirm button (its label follows the locale).
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'نشر الواجب' : 'Publish'));
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == 'assignments.save_assignment',
      );
      final p = save.body['payload'] as Map<String, dynamic>;
      expect(p['title'], 'ورقة عمل النهايات');
      expect(p['course'], 'رياضيات /12');
      expect(p['student_group'], 'توجيهي - أ');
      expect(p['student_groups'], ['توجيهي - أ']);
      expect(p['maximum_score'], 100.0);
      expect(p['is_draft'], 0);
      expect(p['submission_type'], 'رفع ملف');
      expect(p.containsKey('id'), isFalse);
      expect(p['due_date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });

    testWidgets('edit homework keeps the description it did not touch ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const AssignmentFormScreen(assignmentId: _asg),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('حل تمارين الاشتقاق — الوحدة الأولى'), findsOneWidget);
      await shoot(tester, 'teacher-hw-7-edit-$lang');
      await tester.tap(find.byType(PrimaryButton));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'assignments.save_assignment')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['id'], _asg);
      // Sent back exactly as the web wrote it, not re-wrapped.
      expect(
        p['description'],
        '<p>حلّ التمارين 1–12 من صفحة 34 في كتاب الرياضيات، مع كتابة خطوات الحل كاملة.</p>',
      );
      expect(p['maximum_score'], 20.0);
      expect(p['due_date'], '2026-09-17');
    });
  }
}
