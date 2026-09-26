// The student file for staff: every section, codes shown as words, the
// documents panel honouring the server's canWrite, and the list opening it.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/people_screen.dart';
import 'package:match_education/screens/staff/student_dossier_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _id = 'EDU-STU-2026-00351';

Map<String, dynamic> _asAdmin() => {
  ...teacherLive,
  ..._account,
  'auth.me': {
    ...(teacherLive['auth.me'] as Map<String, dynamic>),
    'role': 'admin',
  },
  'attachments.list_attachments?doctype=Student&name=$_id': {
    ...(teacherLive['attachments.list_attachments?doctype=Student&name=$_id']
        as Map<String, dynamic>),
    'canWrite': true,
    'attachments': [
      {
        'id': 'FILE-1',
        'fileName': 'شهادة الميلاد.pdf',
        'url': '/private/files/birth.pdf',
        'size': 120000,
        'sizeLabel': '117 KB',
        'extension': 'pdf',
        'uploadedBy': 'admin@match-edu.ps',
        'uploadedOn': '2026-09-20 10:00:00',
      },
    ],
    'total': 1,
  },
};

const _account = {
  'credentials.account_for': {
    "doctype": "Student",
    "name": "EDU-STU-2026-00351",
    "label": "الطالب",
    "hasAccount": true,
    "account": {
      "user": "st1270351@match-edu.ps",
      "username": "st1270351",
      "name": "يوسف سامر النجار",
      "enabled": true,
      "lastLogin": "2026-09-25 18:02:11",
      "mustChange": false,
    },
  },
};

Future<void> _tab(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(ChoiceChip, label);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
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
    // Captured when teachers could still open the file; the screens are the
    // office's now (2026-09-26), and the content is the same.
    testWidgets('dossier: every section ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: {...teacherLive, ..._account});
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const StudentDossierScreen(student: _id, name: 'يوسف سامر النجار'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('يوسف سامر النجار'), findsWidgets);
      expect(find.text('الواجبات'), findsWidgets); // a gradebook component
      await shoot(tester, 'dossier-1-marks-$lang');

      // No fees for a teacher: the server sends none.
      expect(
        find.widgetWithText(ChoiceChip, ar ? 'المالية' : 'Fees'),
        findsNothing,
      );

      await _tab(tester, ar ? 'الحضور' : 'Attendance');
      expect(
        find.text(ar ? 'آخر سجلات الحضور' : 'Latest records'),
        findsOneWidget,
      );
      await shoot(tester, 'dossier-2-attendance-$lang');

      await _tab(tester, ar ? 'الواجبات والاختبارات' : 'Homework & quizzes');
      expect(find.text('حل تمارين الاشتقاق — الوحدة الأولى'), findsOneWidget);

      await _tab(tester, ar ? 'السلوك' : 'Behaviour');
      // Codes become words: "Late Arrival" is never shown raw.
      expect(find.text('Late Arrival'), findsNothing);
      expect(find.text(ar ? 'تأخّر' : 'Late arrival'), findsWidgets);
      await shoot(tester, 'dossier-3-behaviour-$lang');

      await _tab(tester, ar ? 'الصحة' : 'Health');
      expect(find.text('O+'), findsOneWidget);
      if (ar) expect(find.text('Illness'), findsNothing);
      expect(find.text(ar ? 'مرض' : 'Illness'), findsOneWidget);

      await _tab(tester, ar ? 'الخدمات' : 'Services');
      expect(find.text('مقدمة في الرياضيات'), findsOneWidget);

      await _tab(tester, ar ? 'الجدول' : 'Timetable');
      expect(find.text(ar ? 'الأحد' : 'Sunday'), findsOneWidget);

      await _tab(tester, ar ? 'الأسرة والتسجيل' : 'Family & enrolment');
      expect(find.text('سامر خليل النجار'), findsOneWidget);
      expect(find.text(ar ? 'الأب' : 'Father'), findsOneWidget);
      await shoot(tester, 'dossier-4-family-$lang');

      // A teacher reads documents but cannot add or remove them.
      await _tab(tester, ar ? 'المستندات' : 'Documents');
      expect(find.text(ar ? 'رفع' : 'Upload'), findsNothing);
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('dossier: office staff manage documents ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _asAdmin());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const StudentDossierScreen(student: _id, name: 'يوسف سامر النجار'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await _tab(tester, ar ? 'المستندات' : 'Documents');
      expect(find.text(ar ? 'رفع' : 'Upload'), findsOneWidget);
      expect(find.text('شهادة الميلاد.pdf'), findsOneWidget);
      await shoot(tester, 'dossier-5-documents-$lang');
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'attachments.delete_attachment')
            .body,
        {'attachment': 'FILE-1'},
      );
    });
  }

  // The school's decision (2026-09-26): a student's file is for the office
  // alone. A teacher keeps «طلابي» as a list; the card opens nothing.
  testWidgets('a teacher cannot open a student\'s file', (tester) async {
    phone(tester);
    final server = FakeServer();
    final (api, app) = await teacher(server);
    await tester.pumpWidget(host(api, app, const PeopleScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('يوسف سامر النجار').first);
    await tester.pumpAndSettle();
    expect(find.byType(StudentDossierScreen), findsNothing);
  });
}
