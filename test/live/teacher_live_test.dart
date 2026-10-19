// Teacher features against the real test3 server.
//
//   flutter test test/live/teacher_live_test.dart \
//     --dart-define=TEACHER_PW=... [--dart-define=LIVE_BASE=https://test3.matchprosys.com]
//
// Skipped without a password. It signs in as teacher@match-edu.ps, who teaches
// «رياضيات /12» in «توجيهي - أ», and exercises every teacher call the app
// makes, putting back whatever it changes.
@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/api/staff_api.dart';
import 'package:match_education/api/teacher_api.dart';
import 'package:match_education/screens/staff/behaviour_screen.dart';
import 'package:match_education/screens/staff/announcement_form_screen.dart';
import 'package:match_education/screens/staff/office_hours_screen.dart';
import 'package:match_education/screens/staff/drive_screen.dart';
import 'package:match_education/screens/staff/resource_form_screen.dart';
import 'package:match_education/screens/staff/results_screens.dart';
import 'package:match_education/screens/staff/specialist_forms_screen.dart';
import 'package:match_education/screens/activities_screen.dart';
import 'package:match_education/screens/conversation_screens.dart';
import 'package:match_education/screens/mail_compose_screen.dart';
import 'package:match_education/screens/staff/subjects_screen.dart';
import 'package:match_education/screens/teacher/grade_calculation_screen.dart';
import 'package:match_education/screens/teacher/term_screen.dart';
import 'package:match_education/models/json.dart';

const _pw = String.fromEnvironment('TEACHER_PW');
const _base = String.fromEnvironment(
  'LIVE_BASE',
  defaultValue: 'https://test3.matchprosys.com',
);
const section = 'توجيهي - أ';
const course = 'رياضيات /12';
const student = 'EDU-STU-2026-00351';

late Api api;
final liveCreated = <String>[];

Future<T> ok<T>(Future<T> call) async {
  try {
    return await call;
  } on ApiError catch (e) {
    fail('server refused: ${e.status} ${e.message} / ${e.messageAr}');
  }
}

void main() {
  if (_pw.isEmpty) {
    test('live teacher tests', () {}, skip: 'no TEACHER_PW');
    return;
  }

  setUpAll(() async {
    api = Api(
      ApiClient(baseUrl: _base, logger: ApiLogger(), store: MemoryTokenStore()),
    );
    final session = await api.login('teacher@match-edu.ps', _pw);
    expect(session.role.name, 'teacher');
    final period = await api.academicContext();
    final current = period.terms.firstWhere((t) => !t.closed);
    await ok(
      api.setPeriod(
        academicYear: current.academicYear,
        academicTerm: current.name,
      ),
    );
    expect((await api.academicContext()).canWrite, isTrue);
  });

  group('marks and plan', () {
    test('classes and subjects', () async {
      final classes = await ok(api.teacherClasses());
      final row = classes.firstWhere((c) => c.str('name') == section);
      expect(row.strs('taught_subjects'), contains(course));
      final subjects = await ok(api.subjectsOf(section));
      expect(subjects.map((s) => s.str('id')), contains(course));
    });

    test('plan reads and saves unchanged', () async {
      final plan = await ok(api.assessmentPlan(course));
      final categories = [
        for (final q in plan.objs('quarters'))
          for (final c in q.objs('categories'))
            {
              'quarter': q.str('name'),
              'name': c.str('name'),
              'type': c.str('type'),
              'weight': c.dbl('weight'),
              'children': [
                for (final ch in c.objs('children'))
                  {'name': ch.str('name'), 'maxScore': ch.dbl('maxScore')},
              ],
            },
      ];
      expect(categories, isNotEmpty);
      final res = await ok(
        api.saveAssessmentPlan(course: course, categories: categories),
      );
      expect(res.str('scheme'), isNotEmpty);
    });

    test('a plan that does not add up is refused with the reason', () async {
      try {
        await api.saveAssessmentPlan(
          course: course,
          categories: [
            {
              'quarter': 'الربع الأول',
              'name': 'x',
              'type': 'Exam',
              'weight': 1,
              'children': [
                {'name': 'y', 'maxScore': 10},
              ],
            },
          ],
        );
        fail('should have been refused');
      } on ApiError catch (e) {
        expect(e.messageAr, contains('يجب أن يكون'));
      }
    });

    test('sheet, save, publish, schedule, exclude, curve, aggregation', () async {
      var sheet = await ok(api.entrySheet(section, course));
      expect(sheet.objs('components'), isNotEmpty);
      final term = sheet.strOr('academic_term');
      const quiz = 'اختبار قصير (2)';

      await ok(
        api.saveMarksGrid(
          studentGroup: section,
          course: course,
          academicTerm: term,
          columns: [
            {
              'component_name': quiz,
              'component_type': 'Quiz',
              'max_score': 20.0,
              'weight': 0.0,
              'marks': [
                {'student': student, 'score': 17.5},
              ],
            },
          ],
        ),
      );
      sheet = await ok(api.entrySheet(section, course));
      final entries = sheet
          .objs('rows')
          .firstWhere((r) => r.str('student') == student)
          .objs('entries');
      expect(
        entries.firstWhere((e) => e.str('component_name') == quiz).dbl('score'),
        17.5,
      );

      await ok(
        api.publishComponent(
          studentGroup: section,
          course: course,
          componentName: quiz,
          academicTerm: term,
          published: true,
        ),
      );
      await ok(
        api.publishComponent(
          studentGroup: section,
          course: course,
          componentName: quiz,
          academicTerm: term,
          published: false,
        ),
      );

      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final date =
          '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
      await ok(
        api.scheduleRelease(
          studentGroup: section,
          course: course,
          componentName: quiz,
          releaseOn: date,
          academicTerm: term,
        ),
      );
      await ok(
        api.scheduleRelease(
          studentGroup: section,
          course: course,
          componentName: quiz,
          releaseOn: null,
          academicTerm: term,
        ),
      );

      await ok(
        api.excludeColumn(
          studentGroup: section,
          course: course,
          componentName: quiz,
          excluded: true,
          academicTerm: term,
        ),
      );
      await ok(
        api.excludeColumn(
          studentGroup: section,
          course: course,
          componentName: quiz,
          excluded: false,
          academicTerm: term,
        ),
      );

      await ok(
        api.curveColumn(
          studentGroup: section,
          course: course,
          componentName: quiz,
          points: 0.5,
          academicTerm: term,
        ),
      );
      await ok(
        api.curveColumn(
          studentGroup: section,
          course: course,
          componentName: quiz,
          points: -0.5,
          academicTerm: term,
        ),
      );
      sheet = await ok(api.entrySheet(section, course));
      final after = sheet
          .objs('rows')
          .firstWhere((r) => r.str('student') == student)
          .objs('entries');
      expect(
        after.firstWhere((e) => e.str('component_name') == quiz).dbl('score'),
        17.5,
      );
      final stat = sheet
          .objs('columns')
          .firstWhere((c) => c.str('component_name') == quiz);
      expect(stat.flag('excluded'), isFalse);
      expect(stat.strOr('release_on'), isNull);

      await ok(
        api.setAggregation(
          studentGroup: section,
          course: course,
          componentName: 'الاختبارات القصيرة',
          mode: 'best_n',
          n: 1,
          program: sheet.strOr('program'),
        ),
      );
      await ok(
        api.setAggregation(
          studentGroup: section,
          course: course,
          componentName: 'الاختبارات القصيرة',
          mode: 'sum',
          program: sheet.strOr('program'),
        ),
      );
    });

    test('reference reads', () async {
      final summary = await ok(api.classTermGrades(section, course));
      expect(summary.objs('rows'), isNotEmpty);
      final log = await ok(api.markChangeLog(section, course));
      expect(log.containsKey('changes'), isTrue);
      final exams = await ok(api.columnExams(section, course));
      expect(exams.containsKey('exams'), isTrue);
      final importable = await ok(api.importableAssignments(section, course));
      expect(importable, isA<List<Map<String, dynamic>>>());
    });

    test('importing homework marks, then restoring the column', () async {
      final importable = await ok(api.importableAssignments(section, course));
      final ready = importable.where((a) => a.integer('graded') > 0).toList();
      if (ready.isEmpty) return;
      final sheet = await ok(api.entrySheet(section, course));
      final before = sheet
          .objs('rows')
          .firstWhere((r) => r.str('student') == student)
          .objs('entries')
          .where((e) => e.str('component_name') == 'الواجبات')
          .map((e) => e.dbl('score'))
          .firstOrNull;
      await ok(
        api.importAssignment(
          assignment: ready.first.str('id'),
          componentName: 'الواجبات',
        ),
      );
      if (before != null) {
        await ok(
          api.saveMarksGrid(
            studentGroup: section,
            course: course,
            academicTerm: sheet.strOr('academic_term'),
            columns: [
              {
                'component_name': 'الواجبات',
                'component_type': 'Homework',
                'max_score': 10.0,
                'weight': 0.0,
                'marks': [
                  {'student': student, 'score': before},
                ],
              },
            ],
          ),
        );
      }
    });
  });

  group('homework', () {
    const asg = 'MS-ASG-2026-00010';
    test('list, upload, draft create and edit', () async {
      final list = await ok(api.teacherAssignments());
      expect(list.map((a) => a.str('id')), contains(asg));

      final dir = await Directory.systemTemp.createTemp('live');
      final file = File('${dir.path}/worksheet.txt')
        ..writeAsStringSync('ورقة عمل تجريبية');
      final uploaded = await ok(api.uploadAssignmentFile(file.path));
      expect(uploaded.str('file_url'), startsWith('/private/files/'));

      final existing = list
          .where((x) => x.str('title').startsWith('اختبار التطبيق'))
          .map((x) => x.str('id'))
          .firstOrNull;
      final created = await ok(
        api.saveAssignment({
          'id': ?existing,
          'title': 'اختبار التطبيق — مسودة (تُحذف)',
          'course': course,
          'student_group': section,
          'student_groups': [section],
          'due_date': '2026-12-31',
          'maximum_score': 10,
          'description': '<p>مسودة من اختبار التطبيق</p>',
          'submission_type': 'رفع ملف',
          'allow_late': 1,
          'allow_questions': 1,
          'notify_guardians': 0,
          'links': [
            {'title': 'رابط', 'url': 'https://example.com', 'kind': 'رابط'},
          ],
          'files': [
            {
              'file_url': uploaded.str('file_url'),
              'file_name': uploaded.str('file_name'),
            },
          ],
          'solution_body': '<p>الحل</p>',
          'solution_files': <Map<String, dynamic>>[],
          'solution_published': 0,
          'is_draft': 1,
        }),
      );
      final id = created.str('id');
      expect(id, isNotEmpty);
      if (existing == null) liveCreated.add('MS Assignment $id');

      final sheet = await ok(api.gradingSheet(id));
      expect(sheet.obj('assignment').flag('is_draft'), isTrue);
      expect(sheet.obj('assignment').objs('files'), hasLength(1));
      await ok(
        api.saveAssignment({
          ...sheet.obj('assignment'),
          'id': id,
          'title': 'اختبار التطبيق — مسودة معدّلة (تُحذف)',
          'is_draft': 1,
          'student_groups': [section],
          'course': course,
          'due_date': '2026-12-31',
        }),
      );
      final solution = await ok(api.solutionForEdit(id));
      expect(solution.str('body'), contains('الحل'));
    });

    test('grading, questions, solution and transfer, restored', () async {
      final sheet = await ok(api.gradingSheet(asg));
      final row = sheet
          .objs('students')
          .firstWhere((r) => r.str('student') == student);
      final before = row.dblOr('score');
      final beforeNote = row.strOr('teacher_note');

      await ok(
        api.saveGrades(asg, {
          student: {'score': 19.0, 'teacher_note': 'ملاحظة اختبار'},
        }),
      );
      final after = (await ok(
        api.gradingSheet(asg),
      )).objs('students').firstWhere((r) => r.str('student') == student);
      expect(after.dbl('score'), 19.0);
      expect(after.str('teacher_note'), 'ملاحظة اختبار');
      await ok(
        api.saveGrades(asg, {
          student: {'score': before, 'teacher_note': beforeNote ?? ''},
        }),
      );

      final q = await ok(api.assignmentQuestionsFor(asg));
      expect(q.containsKey('questions'), isTrue);

      final published = sheet.obj('assignment').flag('solution_published');
      await ok(api.publishSolution(asg, published: !published));
      await ok(api.publishSolution(asg, published: published));

      final plan = await ok(api.planComponents(section, course));
      expect(plan.objs('components'), isNotEmpty);

      // Transfer into the homework column, then put the column back.
      final marks = await ok(api.entrySheet(section, course));
      final hw = marks
          .objs('rows')
          .firstWhere((r) => r.str('student') == student)
          .objs('entries')
          .where((e) => e.str('component_name') == 'الواجبات')
          .map((e) => e.dbl('score'))
          .firstOrNull;
      final res = await ok(
        api.transferAssignmentMarks(assignment: asg, componentName: 'الواجبات'),
      );
      expect(res.integer('count'), greaterThan(0));
      if (hw != null) {
        await ok(
          api.saveMarksGrid(
            studentGroup: section,
            course: course,
            academicTerm: marks.strOr('academic_term'),
            columns: [
              {
                'component_name': 'الواجبات',
                'component_type': 'Homework',
                'max_score': 10.0,
                'weight': 0.0,
                'marks': [
                  {'student': student, 'score': hw},
                ],
              },
            ],
          ),
        );
      }
    });
  });

  group('quizzes', () {
    test('draft create, edit, results and review', () async {
      final list = await ok(api.teacherQuizzes());
      final real = list.firstWhere(
        (q) => q.str('student_group') == section && q.str('course') == course,
      );
      final existingQuiz = list
          .where((x) => x.str('title').startsWith('اختبار التطبيق'))
          .map((x) => x.str('id'))
          .firstOrNull;
      final created = await ok(
        api.saveQuiz({
          'id': ?existingQuiz,
          'title': 'اختبار التطبيق — مسودة (تُحذف)',
          'course': course,
          'student_group': section,
          'time_limit_minutes': 10,
          'attempts_allowed': 1,
          'pass_mark': 50,
          'opens_on': '',
          'closes_on': '',
          'show_answers_after': 'Immediately',
          'shuffle_questions': 0,
          'status': 'Draft',
          'instructions': '<p>تجربة</p>',
          'questions': [
            {
              'question_text': 'س١',
              'question_type': 'Multiple Choice',
              'marks': 2,
              'option_a': 'أ',
              'option_b': 'ب',
              'option_c': '',
              'option_d': '',
              'correct_answer': 'B',
              'explanation': '',
            },
            {
              'question_text': 'س٢',
              'question_type': 'True/False',
              'marks': 1,
              'option_a': 'صح',
              'option_b': 'خطأ',
              'option_c': '',
              'option_d': '',
              'correct_answer': 'A',
              'explanation': '',
            },
            {
              'question_text': 'س٣',
              'question_type': 'Short Answer',
              'marks': 1,
              'option_a': '',
              'option_b': '',
              'option_c': '',
              'option_d': '',
              'correct_answer': 'نعم',
              'explanation': '',
            },
          ],
        }),
      );
      final id = created.str('id');
      expect(id, isNotEmpty);
      if (existingQuiz == null) liveCreated.add('MS Quiz $id');
      final detail = await ok(api.quizDetail(id));
      expect(detail.objs('questions'), hasLength(3));
      expect(detail.str('status'), 'Draft');
      await ok(
        api.saveQuiz({
          ...detail,
          'id': id,
          'title': 'اختبار التطبيق — مسودة معدّلة (تُحذف)',
          'time_limit_minutes': 12,
          'status': 'Draft',
        }),
      );

      final results = await ok(api.quizResults(real.str('id')));
      final attempt = results.objs('attempts').firstOrNull;
      if (attempt != null) {
        final detailA = await ok(api.quizAttempt(attempt.str('id')));
        final first = detailA.objs('answers').first;
        // Re-save the mark it already has: exercises the call, changes nothing.
        await ok(
          api.reviewAttempt(attempt.str('id'), [
            {'idx': first.integer('idx'), 'marks_awarded': first.dbl('marks')},
          ]),
        );
        final again = await ok(api.quizAttempt(attempt.str('id')));
        expect(again.dbl('score'), detailA.dbl('score'));
      }
    });
  });

  group('exams', () {
    test('options, clashes, schedule, edit, refuse, delete', () async {
      final options = await ok(api.examFormOptions());
      expect(options.objs('groups').map((g) => g.str('id')), contains(section));
      expect(options.strs('courses'), contains(course));
      expect(options.strs('courses'), isNot(contains('الفيزياء - 12')));
      expect(
        options.objs('types').map((t) => t.str('code')),
        contains('Final'),
      );

      // A school day three weeks out, after lessons (a lesson is a hard clash).
      var day = DateTime.now().add(const Duration(days: 21));
      Map<String, dynamic> check;
      for (;;) {
        check = await ok(
          api.examConflicts(
            studentGroup: section,
            date: _iso(day),
            fromTime: '15:00:00',
            toTime: '16:00:00',
          ),
        );
        if (check.strOr('holiday') == null) break;
        day = day.add(const Duration(days: 1));
      }
      expect(check.containsKey('students'), isTrue);

      final payload = <String, dynamic>{
        'title': 'اختبار التطبيق — امتحان',
        'student_group': section,
        'course': course,
        'exam_type': 'Oral',
        'schedule_date': _iso(day),
        'from_time': '15:00:00',
        'to_time': '16:00:00',
        'max': 20,
      };
      Map<String, dynamic> saved;
      try {
        saved = await api.saveExam(payload);
      } on ApiError catch (e) {
        // Pupils with something else that day: the table, then a confirm.
        expect(
          asMap(e.data).flag('needs_confirmation'),
          isTrue,
          reason: e.messageAr,
        );
        saved = await ok(
          api.saveExam({...payload, 'acknowledge_conflicts': 1}),
        );
      }
      var id = saved.str('id');
      expect(id, isNotEmpty);

      try {
        var exam = (await ok(
          api.examSchedule(),
        )).objs('exams').firstWhere((e) => e.str('id') == id);
        expect(exam.str('from_time'), '15:00');
        expect(exam.str('exam_type'), 'Oral');
        expect(exam.dbl('max'), 20);

        // Edit: later and longer.
        final edited = await ok(
          api.saveExam({
            ...payload,
            'id': id,
            'from_time': '15:30:00',
            'to_time': '16:45:00',
            'acknowledge_conflicts': 1,
          }),
        );
        id = edited.str('id', id);
        exam = (await ok(
          api.examSchedule(),
        )).objs('exams').firstWhere((e) => e.str('id') == id);
        expect(exam.str('from_time'), '15:30');
        expect(exam.integer('duration'), 75);

        // The end before the start is refused.
        await expectLater(
          api.saveExam({...payload, 'id': id, 'to_time': '14:00:00'}),
          throwsA(isA<ApiError>()),
        );
      } finally {
        await ok(api.deleteExam(id));
      }
      final after = await ok(api.examSchedule());
      expect(after.objs('exams').map((e) => e.str('id')), isNot(contains(id)));
    });
  });

  group('lesson log and plans', () {
    test('record a lesson from the day, attach, edit, delete', () async {
      // The last school day with her lessons on it.
      var day = DateTime.now();
      Map<String, dynamic> slots = const {};
      for (var i = 0; i < 10; i++) {
        slots = await ok(api.daySlots(date: _iso(day)));
        if (slots.objs('slots').isNotEmpty) break;
        day = day.subtract(const Duration(days: 1));
      }
      final slot = slots.objs('slots').first;
      expect(slot.str('course'), course);

      final dir = await Directory.systemTemp.createTemp('mlog');
      final file = File('${dir.path}/notes.txt')..writeAsStringSync('اختبار');
      final up = await ok(api.uploadClassLogFile(file.path));
      expect(up.str('file_url'), isNotEmpty);

      final saved = await ok(
        api.saveClassLog({
          'timetable_slot': slot.str('slot'),
          'student_group': slot.str('student_group'),
          'course': slot.str('course'),
          'date': _iso(day),
          'topic': 'اختبار التطبيق — حصة',
          'what_was_done': '<p>تجربة</p>',
          'homework': '',
          'notes': 'داخلي',
          'is_published': 0,
          'attachments': [up],
        }),
      );
      final id = saved.str('id');
      try {
        final logs = await ok(
          api.staffClassLogs(studentGroup: slot.str('student_group')),
        );
        final log = logs.firstWhere((l) => l.str('id') == id);
        expect(log.str('from_time'), slot.str('from_time'));
        expect(log.flag('is_published'), isFalse);
        expect(log.str('notes'), 'داخلي');
        expect(log.objs('attachments'), hasLength(1));
        final after = await ok(api.daySlots(date: _iso(day)));
        expect(
          after
              .objs('slots')
              .firstWhere((s) => s.str('slot') == slot.str('slot'))
              .str('log'),
          id,
        );

        await ok(
          api.saveClassLog({
            ...log,
            'log': id,
            'topic': 'اختبار التطبيق — معدّل',
            'attachments': <Object>[],
          }),
        );
        final edited = await ok(api.staffClassLog(id));
        expect(edited.str('topic'), 'اختبار التطبيق — معدّل');
        expect(edited.objs('attachments'), isEmpty);

        // Tomorrow is a plan, not a record.
        await expectLater(
          api.saveClassLog({
            'student_group': section,
            'date': _iso(DateTime.now().add(const Duration(days: 1))),
          }),
          throwsA(isA<ApiError>()),
        );
      } finally {
        await ok(api.deleteClassLog(id));
      }
    });

    test('prepare a lesson, read it back, delete it', () async {
      final week = await ok(api.weekTimetable());
      final lesson = week.values
          .expand((s) => s)
          .firstWhere((s) => !s.cancelled && !s.hasPlan);
      final before = await ok(api.lessonPlan(lesson.id));
      expect(before.flag('can_edit'), isTrue);
      await ok(
        api.saveLessonPlan({
          'course_schedule': lesson.id,
          'title': 'اختبار التطبيق — تحضير',
          'objectives': '<p>هدف</p>',
          'content': '',
          'homework': '<p>واجب</p>',
          'resources': '',
          'notes': 'خاص',
          'is_published': 0,
        }),
      );
      try {
        final plan = (await ok(api.lessonPlan(lesson.id))).obj('plan');
        expect(plan.str('title'), 'اختبار التطبيق — تحضير');
        expect(plan.flag('is_published'), isFalse);
        expect(plan.str('notes'), 'خاص');
      } finally {
        await ok(api.deleteLessonPlan(lesson.id));
      }
      expect((await ok(api.lessonPlan(lesson.id)))['plan'], isNull);
    });
  });

  group('attendance', () {
    test('register, report, holidays; re-save changes nothing', () async {
      final groups = await ok(api.attendanceGroups());
      expect(groups.map((g) => g.str('name')), contains(section));
      final report = await ok(api.groupAttendanceReport(section));
      expect(report.containsKey('chronic_absentees'), isTrue);
      final holidays = await ok(api.upcomingHolidays());
      expect(holidays.objs('holidays'), isNotEmpty);

      // A day already recorded: send it back as it stands.
      final day = report.objs('rows').lastWhere((r) => r.dbl('present') > 0);
      final sheet = await ok(api.attendanceSheet(section, day.str('date')));
      final row = sheet
          .objs('students')
          .firstWhere((r) => r.strOr('status') != null);
      final res = await ok(
        api.saveAttendance(section, day.str('date'), [
          {
            'student': row.str('student'),
            'status': row.str('status'),
            'reason': row.str('reason'),
          },
        ]),
      );
      expect(res.integer('unchanged'), 1);
      expect(res.integer('created') + res.integer('updated'), 0);

      // "Late" is not a status the register can hold.
      await expectLater(
        api.saveAttendance(section, day.str('date'), [
          {'student': row.str('student'), 'status': 'Late', 'reason': ''},
        ]),
        throwsA(isA<ApiError>()),
      );
      final again = await ok(api.attendanceSheet(section, day.str('date')));
      expect(
        again
            .objs('students')
            .firstWhere((r) => r.str('student') == row.str('student'))
            .str('status'),
        row.str('status'),
      );
    });
  });

  group('student file', () {
    test('dossier and documents, read-only for a teacher', () async {
      final d = await ok(api.studentDossier(student));
      expect(d.obj('profile').str('id'), student);
      expect(d['billing'], isNull);
      for (final k in [
        'attendance',
        'grades',
        'behaviour',
        'health',
        'services',
        'timetableGrid',
      ]) {
        expect(d[k], isA<Map<String, dynamic>>(), reason: k);
      }
      final files = await ok(api.attachmentsOf('Student', student));
      expect(files.flag('canWrite'), isFalse);
      // The server refuses what the screen does not offer.
      final dir = await Directory.systemTemp.createTemp('mdoc');
      final f = File('${dir.path}/x.txt')..writeAsStringSync('x');
      await expectLater(
        api.uploadRecordAttachment('Student', student, f.path),
        throwsA(isA<ApiError>()),
      );
    });
  });

  group('assessment forms', () {
    test('create and delete a form; fill, publish and hide a class', () async {
      final meta = await ok(api.evaluationForms());
      final made = await ok(
        api.saveEvaluationForm({
          'title': 'اختبار التطبيق — نموذج',
          'form_type': 'سلوك',
          'scale_type': 'نعم/لا',
          'criteria': [
            {
              'category': '',
              'item': 'بند تجريبي',
              'max_score': 0,
              'sort_order': 0,
            },
          ],
          'scale': [
            for (final (i, o) in asMaps(meta.obj('presets')['نعم/لا']).indexed)
              {...o, 'sort_order': i},
          ],
        }),
      );
      final id = made.str('id');
      final listed = await ok(api.evaluationForms());
      final row = listed.objs('forms').firstWhere((f) => f.str('id') == id);
      expect(row.flag('can_edit'), isTrue);
      final gone = await ok(api.deleteEvaluationForm(id));
      expect(gone.flag('deactivated'), isFalse);

      // The sample form: fill the class, show it, hide it again.
      final form = listed
          .objs('forms')
          .firstWhere(
            (f) => f.str('scale_type') == 'مقياس' && f.flag('can_edit'),
          );
      final grid = await ok(api.evaluationGrid(form.str('id'), section));
      final pupil = grid.objs('students').first;
      final answers = grid.obj('answers').obj(pupil.str('id'));
      await ok(
        api.saveEvaluationGrid({
          'form': form.str('id'),
          'student_group': section,
          'rows': {
            pupil.str('id'): {
              'values': {
                for (final e in answers.entries)
                  e.key: {'value': asMap(e.value).str('value')},
              },
            },
          },
        }),
      );
      final again = await ok(api.evaluationGrid(form.str('id'), section));
      final entry = again.objs('students').first;
      expect(entry.dbl('total'), pupil.dbl('total'));
      final wasShown = entry.flag('is_published');
      await ok(api.publishEvaluations([entry.str('entry')], !wasShown));
      await ok(api.publishEvaluations([entry.str('entry')], wasShown));

      // A section she does not teach is refused.
      await expectLater(
        api.evaluationGrid(form.str('id'), 'Not-A-Class'),
        throwsA(isA<ApiError>()),
      );
    });
  });

  group('behaviour', () {
    test('record, edit, delete her own; others refused', () async {
      final page = await ok(api.staffBehaviour());
      final saved = await ok(
        api.saveBehaviourRecord({
          'student': student,
          'record_type': 'Positive',
          'points': 2,
          'category': 'Participation,Helpfulness',
          'description': 'اختبار التطبيق — سلوك',
          'parent_notified': 0,
        }),
      );
      final id = saved.str('id');
      try {
        final mine = (await ok(
          api.staffBehaviour(student: student),
        )).objs('items').firstWhere((r) => r.str('id') == id);
        expect(mine.flag('can_edit'), isTrue);
        expect(mine.str('category'), 'Participation,Helpfulness');
        await ok(
          api.saveBehaviourRecord({'id': id, 'student': student, 'points': 3}),
        );
        final again = (await ok(
          api.staffBehaviour(student: student),
        )).objs('items').firstWhere((r) => r.str('id') == id);
        expect(again.integer('points'), 3);
      } finally {
        await ok(api.deleteBehaviourRecord(id));
      }

      // A colleague's record: not hers to change or delete.
      final theirs = page.objs('items').firstWhere((r) => !r.flag('can_edit'));
      await expectLater(
        api.deleteBehaviourRecord(theirs.str('id')),
        throwsA(isA<ApiError>()),
      );
      await expectLater(
        api.saveBehaviourRecord({
          'id': theirs.str('id'),
          'student': theirs.str('student'),
          'description': 'x',
        }),
        throwsA(isA<ApiError>()),
      );
      // A pupil she does not teach.
      await expectLater(
        api.saveBehaviourRecord({'student': 'EDU-STU-2026-00001', 'points': 1}),
        throwsA(isA<ApiError>()),
      );
    });
  });

  group('resources', () {
    test('publish with a file, edit, delete', () async {
      final options = await ok(api.resourceOptions());
      expect(options.strs('courses'), contains(course));
      final dir = await Directory.systemTemp.createTemp('mres');
      final f = File('${dir.path}/summary.txt')..writeAsStringSync('ملخص');
      final up = await ok(api.uploadAssignmentFile(f.path));
      final saved = await ok(
        api.saveResource({
          'title': 'اختبار التطبيق — مصدر',
          'course': course,
          'student_group': section,
          'resource_type': 'Document',
          'status': 'Draft',
          'external_url': '',
          'topic': '',
          'description': '',
          'files': [up],
        }),
      );
      final id = saved.str('id');
      try {
        Map<String, dynamic> find() => {};
        Future<Map<String, dynamic>> fetch() async =>
            (await ok(api.listResources()))
                .objs('subjects')
                .expand((g) => g.objs('items'))
                .firstWhere((r) => r.str('id') == id, orElse: find);
        final r = await fetch();
        expect(r.flag('can_edit'), isTrue);
        expect(r.str('status'), 'Draft');
        expect(r.objs('files'), hasLength(1));
        await ok(
          api.saveResource({
            ...r,
            'id': id,
            'course': course,
            'resource_type': 'Worksheet',
            'files': r.objs('files'),
          }),
        );
        expect((await fetch()).str('type'), 'Worksheet');
      } finally {
        await ok(api.deleteResource(id));
      }
    });
  });

  group('office hours and announcements', () {
    test('office hours round trip, restored', () async {
      final before = await ok(api.myOfficeHours());
      final original = [
        for (final h in before.objs('hours'))
          {
            for (final k in [
              'day',
              'from_time',
              'to_time',
              'slot_minutes',
              'location',
              'is_active',
              'allow_students',
              'allow_guardians',
              'notes',
            ])
              k: h[k],
          },
      ];
      try {
        await ok(
          api.saveOfficeHours([
            ...original,
            {
              'day': 'Saturday',
              'from_time': '09:00',
              'to_time': '10:00',
              'slot_minutes': 20,
              'location': 'اختبار التطبيق',
              'is_active': true,
              'allow_students': true,
              'allow_guardians': true,
            },
          ]),
        );
        final after = await ok(api.myOfficeHours());
        expect(
          after.objs('hours').where((h) => h.str('day') == 'Saturday'),
          hasLength(1),
        );
        // Overlapping windows are refused.
        await expectLater(
          api.saveOfficeHours([
            {
              'day': 'Saturday',
              'from_time': '09:00',
              'to_time': '10:00',
              'slot_minutes': 15,
            },
            {
              'day': 'Saturday',
              'from_time': '09:30',
              'to_time': '10:30',
              'slot_minutes': 15,
            },
          ]),
          throwsA(isA<ApiError>()),
        );
      } finally {
        await ok(api.saveOfficeHours(original));
      }
    });

    test('a teacher cannot edit the office announcement', () async {
      final list = await ok(api.announcements());
      expect(list, isNotEmpty);
      await expectLater(
        api.saveAnnouncement({'id': list.first.id, 'title': list.first.title}),
        throwsA(isA<ApiError>()),
      );
    });
  });

  group('term marks', () {
    test('her subjects only; another subject cannot be handed in', () async {
      final mine = await ok(api.mySubmissions());
      final pairs = {
        for (final r in mine.objs('rows'))
          '${r.str('student_group')}|${r.str('course')}',
      };
      expect(pairs, {'$section|$course', 'توجيهي - ب|$course'});
      final overview = await ok(api.subjectOverview(section, course));
      expect(overview.objs('rows'), isNotEmpty);
      await expectLater(
        api.submitTerm(section, 'الفيزياء - 12'),
        throwsA(isA<ApiError>()),
      );
    });
  });

  group('results and certificates', () {
    test(
      'quarter certificate is a PDF; unpublished report card refused',
      () async {
        final q = await ok(api.quarters());
        final first = q.objs('quarters').first.str('name');
        final results = await ok(api.quarterResults(section, first));
        expect(results.objs('students'), isNotEmpty);
        final pdf = await api.client.download(
          'export.export_quarter_report_card',
          {'student': student, 'quarter': first, 'student_group': section},
        );
        expect(String.fromCharCodes(pdf.bytes.take(4)), '%PDF');
        await expectLater(
          api.client.download('export.export_report_card', {
            'student': student,
          }),
          throwsA(
            isA<ApiError>().having((e) => e.messageAr, 'messageAr', isNotEmpty),
          ),
        );
      },
    );
  });

  group('specialist forms', () {
    test('fill a section form, print it; another section refused', () async {
      final cats = await ok(api.formCategories());
      expect(
        cats.objs('categories').map((c) => c.str('key')),
        contains('counselling'),
      );
      final list = await ok(api.formTemplates('counselling'));
      final sectionForm = list
          .objs('templates')
          .firstWhere((t) => t.str('entryFor') == 'Section');
      final blank = await ok(api.printBlankForm(sectionForm.str('name')));
      expect(blank.str('html'), contains('<'));
      await expectLater(
        api.saveFormEntry({
          'template': sectionForm.str('name'),
          'studentGroup': 'Not-Her-Section',
          'status': 'مسودة',
          'values': <String, String>{},
          'notes': '',
        }),
        throwsA(isA<ApiError>()),
      );
      final saved = await ok(
        api.saveFormEntry({
          'template': sectionForm.str('name'),
          'studentGroup': section,
          'status': 'مسودة',
          'values': <String, String>{},
          'notes': 'اختبار التطبيق — نموذج',
        }),
      );
      liveCreated.add('MS Form Entry ${saved.str('name')}');
      final printed = await ok(api.printFormEntry(saved.str('name')));
      expect(printed.str('html'), isNotEmpty);
      final entries = await ok(api.formEntries('counselling'));
      expect(
        entries.objs('entries').map((e) => e.str('name')),
        contains(saved.str('name')),
      );
    });
  });

  group('my files', () {
    test('folder, upload, share, refuse a foreign class, clean up', () async {
      final folder = (await ok(
        api.createFolder('اختبار التطبيق — مجلد'),
      )).str('id');
      String? fileId;
      try {
        final dir = await Directory.systemTemp.createTemp('mdrv');
        final f = File('${dir.path}/notes.txt')..writeAsStringSync('ملاحظات');
        fileId = (await ok(
          api.uploadToDrive(f.path, folder: folder),
        )).str('id');
        await ok(
          api.setDriveSharing({
            'file': fileId,
            'shared_with_staff': 1,
            'is_published': 1,
            'student_group': section,
          }),
        );
        final inside = await ok(api.driveItems(folder: folder));
        final row = inside.objs('files').single;
        expect(row.flag('is_published'), isTrue);
        await expectLater(
          api.setDriveSharing({
            'file': fileId,
            'is_published': 1,
            'student_group': 'Not-Her-Class',
          }),
          throwsA(isA<ApiError>()),
        );
        await ok(
          api.renameDriveItem(folder, 'folder', 'اختبار التطبيق — معدّل'),
        );
        await ok(api.moveDriveItem(fileId, 'file'));
      } finally {
        if (fileId != null) await ok(api.deleteDriveItem(fileId, 'file'));
        await ok(api.deleteDriveItem(folder, 'folder'));
      }
    });
  });

  group('messages and subjects', () {
    test('audience: her sections and subject, the office', () async {
      final a = await ok(api.audience());
      expect(a.objs('groups').map((g) => g.str('id')), contains(section));
      expect(a.objs('courses').map((c) => c.str('id')), [course]);
      expect(
        a.objs('people').map((p) => p.str('user')),
        contains('secretary@match-edu.ps'),
      );
    });

    test('a conversation opens with its participants', () async {
      final inbox = await ok(api.conversations());
      if (inbox.isEmpty) return;
      final c = await ok(api.conversationOf(inbox.first.thread));
      expect(
        c.objs('participants').map((p) => p.str('user')),
        contains('teacher@match-edu.ps'),
      );
      expect(c.flag('observing'), isFalse);
    });

    test('an empty message is refused', () async {
      await expectLater(
        api.sendChat(body: '  ', recipients: ['secretary@match-edu.ps']),
        throwsA(isA<ApiError>()),
      );
    });

    test('her subjects only', () async {
      final rows = await ok(api.subjects());
      expect(rows.map((r) => r.str('id')), [course]);
    });
  });

  group('activities', () {
    test('create for her section, record attendance, not on others', () async {
      final made = await ok(
        api.saveActivityRecord({
          'title': 'نشاط اختبار التطبيق',
          'activity_type': 'Club',
          'status': 'Open',
          'start_date': _iso(DateTime.now().add(const Duration(days: 20))),
          'target_audience': 'Student Group',
          'student_group': section,
          'capacity': 5,
        }),
      );
      final id = made.str('id');
      String? enrolment;
      try {
        // «المدرسة كاملة» للإدارة وحدها.
        await expectLater(
          api.saveActivityRecord({
            'id': id,
            'title': 'نشاط اختبار التطبيق',
            'start_date': _iso(DateTime.now().add(const Duration(days: 20))),
            'target_audience': 'All',
          }),
          throwsA(isA<ApiError>()),
        );
        final joined = await ok(api.joinActivity(id, student: student));
        enrolment = joined.str('id');
        final p = await ok(api.participantsOf(id));
        expect(p.objs('rows').single.str('student'), student);
        final marked = await ok(
          api.markActivityAttendance([
            {'id': enrolment, 'attended': 1},
          ]),
        );
        expect(marked.integer('updated'), 1);
        final after = await ok(api.participantsOf(id));
        expect(after.objs('rows').single.flag('attended'), isTrue);

        // Someone else's activity: refused.
        final others = await ok(api.participantsOf('MS-ACT-2026-00002'));
        if (others.objs('rows').isNotEmpty) {
          final row = others.objs('rows').first;
          await expectLater(
            api.markActivityAttendance([
              {'id': row.str('id'), 'attended': row.flag('attended') ? 1 : 0},
            ]),
            throwsA(isA<ApiError>()),
          );
        }
      } finally {
        if (enrolment != null) await ok(api.leaveActivity(enrolment));
        await ok(
          api.saveActivityRecord({
            'id': id,
            'title': 'نشاط اختبار التطبيق',
            'status': 'Cancelled',
            'start_date': _iso(DateTime.now().add(const Duration(days: 20))),
            'target_audience': 'Student Group',
            'student_group': section,
          }),
        );
      }
    });
  });

  group('mail extras', () {
    test('a template: save, apply with its placeholders, delete', () async {
      await ok(
        api.saveMailTemplate({
          'title': 'قالب اختبار التطبيق',
          'subject': 'تذكير {اسم_المرسل}',
          'body': '<p>مرحباً</p>',
        }),
      );
      final list = await ok(api.mailTemplates());
      final t = list
          .objs('templates')
          .firstWhere((t) => t.str('title') == 'قالب اختبار التطبيق');
      expect(t.flag('mine'), isTrue);
      try {
        final applied = await ok(api.applyMailTemplate(t.str('name')));
        expect(applied.str('subject'), 'تذكير معلم تجريبي');
      } finally {
        await ok(api.deleteMailTemplate(t.str('name')));
      }
    });

    test('preview resolves an audience plus a named person', () async {
      final res = await ok(
        api.previewMailRecipients({
          'audience': 'my_class_guardians',
          'to': ['secretary@match-edu.ps'],
        }),
      );
      final users = res.objs('recipients').map((r) => r.str('user'));
      expect(users, contains('secretary@match-edu.ps'));
      expect(res.integer('total'), users.length);
    });

    test('a scheduled message pulled back becomes a draft', () async {
      final at = DateTime.now().add(const Duration(days: 30));
      final sent = await ok(
        api.saveMessage({
          'is_draft': 0,
          'subject': 'اختبار التطبيق — مجدولة',
          'body': '<p>لا تُرسل</p>',
          'to': ['secretary@match-edu.ps'],
          'scheduled_for': '${_iso(at)} 09:00:00',
        }),
      );
      final id = sent.str('id');
      expect(id, isNotEmpty);
      try {
        await ok(api.cancelScheduledMail(id));
      } finally {
        await ok(api.deleteDraft(id));
      }
    });

    test('recipient search finds the office', () async {
      final found = await ok(api.searchRecipients('سكر'));
      expect(found.map((c) => c.user), contains('secretary@match-edu.ps'));
    });
  });

  group('grade calculation', () {
    test('best-of rule changes the count, then back to all', () async {
      final before = await ok(api.computedMarks(section, course));
      Map<String, dynamic> quizzes(Map<String, dynamic> m) => m
          .objs('students')
          .first
          .objs('quarters')
          .first
          .objs('categories')
          .firstWhere((c) => c.str('category') == 'الاختبارات القصيرة');
      final cat = quizzes(before);
      expect(cat.str('rule'), 'all');
      final vars = {
        'student_group': section,
        'course': course,
        'category': 'الاختبارات القصيرة',
        'quarter': 'الربع الأول',
      };
      try {
        await ok(
          api.saveGradeRule({...vars, 'count_mode': 'best', 'count_n': 1}),
        );
        final after = quizzes(await ok(api.computedMarks(section, course)));
        expect(after.str('rule'), 'best');
        expect(after.objs('counted'), hasLength(1));
        expect(after.objs('dropped'), hasLength(1));
        // «أعلى 1» يحتسب الأفضل: لا تقلّ النسبة عن احتساب الجميع.
        expect(after.dbl('percent'), greaterThanOrEqualTo(cat.dbl('percent')));
      } finally {
        await ok(
          api.saveGradeRule({...vars, 'count_mode': 'all', 'count_n': 0}),
        );
      }
      expect(
        quizzes(await ok(api.computedMarks(section, course))).str('rule'),
        'all',
      );
    });
  });

  group('exams permissions', () {
    test("another teacher's subject in her section is refused", () async {
      Map<String, dynamic>? made;
      try {
        made = await api.saveExam({
          'title': 'اختبار التطبيق — صلاحية',
          'student_group': section,
          'course': 'الفيزياء - 12',
          'exam_type': 'Oral',
          'schedule_date': _iso(DateTime.now().add(const Duration(days: 22))),
          'from_time': '17:00:00',
          'to_time': '17:30:00',
          'max': 10,
          'acknowledge_conflicts': 1,
        });
      } on ApiError catch (e) {
        expect(e.kind, ApiFailure.auth, reason: '${e.status} ${e.message}');
        return;
      } finally {
        if (made != null) await api.deleteExam(made.str('id'));
      }
      fail('the server scheduled a physics exam for the maths teacher');
    });
  });

  tearDownAll(() {
    if (liveCreated.isNotEmpty) {
      // Records the tests could not remove through the app (no delete call
      // exists for them): listed for the server-side clean-up.
      File(
        'build/live_created.txt',
      ).writeAsStringSync('${liveCreated.join('\n')}\n', mode: FileMode.append);
    }
  });
}

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
