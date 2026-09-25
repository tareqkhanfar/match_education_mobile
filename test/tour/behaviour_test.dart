// Behaviour records for staff: summary, filters, own records editable only,
// the full record form (categories, date, action), edit and delete.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/behaviour_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _key = 'wellbeing.list_behaviour?page=1&page_size=100';

/// The recorded list, with the first record made hers.
Map<String, dynamic> _withMine() {
  final page = Map<String, dynamic>.from(teacherLive[_key] as Map);
  final items = [
    for (final (i, r) in (page['items'] as List).indexed)
      {
        ...(r as Map<String, dynamic>),
        if (i == 0) ...{
          'can_edit': true,
          'category': 'Late Arrival,Homework',
          'action_taken': 'تنبيه شفهي',
        },
      },
  ];
  return {
    ...teacherLive,
    _key: {...page, 'items': items},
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
    testWidgets('list: summary, category filter, own only ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _withMine());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffBehaviourList(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('24'), findsOneWidget); // net points
      // Several categories on one record read as words.
      expect(
        find.text(ar ? 'تأخّر، الواجبات' : 'Late arrival، Homework'),
        findsOneWidget,
      );
      await shoot(tester, 'bhv-1-list-$lang');
      expect(find.byIcon(Icons.edit_rounded), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);

      final helpful = find.descendant(
        of: find.byType(FilterChip),
        matching: find.text(ar ? 'تعاون' : 'Helpfulness'),
      );
      await tester.ensureVisible(helpful);
      await tester.pumpAndSettle();
      await tester.tap(helpful);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.thumb_up_rounded), findsNWidgets(2));

      final negative = find.widgetWithText(
        ChoiceChip,
        ar ? 'سلبي' : 'Negative',
      );
      await tester.ensureVisible(negative);
      await tester.pumpAndSettle();
      await tester.tap(negative);
      await tester.pumpAndSettle();
      final read = server.gets.last;
      expect(read, contains('record_type'));
      expect(read, contains('Negative'));
    });

    testWidgets('new record: pupil, type, categories, action ($lang)', (
      tester,
    ) async {
      // Tall enough that every field is built.
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const BehaviourFormScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      await tester.pump(const Duration(seconds: 3));

      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'يوسف سامر النجار'));
      await tester.tap(find.text(ar ? 'سلبي' : 'Negative'));
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilterChip, ar ? 'تأخّر' : 'Late arrival'),
      );
      await tester.tap(
        find.widgetWithText(FilterChip, ar ? 'الواجبات' : 'Homework'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'تأخّر ١٥ دقيقة');
      await tester.enterText(find.byType(TextField).at(1), 'تنبيه شفهي');
      await tester.pumpAndSettle();
      await shoot(tester, 'bhv-2-form-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'wellbeing.save_behaviour')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['student'], 'EDU-STU-2026-00351');
      expect(p['student_group'], 'توجيهي - أ');
      expect(p['record_type'], 'Negative');
      expect(p['points'], 2);
      expect(p['category'], 'Late Arrival,Homework');
      expect(p['description'], 'تأخّر ١٥ دقيقة');
      expect(p['action_taken'], 'تنبيه شفهي');
      expect(p['parent_notified'], 0);
      expect(p['record_date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(p.containsKey('id'), isFalse);
    });

    testWidgets('edit and delete her own record ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: _withMine());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const StaffBehaviourList(), locale: lang),
      );
      await tester.pumpAndSettle();
      final first = ((_withMine()[_key] as Map)['items'] as List).first as Map;
      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'wellbeing.save_behaviour')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['id'], first['id']);
      expect(p['points'], (first['points'] as int).abs());
      expect(p['category'], 'Late Arrival,Homework');
      expect(p['action_taken'], 'تنبيه شفهي');
      expect(p['record_date'], first['date']);

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((x) => x.method == 'wellbeing.delete_behaviour')
            .body,
        {'record': first['id']},
      );
    });
  }
}
