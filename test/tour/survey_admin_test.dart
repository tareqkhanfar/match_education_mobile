// The office's surveys: a new survey with a choice question, the results of
// one with answers, and closing an open one.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/surveys_screen.dart';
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
    tester.view.physicalSize = const Size(390 * 3, 2200 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('new survey, results, close ($lang)', (tester) async {
      await tall(tester);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['surveys.save_survey'] = (_) => {'id': 'MS-SRV-NEW'};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: SurveysScreen()), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(ar ? 'استبيان جديد' : 'New survey'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'رأيك في المقصف');
      await tester.enterText(find.byType(TextField).at(4), 'هل الطعام جيد؟');
      await tester.tap(find.text(ar ? 'نعم / لا' : 'Yes / no'));
      await tester.pumpAndSettle();
      await shoot(tester, 'survey-new-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final saved =
          server.posts
                  .singleWhere((p) => p.method == 'surveys.save_survey')
                  .body['payload']
              as Map;
      expect(saved['title'], 'رأيك في المقصف');
      expect(saved['status'], 'Draft');
      expect((saved['questions'] as List).single, {
        'question_text': 'هل الطعام جيد؟',
        'question_type': 'YesNo',
        'required': 1,
        'options': <String>[],
        'scale_max': 5,
      });

      await tester.tap(find.textContaining('استبيان رضا أولياء الأمور').first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(ar ? 'النتائج' : 'Results'));
      await tester.pumpAndSettle();
      expect(find.textContaining('4.25'), findsOneWidget);
      expect(find.text('التطبيق'), findsOneWidget);
      await shoot(tester, 'survey-results-$lang');
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      await tester.tap(find.text('رأيك في الأنشطة اللامنهجية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'إغلاق الاستبيان' : 'Close the survey'));
      await tester.pumpAndSettle();
      expect(server.posts.last.body['payload'], {
        'id': 'MS-SRV-2026-00005',
        'status': 'Closed',
      });
    });
  }
}
