// My files: folders, a file's options (share and publish, rename, delete),
// new folders, and a class's published files.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/drive_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _folder = 'K12-DFD-2026-00002';
const _file = 'K12-DFL-2026-00002';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('folders, a file, and its sharing ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const DriveScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('أوراق عمل'), findsOneWidget);
      await shoot(tester, 'drive-1-$lang');
      await tester.tap(find.text('أوراق عمل'));
      await tester.pumpAndSettle();
      expect(server.gets.last, 'drive.list_items?folder=$_folder');
      expect(find.text('توجيهي - أ'), findsOneWidget); // published badge
      await tester.tap(find.byTooltip(ar ? 'خيارات' : 'Options').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'مشاركة ونشر' : 'Share'));
      await tester.pumpAndSettle();
      await shoot(tester, 'drive-2-share-$lang');
      // Stop sharing with colleagues; keep it published to the class.
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'drive.set_sharing').body,
        {
          'payload': {
            'file': _file,
            'shared_with_staff': 0,
            'is_published': 1,
            'student_group': 'توجيهي - أ',
            'description': 'للمراجعة',
          },
        },
      );
    });

    testWidgets('new folder, rename and delete ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const DriveScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'مجلد جديد' : 'New folder'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'امتحانات');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'drive.create_folder').body,
        {'title': 'امتحانات'},
      );
      await tester.tap(find.byTooltip(ar ? 'خيارات' : 'Options').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'إعادة تسمية' : 'Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'أوراق العمل');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'drive.rename_item').body,
        {'item': _folder, 'kind': 'folder', 'title': 'أوراق العمل'},
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(ar ? 'خيارات' : 'Options').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'drive.delete_item').body,
        {'item': _folder, 'kind': 'folder'},
      );
    });

    testWidgets('a class\'s published files ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const DriveScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'ملفات الشعب' : 'Class files'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'توجيهي - أ'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ورقة عمل 1'), findsOneWidget);
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });
  }
}
