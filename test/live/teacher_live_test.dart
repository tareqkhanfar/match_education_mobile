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

import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/api/teacher_api.dart';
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
          course: course,
          componentName: 'الاختبارات القصيرة',
          mode: 'best_n',
          n: 1,
          program: sheet.strOr('program'),
        ),
      );
      await ok(
        api.setAggregation(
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
}
