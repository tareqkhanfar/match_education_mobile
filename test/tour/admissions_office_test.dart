// The office files a new application with its guardian.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/admissions_screen.dart';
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
    testWidgets('a new application ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 3200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['admissions.save_applicant'] = (_) => {'id': 'EDU-APP-NEW'};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: AdmissionsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'طلب جديد' : 'New application'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '401234567');
      await tester.enterText(find.byType(TextField).at(1), 'ليان');
      await tester.enterText(find.byType(TextField).at(4), 'النجار');
      await tester.tap(find.widgetWithText(ChoiceChip, 'الصف الأول'));
      await tester.tap(find.widgetWithText(ChoiceChip, ar ? 'أنثى' : 'Female'));
      await tester.tap(find.text(ar ? 'إضافة' : 'Add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سامر خليل النجار'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'الأب'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, ar ? 'إضافة' : 'Add'));
      await tester.pumpAndSettle();
      await shoot(tester, 'applicant-form-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final saved =
          server.posts
                  .singleWhere((p) => p.method == 'admissions.save_applicant')
                  .body['payload']
              as Map;
      expect(saved['idNumber'], '401234567');
      expect(saved['firstName'], 'ليان');
      expect(saved['lastName'], 'النجار');
      expect(saved['program'], 'الصف الأول');
      expect(saved['gender'], 'Female');
      expect(saved['guardians'], [
        {'guardian': 'EDU-GRD-2026-00009', 'relation': 'Father'},
      ]);
    });
  }
}
