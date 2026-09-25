// Final marks for staff (pick a pupil, print the report card) and quarter
// results (per section and quarter, with the two-month certificate).
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/finals_screen.dart';
import 'package:match_education/screens/staff/results_screens.dart';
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
    testWidgets('final marks: pick a pupil, print is refused with why ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      server.onPost['export.export_report_card'] = (_) => const Fail(
        ar: 'المعدل الفصلي غير متاح — بانتظار اعتماد الإدارة ونشر النتائج.',
        en: 'The term average is not available to you yet.',
      );
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffFinalsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('يوسف سامر النجار').first);
      await tester.pumpAndSettle();
      expect(find.byType(FinalsScreen), findsOneWidget);
      await shoot(tester, 'finals-1-$lang');
      await tester.tap(find.byIcon(Icons.print_rounded));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'export.export_report_card')
            .body,
        {'student': 'EDU-STU-2026-00351'},
      );
      expect(
        find.text(
          ar
              ? 'المعدل الفصلي غير متاح — بانتظار اعتماد الإدارة ونشر النتائج.'
              : 'The term average is not available to you yet.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('quarter results and the certificate ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const QuarterResultsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'الربع الأول · 40'));
      await tester.pumpAndSettle();
      expect(find.text('33.98 / 200'), findsOneWidget);
      await shoot(tester, 'quarter-1-$lang');
      await tester.tap(find.byIcon(Icons.print_rounded));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'export.export_quarter_report_card')
            .body,
        {
          'student': 'EDU-STU-2026-00351',
          'quarter': 'الربع الأول',
          'student_group': 'توجيهي - أ',
        },
      );
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });
  }
}
