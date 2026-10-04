// The exam schedule: what every role sees, and the teacher's scheduling —
// create (with the clash confirmation), edit and delete.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/exams_screen.dart';
import 'package:match_education/screens/teacher/exam_form_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _mathA = 'EDU-ASP-2026-00021';

/// Tall enough that every exam card is built, not just the first screen.
void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 3200 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// The recorded data, signed in as someone other than the teacher.
Map<String, dynamic> _as(String role, {List<Map<String, dynamic>>? kids}) => {
  ...teacherLive,
  'auth.me': {
    ...(teacherLive['auth.me'] as Map<String, dynamic>),
    'role': role,
    'scope': {
      'student': role == 'student' ? 'EDU-STU-2026-00351' : null,
      'instructor': null,
      'guardian': role == 'parent' ? 'EDU-GRD-0001' : null,
      'students': role == 'student' ? ['EDU-STU-2026-00351'] : [],
      'children': kids ?? [],
    },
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
    testWidgets('teacher schedule: own subjects editable only ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ExamsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(lang == 'ar' ? 'جدولة امتحان' : 'Schedule an exam'),
        findsOneWidget,
      );
      expect(
        find.text(lang == 'ar' ? 'الامتحان القادم' : 'Next exam'),
        findsOneWidget,
      );
      await shoot(tester, 'exams-1-teacher-$lang');

      // Every card built: 8 exams, and she teaches maths in both sections only.
      tall(tester);
      await tester.pumpAndSettle();
      expect(find.text('امتحان منتصف الفصل — الرياضيات'), findsNWidgets(2));
      expect(find.text('امتحان منتصف الفصل — الفيزياء'), findsNWidgets(2));
      expect(find.byIcon(Icons.edit_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(2));

      // Section filter.
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - ب'));
      await tester.pumpAndSettle();
      expect(find.text('امتحان منتصف الفصل — الرياضيات'), findsOneWidget);

      // Nothing sat yet.
      await tester.tap(find.text(lang == 'ar' ? 'السابقة' : 'Past'));
      await tester.pumpAndSettle();
      expect(
        find.text(lang == 'ar' ? 'لا توجد امتحانات سابقة' : 'No past exams'),
        findsOneWidget,
      );
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('new exam: required fields, clashes, save anyway ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      var calls = 0;
      server.onPost['exams.save_exam'] = (body) {
        calls++;
        final payload = body['payload'] as Map<String, dynamic>;
        if (payload['acknowledge_conflicts'] != 1) {
          return Fail(
            data: {
              'conflicts':
                  teacherLive['exams.check_conflicts?schedule_date=2026-09-29&student_group=توجيهي - أ'],
              'needs_confirmation': true,
            },
            ar: 'لدى 1 طالباً امتحانات أخرى في هذا اليوم — راجع الجدول أدناه، ويمكنك المتابعة رغم ذلك.',
            en: '1 pupil(s) already sit something that day.',
          );
        }
        return {'id': 'EDU-ASP-NEW', 'message_ar': 'تم حفظ موعد الامتحان.'};
      };
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ExamsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(lang == 'ar' ? 'جدولة امتحان' : 'Schedule an exam'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ExamFormScreen), findsOneWidget);

      // Nothing chosen: refused here, nothing sent.
      await tester.tap(find.text(lang == 'ar' ? 'جدولة' : 'Schedule').last);
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'امتحان الوحدة الثانية',
      );
      await tester.tap(find.textContaining('توجيهي - أ'));
      await tester.tap(find.text(lang == 'ar' ? 'امتحان نصفي' : 'Midterm'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.event_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      // The clash check runs by itself once there is a date.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.text('يوسف سامر النجار'),
        find.byType(ListView).last,
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      expect(find.text('يوسف سامر النجار'), findsOneWidget);
      await shoot(tester, 'exams-2-new-$lang');
      final check = server.gets.lastWhere(
        (g) => g.startsWith('exams.check_conflicts'),
      );
      expect(check, contains('student_group=توجيهي - أ'));
      expect(check, contains('from_time=09:00:00'));
      expect(check, contains('to_time=10:30:00'));

      await tester.tap(find.text(lang == 'ar' ? 'جدولة' : 'Schedule').last);
      await tester.pumpAndSettle();
      expect(calls, 1);
      await shoot(tester, 'exams-3-confirm-$lang');
      await tester.tap(find.text(lang == 'ar' ? 'حفظ رغم ذلك' : 'Save anyway'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      final saves = server.posts.where((p) => p.method == 'exams.save_exam');
      final first = saves.first.body['payload'] as Map<String, dynamic>;
      final second = saves.last.body['payload'] as Map<String, dynamic>;
      expect(first['title'], 'امتحان الوحدة الثانية');
      expect(first['student_group'], 'توجيهي - أ');
      expect(first['course'], 'رياضيات /12');
      expect(first['exam_type'], 'Midterm');
      expect(first['from_time'], '09:00:00');
      expect(first['to_time'], '10:30:00');
      expect(first['max'], 100);
      expect(first['schedule_date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(first.containsKey('id'), isFalse);
      expect(first.containsKey('room'), isFalse);
      expect(first.containsKey('acknowledge_conflicts'), isFalse);
      expect(second, {...first, 'acknowledge_conflicts': 1});
      // Back on the schedule, which reloaded.
      expect(find.byType(ExamFormScreen), findsNothing);
    });

    testWidgets('edit keeps what it did not touch; room warning ($lang)', (
      tester,
    ) async {
      tall(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ExamsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_rounded).first);
      await tester.pumpAndSettle();
      phone(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('امتحان منتصف الفصل — الرياضيات'), findsOneWidget);
      await shoot(tester, 'exams-4-edit-$lang');

      // Pick a room: capacity 35 against 1 pupil, so no warning.
      // The form grew a «pick from the section's week» button above the
      // date, so the room field is built only once scrolled to.
      await tester.dragUntilVisible(
        find.byIcon(Icons.meeting_room_rounded),
        find
            .descendant(
              of: find.byType(ExamFormScreen),
              matching: find.byType(Scrollable),
            )
            .first,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.meeting_room_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('قاعة 101 (101)'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(lang == 'ar' ? 'سعة القاعة' : 'room seats'),
        findsNothing,
      );
      expect(find.text('قاعة 101 (101)'), findsOneWidget);
      await tester.tap(
        find.text(lang == 'ar' ? 'حفظ التعديلات' : 'Save changes'),
      );
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'exams.save_exam')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p, {
        'id': _mathA,
        'title': 'امتحان منتصف الفصل — الرياضيات',
        'student_group': 'توجيهي - أ',
        'course': 'رياضيات /12',
        'exam_type': 'Midterm',
        'schedule_date': '2026-09-29',
        'from_time': '14:00:00',
        'to_time': '15:30:00',
        'room': 'HTL-ROOM-2026-00001',
        'max': 50.0,
      });
      // The edit check leaves this exam itself out.
      expect(
        server.gets.lastWhere((g) => g.startsWith('exams.check_conflicts')),
        contains('exam=$_mathA'),
      );
    });

    testWidgets('delete asks first ($lang)', (tester) async {
      tall(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ExamsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      final del = server.posts.singleWhere(
        (p) => p.method == 'exams.delete_exam',
      );
      expect(del.body, {'exam': _mathA});
    });

    testWidgets('student sees the schedule, no tools ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: _as('student'));
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ExamsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('امتحان منتصف الفصل — الرياضيات'), findsWidgets);
      expect(
        find.text(lang == 'ar' ? 'جدولة امتحان' : 'Schedule an exam'),
        findsNothing,
      );
      expect(find.byIcon(Icons.edit_rounded), findsNothing);
      expect(
        server.gets.where((g) => g.startsWith('exams.form_options')),
        isEmpty,
      );
      await shoot(tester, 'exams-5-student-$lang');
    });
  }

  testWidgets('parent: the schedule of the child picked', (tester) async {
    phone(tester);
    final server = FakeServer(
      fixtures: _as(
        'parent',
        kids: [
          {'id': 'EDU-STU-2026-00351', 'name': 'يوسف سامر النجار'},
        ],
      ),
    );
    final (api, app) = await teacher(server);
    await tester.pumpWidget(host(api, app, const ExamsScreen()));
    await tester.pumpAndSettle();
    expect(
      server.gets.where((g) => g.startsWith('exams.schedule')).single,
      'exams.schedule?student=EDU-STU-2026-00351',
    );
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
  });
}
