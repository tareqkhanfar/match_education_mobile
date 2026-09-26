// The office's term console: approve a subject, publish a section over the
// subjects still waiting, and the principal withdraws a publication.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/term_review_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> tall(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('approve, publish over pending, withdraw ($lang)', (
      tester,
    ) async {
      await tall(tester);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['gradeflow.review_term'] = (_) => {'status': 'Approved'};
      server.onPost['gradeflow.publish_term'] = (_) => {'published': 3};
      server.onPost['gradeflow.unpublish_term'] = (_) => {'reopened': 5};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const TermReviewScreen(), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('الصف الثاني عشر - أ'));
      await tester.pumpAndSettle();
      await shoot(tester, 'term-review-$lang');

      await tester.tap(find.text(ar ? 'اعتماد' : 'Approve').first);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'gradeflow.review_term')
            .body,
        {'submission': 'MS-TS-0001', 'action': 'approve'},
      );

      // The section stays open after the reload.
      await tester.tap(find.text(ar ? 'نشر النتائج' : 'Publish').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'نشر' : 'Publish').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'gradeflow.publish_term')
            .body,
        {'student_group': '12-أ', 'force': 1},
      );

      await tester.tap(find.text('الصف الحادي عشر - ب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'سحب النشر' : 'Withdraw'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'خطأ في علامة');
      await tester.tap(find.text(ar ? 'متابعة' : 'Continue'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'gradeflow.unpublish_term')
            .body,
        {'student_group': '11-ب', 'reason': 'خطأ في علامة'},
      );
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });
  }
}
