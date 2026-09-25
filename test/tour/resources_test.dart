// Teaching resources: staff publish, edit (keeping what they did not touch),
// save drafts and delete; families open a resource's link or files.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/resources_screen.dart';
import 'package:match_education/screens/staff/resource_form_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Map<String, dynamic> _asStudent() => {
  ...teacherLive,
  'auth.me': {
    ...(teacherLive['auth.me'] as Map<String, dynamic>),
    'role': 'student',
    'scope': {
      'student': 'EDU-STU-2026-00351',
      'students': ['EDU-STU-2026-00351'],
      'children': [],
    },
  },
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
    testWidgets('staff list: drafts, own tools, type filter ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ResourcesScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('ملخص قواعد الاشتقاق'), findsOneWidget);
      expect(find.text(ar ? 'مسودة' : 'Draft'), findsOneWidget);
      expect(find.byIcon(Icons.edit_rounded), findsNWidgets(2));
      await shoot(tester, 'res-1-staff-$lang');
      await tester.tap(find.widgetWithText(ChoiceChip, ar ? 'فيديو' : 'Video'));
      await tester.pumpAndSettle();
      expect(server.gets.last, contains('resource_type=Video'));
    });

    testWidgets('new resource: publish needs a file or link ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ResourceFormScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'تمارين إضافية');
      await tester.pumpAndSettle();
      // The only subject she teaches is chosen for her.
      final subject = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'رياضيات /12'),
      );
      expect(subject.selected, isTrue);
      await tester.tap(find.text(ar ? 'نشر للطلاب' : 'Publish'));
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      // A draft may be empty.
      await tester.tap(find.text(ar ? 'حفظ مسودة' : 'Save draft'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'resources_hub.save_resource')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p, {
        'title': 'تمارين إضافية',
        'course': 'رياضيات /12',
        'student_group': '',
        'resource_type': 'Document',
        'status': 'Draft',
        'external_url': '',
        'topic': '',
        'description': '',
        'files': [],
      });
    });

    testWidgets('edit keeps its files and description; delete ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 1500 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ResourcesScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('ملخص الاشتقاق.txt'), findsOneWidget);
      await shoot(tester, 'res-2-edit-$lang');
      await tester.tap(find.text(ar ? 'نشر للطلاب' : 'Publish'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere((x) => x.method == 'resources_hub.save_resource')
                  .body['payload']
              as Map<String, dynamic>;
      expect(p['id'], 'MS-RES-2026-00002');
      expect(p['student_group'], 'توجيهي - أ');
      expect(p['description'], '<p>ملخص <b>مركّز</b> لقواعد الاشتقاق.</p>');
      expect(p['external_url'], 'https://www.youtube.com/watch?v=abc');
      expect((p['files'] as List).single, {
        'file_url': '/private/files/ملخص الاشتقاق.txt',
        'file_name': 'ملخص الاشتقاق.txt',
        'file_size': 8,
      });

      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((x) => x.method == 'resources_hub.delete_resource')
            .body,
        {'resource': 'MS-RES-2026-00002'},
      );
    });

    testWidgets('a pupil opens a resource with a link and a file ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _asStudent());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ResourcesScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'مصدر تعليمي جديد' : 'New resource'), findsNothing);
      expect(find.byIcon(Icons.edit_rounded), findsNothing);
      await tester.tap(find.text('ملخص قواعد الاشتقاق'));
      await tester.pumpAndSettle();
      // Two ways in: the link and the file.
      expect(find.text('ملخص الاشتقاق.txt'), findsOneWidget);
      expect(find.text('https://www.youtube.com/watch?v=abc'), findsOneWidget);
      expect(
        server.posts.where((p) => p.method == 'resources_hub.open_resource'),
        hasLength(1),
      );
    });
  }
}
