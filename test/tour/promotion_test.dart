// The principal promotes a grade: preview with the reasons, then the chosen
// pupils into the next grade for the new year.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/promotion_screen.dart';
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
    testWidgets('preview and promote ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['promotion.promote'] = (_) => {'promoted_count': 1};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: PromotionScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'الصف الأول'));
      await tester.pumpAndSettle();
      expect(find.textContaining('عليه 350'), findsOneWidget);
      await shoot(tester, 'promotion-$lang');

      await tester.tap(
        find.textContaining(ar ? 'ترفيع المحددين' : 'Promote the chosen'),
      );
      await tester.pumpAndSettle();
      // The sheet's own year chip: the screen behind has year chips too,
      // and a tap there would close the sheet.
      await tester.tap(find.widgetWithText(ChoiceChip, '2027-2028').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, ar ? 'ترفيع' : 'Promote'),
      );
      await tester.pumpAndSettle();
      final body =
          server.posts
                  .singleWhere((p) => p.method == 'promotion.promote')
                  .body['payload']
              as Map;
      expect(body['students'], ['EDU-STU-2026-00001']);
      expect(body['new_program'], 'الصف الثاني');
      expect(body['academic_year'], '2026-2027');
      expect(body['new_academic_year'], '2027-2028');
      expect(body.containsKey('override'), isFalse);
    });
  }
}
