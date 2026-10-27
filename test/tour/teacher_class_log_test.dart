// The lesson log for staff (the day's lessons, record, edit, delete) and the
// lesson plan sheet (prepare, show, delete; read-only for families).
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/screens/lesson_plan_sheet.dart';
import 'package:match_education/screens/teacher/class_log_screen.dart';
import 'package:match_education/screens/teacher/lesson_plan_form_screen.dart';
import 'package:match_education/widgets/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _lesson = 'EDU-CSH-2026-00999';

final _mine = {
  'id': 'MS-CLOG-0001',
  'date': '2026-09-20',
  'student_group': 'توجيهي - أ',
  'group_name': 'توجيهي - أ',
  'course': 'رياضيات /12',
  'topic': 'قواعد الاشتقاق',
  'what_was_done': '<p>شرحنا <b>قاعدة السلسلة</b> وحللنا ٥ تمارين.</p>',
  'homework': '<p>التمارين ١-٦ صفحة ٤٠</p>',
  'notes': 'الطالب يوسف يحتاج متابعة',
  'from_time': '08:50',
  'to_time': '09:35',
  'is_published': true,
  'created_by': 'teacher@match-edu.ps',
  'attachments': [
    {
      'file_url': '/private/files/worksheet.pdf',
      'file_name': 'worksheet.pdf',
      'file_size': 1200,
    },
  ],
};

final _theirs = {
  ..._mine,
  'id': 'MS-CLOG-0002',
  'topic': 'حصة بديلة',
  'is_published': false,
  'created_by': 'other@match-edu.ps',
  'attachments': <Map<String, dynamic>>[],
};

Map<String, dynamic> _withLogs() => {
  ...teacherLive,
  'class_log.list_logs': {
    'logs': [_mine, _theirs],
    'total': 2,
  },
};

Map<String, dynamic> _withPlan({bool canEdit = true, bool published = true}) =>
    {
      ...teacherLive,
      'lesson_plans.get_lesson_plan?course_schedule=$_lesson': {
        ...(teacherLive['lesson_plans.get_lesson_plan?course_schedule=$_lesson']
            as Map<String, dynamic>),
        'can_edit': canEdit,
        'plan': {
          'id': 'MS-LP-0001',
          'title': 'الاشتقاق الضمني',
          'objectives': '<p>أن يشتق الطالب دالة ضمنية.</p>',
          'content': '<ul><li>مراجعة</li><li>أمثلة</li></ul>',
          'homework': '<p>ورقة العمل</p>',
          'resources': 'https://example.com/a',
          'notes': canEdit ? 'ابدأ بمثال الدائرة' : null,
          'is_published': published,
          'prepared_on': '2026-09-24 20:00:00',
        },
      },
    };

final _slot = ScheduleSlot.fromJson({
  'id': _lesson,
  'from_time': '08:50',
  'to_time': '09:35',
  'subject': 'رياضيات /12',
  'teacher': 'معلم تجريبي',
  'class_name': 'توجيهي - أ',
  'has_plan': false,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('log: the day, then record a lesson from it ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherClassLogScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(lang == 'ar' ? '0 من 3 موثّقة' : '0 of 3 recorded'),
        findsOneWidget,
      );
      await shoot(tester, 'log-1-day-$lang');

      await tester.tap(find.text(lang == 'ar' ? 'وثّقها' : 'Record').first);
      await tester.pumpAndSettle();
      expect(find.byType(ClassLogFormScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), 'قواعد الاشتقاق');
      await tester.enterText(
        find.byType(TextField).at(1),
        'شرحنا قاعدة السلسلة\nحللنا ٥ تمارين',
      );
      await tester.enterText(find.byType(TextField).at(2), 'التمارين ١-٦');
      await tester.pumpAndSettle();
      await shoot(tester, 'log-2-form-$lang');
      await tester.tap(find.text(lang == 'ar' ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'class_log.save_log')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['timetable_slot'], 'p1ejunmo33');
      expect(p['student_group'], 'توجيهي - أ');
      expect(p['course'], 'رياضيات /12');
      expect(p['topic'], 'قواعد الاشتقاق');
      expect(
        p['what_was_done'],
        '<p>شرحنا قاعدة السلسلة</p><p>حللنا ٥ تمارين</p>',
      );
      expect(p['homework'], '<p>التمارين ١-٦</p>');
      expect(p['is_published'], 1);
      expect(p['attachments'], isEmpty);
      expect(p.containsKey('log'), isFalse);
      // Never after today: a lesson that has not happened is a plan.
      expect(
        (p['date'] as String).compareTo(
          DateTime.now().toIso8601String().substring(0, 10),
        ),
        lessThanOrEqualTo(0),
      );
      expect(find.byType(ClassLogFormScreen), findsNothing);
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('log: records, own editable, edit keeps HTML ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _withLogs());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherClassLogScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.text('حصة بديلة'),
        find.byType(ListView).first,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      // Stored HTML is shown as text; internal notes shown to staff.
      expect(find.textContaining('<'), findsNothing);
      expect(find.text('الطالب يوسف يحتاج متابعة'), findsWidgets);
      expect(
        find.text(lang == 'ar' ? 'غير منشور' : 'Not published'),
        findsOneWidget,
      );
      await shoot(tester, 'log-3-records-$lang');
      // Hers can be changed; the other teacher's cannot.
      expect(find.byIcon(Icons.edit_rounded), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      expect(find.text('worksheet.pdf'), findsOneWidget);
      await tester.tap(find.text(lang == 'ar' ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'class_log.save_log')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['log'], 'MS-CLOG-0001');
      expect(p['date'], '2026-09-20');
      expect(p['what_was_done'], _mine['what_was_done']);
      expect(p['homework'], _mine['homework']);
      expect(p['notes'], 'الطالب يوسف يحتاج متابعة');
      expect(p['attachments'], [
        {
          'file_url': '/private/files/worksheet.pdf',
          'file_name': 'worksheet.pdf',
          'file_size': 1200,
        },
      ]);
      expect(p.containsKey('timetable_slot'), isFalse);

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((x) => x.method == 'class_log.delete_log')
            .body,
        {'log': 'MS-CLOG-0001'},
      );
    });

    testWidgets('plan: teacher prepares an empty lesson ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, LessonPlanSheet(slot: _slot), locale: lang),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'plan-1-empty-$lang');
      await tester.tap(
        find.text(lang == 'ar' ? 'حضّر هذه الحصة' : 'Prepare this lesson'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LessonPlanFormScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), 'الاشتقاق الضمني');
      await tester.enterText(
        find.byType(TextField).at(1),
        'أن يشتق دالة ضمنية',
      );
      // A new plan starts hidden from families: saved untouched, it is a draft.
      await tester.tap(find.text(lang == 'ar' ? 'حفظ التحضير' : 'Save plan'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere(
                    (x) => x.method == 'lesson_plans.save_lesson_plan',
                  )
                  .body['payload']
              as Map<String, dynamic>;
      expect(p, {
        'course_schedule': _lesson,
        'title': 'الاشتقاق الضمني',
        'objectives': '<p>أن يشتق دالة ضمنية</p>',
        'content': '',
        'homework': '',
        'resources': '',
        'notes': '',
        'is_published': 0,
      });
    });

    testWidgets('plan: copied to the same subject in other sections ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(
        fixtures: {
          ...teacherLive,
          'lesson_plans.copy_targets': {
            'lessons': [
              {
                'course_schedule': 'EDU-CSH-2026-01001',
                'class_name': 'الصف الأول - ب',
                'date': '2026-10-12',
                'from': '08:00',
                'hasPlan': false,
              },
              {
                'course_schedule': 'EDU-CSH-2026-01002',
                'class_name': 'الصف الأول - ج',
                'date': '2026-10-13',
                'from': '09:00',
                'hasPlan': true,
              },
            ],
          },
        },
      );
      server.onPost['lesson_plans.copy_lesson_plan'] = (_) => {
        'copied': 1,
        'skipped': 0,
      };
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, LessonPlanSheet(slot: _slot), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(lang == 'ar' ? 'حضّر هذه الحصة' : 'Prepare this lesson'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'الاشتقاق الضمني');
      await tester.tap(
        find.text(lang == 'ar' ? 'نسخ لشعب أخرى' : 'Copy to sections'),
      );
      await tester.pumpAndSettle();
      // Saved first: copying copies what is saved.
      expect(
        server.posts.where((x) => x.method == 'lesson_plans.save_lesson_plan'),
        hasLength(1),
      );
      await shoot(tester, 'plan-copy-$lang');
      // Nothing is ticked to begin with: the teacher picks the sections.
      expect(
        find.text(lang == 'ar' ? 'نسخ إلى 0 حصة' : 'Copy to 0 lessons'),
        findsOneWidget,
      );
      await tester.tap(find.text('الصف الأول - ب'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(lang == 'ar' ? 'نسخ إلى 1 حصة' : 'Copy to 1 lessons'),
      );
      await tester.pumpAndSettle();
      final copy = server.posts.singleWhere(
        (x) => x.method == 'lesson_plans.copy_lesson_plan',
      );
      expect(copy.body['source'], _lesson);
      expect(copy.body['targets'], '["EDU-CSH-2026-01001"]');
      expect(copy.body['overwrite'], 0);
    });

    testWidgets('plan: shown as text, draft flagged, delete ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _withPlan(published: false));
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, LessonPlanSheet(slot: _slot), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('أن يشتق الطالب دالة ضمنية.'), findsOneWidget);
      expect(find.textContaining('<'), findsNothing);
      expect(find.text('ابدأ بمثال الدائرة'), findsOneWidget);
      await shoot(tester, 'plan-2-draft-$lang');
      await tester.dragUntilVisible(
        find.text(lang == 'ar' ? 'حذف التحضير' : 'Delete plan'),
        find.byType(ListView).first,
        const Offset(0, -300),
      );
      await tester.tap(find.text(lang == 'ar' ? 'حذف التحضير' : 'Delete plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((x) => x.method == 'lesson_plans.delete_lesson_plan')
            .body,
        {'course_schedule': _lesson},
      );
    });

    testWidgets('plan: a family reads it, no tools, no tags ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _withPlan(canEdit: false));
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, LessonPlanSheet(slot: _slot), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('الاشتقاق الضمني'), findsOneWidget);
      expect(find.textContaining('<'), findsNothing);
      expect(find.byType(PrimaryButton), findsNothing);
      expect(find.text('ابدأ بمثال الدائرة'), findsNothing);
    });
  }
}
