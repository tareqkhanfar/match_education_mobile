// The office keeps sections: add a pupil to one, remove one, and create a
// new section.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/classes_screen.dart';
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
    testWidgets('roster and a new section ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['academics.set_class_students'] = (_) => {'count': 2};
      server.onPost['academics.save_class'] = (_) => {'id': 'x'};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ClassesScreen()), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('توجيهي - أ').first);
      await tester.pumpAndSettle();
      await shoot(tester, 'class-roster-office-$lang');
      await tester.tap(find.text(ar ? 'إضافة طالب' : 'Add a pupil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('anas').first);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'academics.set_class_students')
            .body['students'],
        '["EDU-STU-2026-00351","EDU-STU-2026-00345"]',
      );

      // The header's close comes first; the pupil's «remove» after it.
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'إخراج' : 'Remove').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .where((p) => p.method == 'academics.set_class_students')
            .last
            .body['students'],
        '[]',
      );
      // The list is empty now; close the sheet by its own close button.
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();

      await tester.tap(find.text(ar ? 'شعبة جديدة' : 'New section'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'الصف السابع - أ');
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي علمي'));
      await tester.enterText(find.byType(TextField).last, '30');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'academics.save_class')
            .body['payload'],
        {
          'student_group_name': 'الصف السابع - أ',
          'program': 'توجيهي علمي',
          'max_strength': 30,
        },
      );
    });
  }
}
