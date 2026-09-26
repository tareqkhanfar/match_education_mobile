// The office's library: close a loan, add a book, delete one.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/library_screen.dart';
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
    testWidgets('return a loan, add and delete a book ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['resources.return_book'] = (_) => {'status': 'Returned'};
      server.onPost['resources.save_book'] = (_) => {'id': 'NEW'};
      server.onPost['resources.delete_book'] = (_) => {'id': 'x'};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: LibraryScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'الإعارات' : 'Loans'), findsOneWidget);

      await tester.tap(find.text('tareq kha').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تم الإرجاع' : 'Returned'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'resources.return_book')
            .body,
        {'loan': 'MS-LON-2026-00028', 'status': 'Returned'},
      );

      await tester.tap(find.text(ar ? 'الكتب' : 'Books').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'كتاب جديد' : 'New book'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'قواعد اللغة');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final saved =
          server.posts
                  .singleWhere((p) => p.method == 'resources.save_book')
                  .body['payload']
              as Map;
      expect(saved['title'], 'قواعد اللغة');
      expect(saved['total_copies'], 1);

      await tester.tap(find.text('English for Beginners'));
      await tester.pumpAndSettle();
      await shoot(tester, 'library-book-actions-$lang');
      await tester.tap(find.text(ar ? 'حذف' : 'Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'resources.delete_book')
            .body,
        {'book': 'K12-BOK-2026-00008'},
      );
    });
  }
}
