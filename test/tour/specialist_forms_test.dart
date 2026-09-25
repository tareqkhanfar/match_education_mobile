// Specialist forms: the five files, filling a section form (student table,
// choices), a pupil form, and reopening a filled copy.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/specialist_forms_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void tall(WidgetTester tester, [double h = 3000]) {
  tester.view.physicalSize = Size(390 * 3, h * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Map<String, dynamic> _withEntry() => {
  ...teacherLive,
  'forms.list_entries?category=counselling&limit=100': {
    'entries': [
      {
        'name': 'MS-ENT-1',
        'template': 'MS-FRM-2026-00002',
        'templateTitle': 'سجل الأعمال والأنشطة اليومية',
        'category': 'counselling',
        'student': '',
        'studentName': '',
        'studentGroup': null,
        'status': 'مسودة',
        'filledBy': 'معلم تجريبي',
        'filledOn': '2026-09-24 10:00:00',
        'modified': '2026-09-24 10:00:00',
      },
    ],
  },
  'forms.get_entry': {
    'name': 'MS-ENT-1',
    'template': 'MS-FRM-2026-00002',
    'templateTitle': 'سجل الأعمال والأنشطة اليومية',
    'student': '',
    'studentName': '',
    'studentGroup': null,
    'status': 'مسودة',
    'notes': 'ملاحظة سابقة',
    'values': <String, String>{},
  },
  'forms.print_entry': {'html': '<p>x</p>', 'title': 'سجل'},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('the five files, then a section form ($lang)', (tester) async {
      tall(tester);
      final server = FakeServer();
      server.onPost['forms.save_entry'] = (b) => {
        'name': 'MS-ENT-9',
        ...(b['payload'] as Map<String, dynamic>),
      };
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const SpecialistFormsHub(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'التمريض' : 'Nursing'), findsOneWidget);
      await shoot(tester, 'forms-1-hub-$lang');
      await tester.tap(find.text(ar ? 'الإرشاد' : 'Counselling'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('نموذج متابعة الطلبة حسب الصفوف'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.pumpAndSettle();
      // The section's pupil is already a row of the student table.
      expect(find.text('1. يوسف سامر النجار'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'ممتاز').first);
      await tester.pumpAndSettle();
      // «الوضع الأكاديمي» select (the 4th «جيد»: two table columns, then two
      // selects), and two of the family situations.
      await tester.tap(find.widgetWithText(ChoiceChip, 'جيد').at(3));
      await tester.tap(
        find.widgetWithText(FilterChip, 'مستقر (الوالدان معاً)'),
      );
      // A frame between taps, as a finger would allow.
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'كفالة أو وصاية'));
      await tester.pumpAndSettle();
      await shoot(tester, 'forms-2-section-$lang');
      await tester.tap(find.text(ar ? 'حفظ مكتملاً' : 'Save as complete'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'forms.save_entry')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['template'], 'MS-FRM-2026-00001');
      expect(p['studentGroup'], 'توجيهي - أ');
      expect(p['status'], 'مكتمل');
      expect(p.containsKey('student'), isFalse);
      final values = p['values'] as Map<String, dynamic>;
      expect(jsonDecode(values['field_1'] as String), [
        {
          'student': 'EDU-STU-2026-00351',
          'name': 'يوسف سامر النجار',
          'الوضع السلوكي': 'ممتاز',
        },
      ]);
      expect(values['field_4'], 'جيد');
      expect(values['field_5'], 'مستقر (الوالدان معاً)، كفالة أو وصاية');
      // Saved: it can be printed now.
      expect(find.text(ar ? 'طباعة' : 'Print'), findsOneWidget);
    });

    testWidgets('a pupil form: pick the pupil, tick boxes, draft ($lang)', (
      tester,
    ) async {
      tall(tester, 4200);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const SpecialistFormsScreen(
            category: 'counselling',
            label: 'الإرشاد',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('توثيق حصة ارشاد جمعي'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, 'يوسف سامر النجار'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).first);
      await tester.enterText(find.byType(TextField).at(1), 'التنمّر');
      await tester.pumpAndSettle();
      await shoot(tester, 'forms-3-pupil-$lang');
      await tester.tap(find.text(ar ? 'حفظ مسودة' : 'Save draft'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'forms.save_entry')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['student'], 'EDU-STU-2026-00351');
      expect(p['studentGroup'], 'توجيهي - أ');
      expect(p['status'], 'مسودة');
      expect((p['values'] as Map)['field_6'], '1');
    });

    testWidgets('reopen a filled copy and print it ($lang)', (tester) async {
      tall(tester);
      final server = FakeServer(fixtures: _withEntry());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const SpecialistFormsScreen(
            category: 'counselling',
            label: 'الإرشاد',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'النماذج المعبّأة' : 'Filled forms'));
      await tester.pumpAndSettle();
      expect(find.text('سجل الأعمال والأنشطة اليومية'), findsOneWidget);
      // Deleting is the office's.
      expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
      await tester.tap(find.byIcon(Icons.print_rounded));
      await tester.pumpAndSettle();
      expect(server.gets.last, 'forms.print_entry?entry=MS-ENT-1');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سجل الأعمال والأنشطة اليومية'));
      await tester.pumpAndSettle();
      expect(find.text('ملاحظة سابقة'), findsOneWidget);
    });
  }
}
