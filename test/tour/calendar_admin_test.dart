// The office keeps the school calendar: rename a holiday, then delete one.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/calendar_screen.dart';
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
    testWidgets('edit and delete a holiday ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['academic_context.save_holiday'] = (_) => {'list': 'x'};
      server.onPost['academic_context.delete_holiday'] = (_) => {};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: CalendarScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'إضافة عطلة' : 'Add a holiday'), findsOneWidget);

      await tester.tap(find.textContaining('2026-08-03').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'يوم المعلم');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'academic_context.save_holiday')
            .body,
        {
          'date': '2026-08-03',
          'description': 'يوم المعلم',
          'holiday': 'f0kh80s8m5',
        },
      );

      await tester.tap(find.textContaining('2026-08-10').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف العطلة' : 'Delete holiday'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'academic_context.delete_holiday')
            .body,
        {'holiday': 'op7506tg0h'},
      );
    });
  }
}
