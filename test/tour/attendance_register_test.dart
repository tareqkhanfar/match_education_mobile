// The staff attendance register: statuses the server accepts, reasons for
// excused absences, mark-all, only changes sent, holidays and the report.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/attendance_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Map<String, dynamic> _class() => {
  // The recorded one-pupil sheet would win for its own date; this class is
  // the sheet for every date.
  for (final e in teacherLive.entries)
    if (!e.key.startsWith('attendance.get_group_sheet?')) e.key: e.value,
  // Any day: three pupils, one unmarked, one absent, one on legacy leave.
  'attendance.get_group_sheet': {
    'student_group': 'توجيهي - أ',
    'date': '2026-09-24',
    'students': [
      {
        'student': 'S1',
        'student_name': 'يوسف سامر النجار',
        'status': null,
        'reason': '',
      },
      {
        'student': 'S2',
        'student_name': 'آدم سامر النجار',
        'status': 'Absent',
        'reason': '',
      },
      {
        'student': 'S3',
        'student_name': 'ليان محمود',
        'status': 'Leave',
        'reason': 'مراجعة طبية',
      },
    ],
    'marked': 2,
    'total': 3,
  },
  'attendance.attendance_report?student_group=توجيهي - أ': {
    ...(teacherLive['attendance.attendance_report?student_group=توجيهي - أ']
        as Map<String, dynamic>),
    'chronic_absentees': [
      {
        'student': 'S2',
        'student_name': 'آدم سامر النجار',
        'rate': 65.0,
        'absent': 7,
      },
    ],
  },
};

/// Tall enough that the whole register is built.
void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 1500 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Step back from today until the day is not a recorded holiday.
Future<void> _schoolDay(WidgetTester tester, String lang) async {
  for (var i = 0; i < 4; i++) {
    if (find
        .textContaining(lang == 'ar' ? 'اليوم عطلة' : 'The school is closed')
        .evaluate()
        .isEmpty) {
      return;
    }
    await tester.tap(
      find.byTooltip(lang == 'ar' ? 'اليوم السابق' : 'Previous day'),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('register: mark, reasons, only changes saved ($lang)', (
      tester,
    ) async {
      tall(tester);
      final server = FakeServer(fixtures: _class());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const AttendanceScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await _schoolDay(tester, lang);
      // Nothing changed yet: nothing to save. Leave shows as excused with
      // its reason; there is no "late" (the server refuses it).
      expect(
        find.text(lang == 'ar' ? 'لا تغييرات' : 'No changes'),
        findsOneWidget,
      );
      expect(find.text('مراجعة طبية'), findsOneWidget);
      expect(find.byTooltip(lang == 'ar' ? 'متأخر' : 'Late'), findsNothing);
      // Future days are out of reach.
      // The day bar's «next» is chevron_right in both languages: the icon
      // mirrors itself in Arabic, its IconData does not change.
      final next = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_right_rounded),
          matching: find.byType(IconButton),
        ),
      );
      final today = DateTime.now();
      final onToday = find
          .textContaining(
            '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
          )
          .evaluate()
          .isNotEmpty;
      if (onToday) expect(next.onPressed, isNull);
      await shoot(tester, 'att-1-register-$lang');

      // S1 absent, S2 excused with a reason.
      final absent = lang == 'ar' ? 'غائب' : 'Absent';
      final excused = lang == 'ar' ? 'غائب بعذر' : 'Excused';
      await tester.tap(find.byTooltip(absent).at(0));
      await tester.tap(find.byTooltip(excused).at(1));
      await tester.pumpAndSettle();
      // [0] is the one-reason-for-all field (S3 is already excused).
      await tester.enterText(find.byType(TextField).at(1), 'وفاة في العائلة');
      await tester.pumpAndSettle();
      expect(
        find.text(lang == 'ar' ? 'غير محفوظ' : 'Not saved'),
        findsNWidgets(2),
      );
      await shoot(tester, 'att-2-pending-$lang');
      await tester.tap(
        find.text(lang == 'ar' ? 'حفظ الحضور (2)' : 'Save attendance (2)'),
      );
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == 'attendance.mark_attendance',
      );
      expect(save.body['student_group'], 'توجيهي - أ');
      expect(save.body['date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(save.body['entries'], [
        {'student': 'S1', 'status': 'Absent', 'reason': ''},
        {'student': 'S2', 'status': 'Excused', 'reason': 'وفاة في العائلة'},
      ]);
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('register: everyone excused, one reason for all ($lang)', (
      tester,
    ) async {
      tall(tester);
      final server = FakeServer(fixtures: _class());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const AttendanceScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await _schoolDay(tester, lang);
      await tester.tap(
        find.widgetWithText(ActionChip, lang == 'ar' ? 'غائب بعذر' : 'Excused'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'رحلة مدرسية');
      await tester.pumpAndSettle();
      expect(find.text('رحلة مدرسية'), findsNWidgets(4));
      await tester.tap(
        find.textContaining(lang == 'ar' ? 'حفظ الحضور' : 'Save attendance'),
      );
      await tester.pumpAndSettle();
      final entries =
          server.posts
                  .singleWhere((p) => p.method == 'attendance.mark_attendance')
                  .body['entries']
              as List;
      // S3 was already excused (as Leave): only its reason changed.
      expect(entries, [
        {'student': 'S1', 'status': 'Excused', 'reason': 'رحلة مدرسية'},
        {'student': 'S2', 'status': 'Excused', 'reason': 'رحلة مدرسية'},
        {'student': 'S3', 'status': 'Excused', 'reason': 'رحلة مدرسية'},
      ]);
    });

    testWidgets('register: section report ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: _class());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const AttendanceScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.text(lang == 'ar' ? '7 غياب' : '7 absent'),
        find.byType(ListView).first,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'att-3-report-$lang');
    });
  }
}
