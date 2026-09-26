// Principal features against the real test3 server.
//
//   flutter test test/live/admin_live_test.dart --dart-define=ADMIN_PW=...
//
// Skipped without a password. It signs in as admin@match-edu.ps and puts back
// whatever it changes — including the period the account had selected.
@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/api/teacher_api.dart';
import 'package:match_education/models/json.dart';
import 'package:match_education/screens/activities_screen.dart';
import 'package:match_education/screens/staff/subjects_screen.dart';

const _pw = String.fromEnvironment('ADMIN_PW');
const _base = String.fromEnvironment(
  'LIVE_BASE',
  defaultValue: 'https://test3.matchprosys.com',
);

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
    test('live admin tests', () {}, skip: 'no ADMIN_PW');
    return;
  }

  late ({String? year, String? term}) original;

  setUpAll(() async {
    api = Api(
      ApiClient(baseUrl: _base, logger: ApiLogger(), store: MemoryTokenStore()),
    );
    final session = await api.login('admin@match-edu.ps', _pw);
    expect(session.role.name, 'admin');
    final period = await api.academicContext();
    original = (year: period.academicYear, term: period.academicTerm);
    final current = period.terms.firstWhere((t) => !t.closed);
    await ok(
      api.setPeriod(
        academicYear: current.academicYear,
        academicTerm: current.name,
      ),
    );
  });

  tearDownAll(() async {
    await api.setPeriod(
      academicYear: original.year,
      academicTerm: original.term,
    );
    if (liveCreated.isNotEmpty) {
      File(
        'build/live_created.txt',
      ).writeAsStringSync('${liveCreated.join('\n')}\n', mode: FileMode.append);
    }
  });

  group('subjects', () {
    test('add, rename and delete a subject', () async {
      const name = 'مادة اختبار التطبيق';
      String? id;
      try {
        final made = await ok(
          api.saveSubject({
            'course_name': name,
            'department': '',
            'programs': ['الصف التاسع'],
          }),
        );
        id = made.str('id');
        expect(id, isNotEmpty);
        final found = await ok(api.subjects(search: name));
        expect(found.single.strs('grades'), ['الصف التاسع']);
        await ok(
          api.saveSubject({
            'id': id,
            'course_name': name,
            'department': '',
            'programs': ['الصف التاسع', 'الصف العاشر'],
          }),
        );
        final again = await ok(api.subjects(search: name));
        expect(again.single.strs('grades').toSet(), {
          'الصف التاسع',
          'الصف العاشر',
        });
        // A duplicate name is refused.
        await expectLater(
          api.saveSubject({'course_name': name}),
          throwsA(isA<ApiError>()),
        );
      } finally {
        if (id != null) await ok(api.deleteSubject(id));
      }
      expect(await ok(api.subjects(search: name)), isEmpty);
    });
  });

  group('activities', () {
    test('the office creates for the whole school and deletes', () async {
      final made = await ok(
        api.saveActivityRecord({
          'title': 'نشاط اختبار التطبيق',
          'activity_type': 'Other',
          'status': 'Planned',
          'start_date': '2026-12-01',
          'target_audience': 'All',
        }),
      );
      await ok(api.deleteActivity(made.str('id')));
      // And whatever the teacher's run left behind.
      final left = await ok(api.activities(search: 'نشاط اختبار التطبيق'));
      for (final a in left) {
        await ok(api.deleteActivity(a.str('id')));
      }
      expect(await ok(api.activities(search: 'نشاط اختبار التطبيق')), isEmpty);
    });
  });
}
