// The office issues a pupil's documents: pick the pupil, see what may be
// issued and why the rest may not.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/certificates_screen.dart';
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
    testWidgets('pick a pupil, list documents ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: adminLive);
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const Scaffold(body: CertificatesScreen()),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'اختر الطالب' : 'Choose the pupil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('anas').first);
      await tester.pumpAndSettle();
      expect(find.text('شهادة قيد'), findsOneWidget);
      expect(find.text('بانتظار نشر النتائج من الإدارة'), findsOneWidget);
      await shoot(tester, 'certificates-office-$lang');
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });
  }
}
