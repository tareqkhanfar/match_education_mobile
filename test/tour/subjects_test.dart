// Subjects: the teacher's own (read-only) and the office's full list with
// add, edit and delete.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/subjects_screen.dart';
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
    testWidgets('the teacher sees only her subjects ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: SubjectsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      expect(find.text('رياضيات /12'), findsOneWidget);
      expect(find.text('معلم تجريبي'), findsOneWidget);
      expect(find.text(ar ? 'إضافة مادة' : 'Add a subject'), findsNothing);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      await shoot(tester, 'subjects-teacher-$lang');

      await tester.tap(find.widgetWithText(ChoiceChip, 'الصف الأول'));
      await tester.pumpAndSettle();
      expect(
        server.gets,
        contains('academics.list_subjects?program=الصف الأول'),
      );
    });

    testWidgets('the principal adds and deletes subjects ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: adminLive);
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: SubjectsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      expect(find.text('الأحياء'), findsOneWidget);
      await shoot(tester, 'subjects-admin-$lang');

      await tester.tap(find.text(ar ? 'إضافة مادة' : 'Add a subject'));
      await tester.pumpAndSettle();
      // Nothing is sent without a name.
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      expect(
        find.text(ar ? 'اسم المادة مطلوب' : 'A name is required'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField).at(1), 'الروبوتات');
      await tester.tap(find.widgetWithText(FilterChip, 'التاسع'));
      await tester.pumpAndSettle();
      await shoot(tester, 'subjects-form-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(server.posts.single.method, 'academics.save_subject');
      expect(server.posts.single.body, {
        'payload': {
          'course_name': 'الروبوتات',
          'department': '',
          'programs': ['الصف التاسع'],
        },
      });

      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(server.posts.last.method, 'academics.delete_subject');
      expect(server.posts.last.body, {'course': 'الأحياء'});
    });
  }
}
