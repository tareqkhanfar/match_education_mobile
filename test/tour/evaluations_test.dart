// Assessment forms for staff: filling a class line by line, fill-down,
// numeric limits, publishing, building a form, and assessing one pupil.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/evaluations_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _scale = 'K12-EVF-2026-00007';
const _numeric = 'K12-EVF-2026-00008';
const _student = 'EDU-STU-2026-00351';
const _k1 = 'n6lee6gr7e'; // يلتزم بموعد الحصة — دائماً
const _k2 = 'n6l6fd3vau'; // يحضر أدواته — أحياناً
const _k3 = 'n6lsfp099p'; // يشارك في النقاش — empty
const _n1 = 'n6nuj1ub7c'; // فهم المسألة /5
const _n2 = 'n6nmq0e6mc'; // خطوات الحل /10

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('fill a class line by line, whole rows saved ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffEvaluationsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'سلوك الطالب في الحصة'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.pumpAndSettle();
      // Line 1 shows what was recorded.
      expect(find.text('يلتزم بموعد الحصة'), findsOneWidget);
      final always = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'دائماً'),
      );
      expect(always.selected, isTrue);
      expect(find.text('5/9'), findsOneWidget); // saved total
      await shoot(tester, 'eval-1-fill-$lang');

      // Line 3 is empty: answer it.
      await tester.tap(find.byTooltip('يشارك في النقاش'));
      await tester.pumpAndSettle();
      expect(find.text('يشارك في النقاش'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'نادراً'));
      await tester.pumpAndSettle();
      expect(find.text('6/9'), findsOneWidget);
      await tester.tap(
        find.text(ar ? 'حفظ تقييم 1 طالباً' : 'Save 1 pupil(s)'),
      );
      await tester.pumpAndSettle();
      final save = server.posts.singleWhere(
        (p) => p.method == 'evaluations.save_grid',
      );
      expect(save.body['payload'], {
        'form': _scale,
        'student_group': 'توجيهي - أ',
        'rows': {
          _student: {
            'values': {
              _k1: {'value': 'دائماً'},
              _k2: {'value': 'أحياناً'},
              _k3: {'value': 'نادراً'},
            },
          },
        },
      });
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });

    testWidgets('fill for everyone, then show to families ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffEvaluationsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'سلوك الطالب في الحصة'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تعبئة للجميع…' : 'Fill for everyone…'));
      await tester.pumpAndSettle();
      // Only empty answers: line 1 is already «دائماً», so nothing changes.
      await tester.tap(find.widgetWithText(ActionChip, 'أبداً'));
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'لا تغييرات' : 'No changes'), findsOneWidget);

      await tester.tap(find.text(ar ? 'إظهار للأهالي' : 'Show to families'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'evaluations.publish_entries')
            .body,
        {
          'payload': {
            'entries': ['K12-EVE-2026-00233'],
            'is_published': 1,
          },
        },
      );
    });

    testWidgets('numeric form: limits checked before saving ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffEvaluationsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'مهارات حل المسائل'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '7');
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'أكبر من 5' : 'Over 5'), findsOneWidget);
      await tester.tap(find.textContaining(ar ? 'حفظ تقييم' : 'Save 1'));
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await tester.enterText(find.byType(TextField).last, '٥');
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(ar ? 'حفظ تقييم' : 'Save 1'));
      await tester.pumpAndSettle();
      final rows =
          (server.posts
                      .singleWhere((p) => p.method == 'evaluations.save_grid')
                      .body['payload']
                  as Map)['rows']
              as Map;
      // Arabic digits are sent as the number they mean.
      expect(rows[_student], {
        'values': {
          _n1: {'value': '5'},
          _n2: {'value': '8'},
        },
      });
    });

    testWidgets('build a new form ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffEvaluationsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'إدارة النماذج' : 'Manage forms'));
      await tester.pumpAndSettle();
      expect(find.text('سلوك الطالب في الحصة'), findsOneWidget);
      // Hers: she may edit and delete.
      expect(find.byIcon(Icons.edit_rounded), findsNWidgets(2));
      await shoot(tester, 'eval-2-forms-$lang');
      await tester.tap(find.text(ar ? 'نموذج جديد' : 'New form'));
      await tester.pumpAndSettle();
      expect(find.byType(EvaluationFormBuilderScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'تقييم القراءة');
      await tester.pumpAndSettle();
      // Starts on the ready-made scale (four options) and one empty line.
      await tester.enterText(
        await fieldByHint(
          tester,
          ar
              ? 'نص البند — مثال: يستمع لزملائه دون مقاطعة'
              : 'e.g. Listens without interrupting',
        ),
        'يقرأ بطلاقة',
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'eval-3-builder-$lang');
      await tester.tap(find.text(ar ? 'حفظ النموذج' : 'Save form'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'evaluations.save_form')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['title'], 'تقييم القراءة');
      expect(p['form_type'], 'سلوك');
      expect(p['scale_type'], 'مقياس');
      expect(p['criteria'], [
        {
          'category': '',
          'item': 'يقرأ بطلاقة',
          'max_score': 0,
          'sort_order': 0,
        },
      ]);
      expect((p['scale'] as List).map((o) => (o as Map)['label']), [
        'دائماً',
        'أحياناً',
        'نادراً',
        'أبداً',
      ]);
      expect(p.containsKey('form'), isFalse);
    });

    testWidgets('assess one pupil, opening on what was recorded ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const StudentEvaluationScreen(
            student: _student,
            name: 'يوسف سامر النجار',
          ),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'مهارات حل المسائل'));
      await tester.pumpAndSettle();
      // The recorded marks are there.
      expect(find.text('4'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      await shoot(tester, 'eval-4-student-$lang');
      await tester.enterText(find.byType(TextField).at(1), '9');
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ التقييم' : 'Save assessment'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'evaluations.save_entry')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['form'], _numeric);
      expect(p['student'], _student);
      expect(p['values'], {
        _n1: {'value': '4'},
        _n2: {'value': '9'},
      });
      expect(p['is_published'], 0);
    });
  }
}
