// The office enrols a pupil and confirms a draft enrolment.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/enrollment_screen.dart';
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
    final ar = lang == 'ar';
    testWidgets('enrol a pupil, confirm a draft ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['enrollment.save_enrollment'] = (_) => {
        'id': 'EDU-ENR-NEW',
      };
      server.onPost['enrollment.submit_enrollment'] = (_) => {
        'id': 'EDU-ENR-DRAFT',
      };
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: EnrollmentScreen()), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(ar ? 'تسجيل جديد' : 'New enrolment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'اختر الطالب' : 'Choose the pupil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('anas').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'الصف الأول'));
      await tester.pumpAndSettle();
      expect(find.textContaining('رياضيات /1'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'أ'));
      await tester.pumpAndSettle();
      await shoot(tester, 'enrollment-form-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'enrollment.save_enrollment')
            .body['payload'],
        {
          'student': 'EDU-STU-2026-00345',
          'program': 'الصف الأول',
          'academicYear': '2026-2027',
          'academicTerm': null,
          'batch': 'أ',
          'submit': 1,
        },
      );

      await tester.tap(find.text('ليان النجار'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'اعتماد التسجيل' : 'Confirm'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'enrollment.submit_enrollment')
            .body,
        {'enrollment': 'EDU-ENR-DRAFT'},
      );
    });
  }
}
