// The office keeps a pupil's health file: the record and clinic visits.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/health_office.dart';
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
    testWidgets('edit the record, log and edit a visit ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 3200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['wellbeing.save_health_record'] = (_) => {'id': 'HR-0001'};
      server.onPost['wellbeing.save_health_visit'] = (_) => {'id': 'VIS-2'};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const HealthFileScreen(
            student: 'EDU-STU-2026-00351',
            name: 'يوسف سامر النجار',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'health-file-$lang');

      await tester.tap(find.byWidgetPredicate((w) => w is ChoiceChip && !w.selected).first);
      await tester.tap(find.text(ar ? 'حفظ الملف الصحي' : 'Save health file'));
      await tester.pumpAndSettle();
      final rec =
          server.posts
                  .singleWhere(
                    (p) => p.method == 'wellbeing.save_health_record',
                  )
                  .body['payload']
              as Map;
      expect(rec['blood_group'], 'A+');
      expect(rec['allergies'], 'الفول السوداني');
      expect(rec['height_cm'], 150.0);

      await tester.tap(find.text('صداع'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'أُرسل للمنزل' : 'Sent home'));
      await tester.tap(find.text(ar ? 'حفظ' : 'Save').last);
      await tester.pumpAndSettle();
      final visit =
          server.posts
                  .singleWhere((p) => p.method == 'wellbeing.save_health_visit')
                  .body['payload']
              as Map;
      expect(visit['id'], 'VIS-1');
      expect(visit['visit_type'], 'Illness');
      expect(visit['outcome'], 'Sent Home');
      expect(visit['parent_notified'], 1);
    });
  }
}
