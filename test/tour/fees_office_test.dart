// The office's fees: invoices and collection, a payment against an invoice,
// and a new invoice from a fee structure.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/fees_office_screen.dart';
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
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('invoices, a filter, and a payment ($lang)', (tester) async {
      await tall(tester);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['fees.record_payment'] = (_) => {
        'id': 'ACC-SINV-2026-00070',
        'paid': 3640.0,
        'outstanding': 2960.0,
        'status': 'partial',
      };
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: StaffFeesScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      expect(find.text('آدم سامر النجار'), findsWidgets);
      await shoot(tester, 'fees-office-$lang');

      await tester.tap(
        find.widgetWithText(ChoiceChip, ar ? 'متأخر' : 'Overdue'),
      );
      await tester.pumpAndSettle();
      expect(
        server.gets,
        contains('fees.list_fees?page=1&page_size=25&status=late'),
      );
      await tester.tap(
        find.widgetWithText(ChoiceChip, ar ? 'كل الحالات' : 'All'),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('آدم سامر النجار').first);
      await tester.pumpAndSettle();
      expect(find.text('رسوم كتب'), findsOneWidget);
      await shoot(tester, 'fees-invoice-$lang');
      await tester.tap(find.text(ar ? 'تسجيل دفعة' : 'Record a payment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1000');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Cash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تسجيل الدفعة' : 'Record payment'));
      await tester.pumpAndSettle();
      expect(server.posts.last.method, 'fees.record_payment');
      expect(server.posts.last.body, {
        'fees': 'ACC-SINV-2026-00070',
        'amount': 1000.0,
        'mode_of_payment': 'Cash',
      });
    });

    testWidgets('a new invoice from a structure, saved as draft ($lang)', (
      tester,
    ) async {
      await tall(tester);
      final server = FakeServer(fixtures: adminLive);
      server.onPost['billing.invoice_student'] = (_) => {'id': 'ACC-SINV-X'};
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const InvoiceFormScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'اختر الطالب' : 'Choose a pupil').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('آدم سامر النجار').first);
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      // One enrolment: chosen for her.
      final enrol = tester.widget<ChoiceChip>(
        find.byWidgetPredicate(
          (w) =>
              w is ChoiceChip &&
              (w.label as Text).data!.contains('توجيهي علمي') &&
              (w.label as Text).data!.contains('2026-2027'),
        ),
      );
      expect(enrol.selected, isTrue);
      await tester.tap(find.textContaining('6,600').first);
      await tester.pumpAndSettle();
      expect(find.text('رسوم كتب'), findsWidgets);
      await shoot(tester, 'fees-new-invoice-$lang');
      await tester.tap(find.text(ar ? 'حفظ كمسودة' : 'Save draft'));
      await tester.pumpAndSettle();
      final body = server.posts.last.body;
      expect(server.posts.last.method, 'billing.invoice_student');
      expect(body['student'], 'EDU-STU-2026-00352');
      expect(body['program_enrollment'], 'EDU-ENR-2026-00352');
      expect(body['submit'], 0);
      expect((body['components'] as List).map((c) => (c as Map)['amount']), [
        100.0,
        6500.0,
      ]);
    });
  }
}
