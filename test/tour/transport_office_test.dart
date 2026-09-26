// The office's transport: edit a route's stops and remove a pupil from one.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/transport_office_screen.dart';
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
    testWidgets('edit a route and unassign a pupil ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['resources.save_route'] = (_) => {'id': 'x'};
      server.onPost['resources.delete_transport_assignment'] = (_) => {};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const Scaffold(body: TransportOfficeScreen()),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'transport-office-$lang');

      await tester.tap(find.text('الخط الجنوبي - بيتونيا'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تعديل' : 'Edit'));
      await tester.pumpAndSettle();
      final stops = find.byType(TextField).at(8);
      final before = tester.widget<TextField>(stops).controller!.text;
      await tester.enterText(stops, '$before\nمحطة جديدة');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final saved =
          server.posts
                  .singleWhere((p) => p.method == 'resources.save_route')
                  .body['payload']
              as Map;
      expect(saved['id'], 'K12-RTE-2026-00004');
      expect((saved['stops'] as List).last, 'محطة جديدة');
      expect(saved['departure_time'], '07:00:00');

      await tester.tap(
        find.textContaining(ar ? 'الطلاب المسجّلون' : 'Assigned pupils'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('آدم سامر النجار').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'إلغاء التسجيل' : 'Remove'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere(
              (p) => p.method == 'resources.delete_transport_assignment',
            )
            .body,
        {'assignment': 'MS-TRA-2026-00038'},
      );
    });
  }
}
