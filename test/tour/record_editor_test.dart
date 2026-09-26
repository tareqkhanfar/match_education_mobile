// The office edits a pupil's record: only what changed is sent.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/record_editor.dart';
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
    testWidgets('edit a pupil record ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['records.save_record_fields'] = (_) => {'sections': []};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const RecordEditorScreen(
            doctype: 'Student',
            name: 'EDU-STU-2026-00351',
            title: 'يوسف سامر النجار',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('فلسطين'), findsOneWidget);
      expect(find.textContaining('سامر خليل النجار'), findsOneWidget);
      await shoot(tester, 'record-editor-$lang');

      await tester.enterText(find.byType(TextField).first, 'يوسف ');
      await tester.tap(find.text('ذكر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أنثى').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final body = server.posts
          .singleWhere((p) => p.method == 'records.save_record_fields')
          .body;
      expect(body['doctype'], 'Student');
      expect(body['values'], '{"first_name":"يوسف ","gender":"Female"}');
    });
  }
}
