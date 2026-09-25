// The teacher's performance file: visits, teaching activity, and replying to
// a visit report the office has shared.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/teacher/performance_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Map<String, dynamic> _shared() {
  final obs =
      teacherLive['appraisal.get_observation?observation=K12-OBS-2026-00001']
          as Map<String, dynamic>;
  return {
    ...teacherLive,
    'appraisal.get_observation?observation=K12-OBS-2026-00001': {
      ...obs,
      'status': 'Shared',
      'status_label': 'مُرسل للمعلم',
      'teacher_response': null,
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('file, then a read report with its reply ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const PerformanceFileScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('89.3%'), findsWidgets);
      await shoot(tester, 'perf-1-$lang');
      await tester.tap(find.text('زيارة صفية'));
      await tester.pumpAndSettle();
      expect(find.text('إدارة الصف'), findsOneWidget);
      expect(
        find.text('شكراً، سألتزم بزيادة الوسائل التعليمية'),
        findsOneWidget,
      );
      expect(
        find.text(ar ? 'اطّلعت على التقييم' : 'I have read it'),
        findsNothing,
      );
      await shoot(tester, 'perf-2-$lang');
    });

    testWidgets('a shared report: acknowledge with a reply ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: _shared());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const ObservationScreen(id: 'K12-OBS-2026-00001'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'سأعمل على ذلك');
      await tester.tap(find.text(ar ? 'اطّلعت على التقييم' : 'I have read it'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'appraisal.acknowledge')
            .body,
        {'observation': 'K12-OBS-2026-00001', 'response': 'سأعمل على ذلك'},
      );
    });
  }
}
