// Handing in term marks, and the marks record by subject and section.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/teacher/term_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Map<String, dynamic> _mixed() {
  final page = teacherLive['gradeflow.my_submissions'] as Map<String, dynamic>;
  final rows = (page['rows'] as List).cast<Map<String, dynamic>>();
  return {
    ...teacherLive,
    'gradeflow.my_submissions': {
      ...page,
      'rows': [
        {
          ...rows[0],
          'status': 'Returned',
          'status_label': 'مُعاد للتعديل',
          'review_notes': 'راجع علامة يوسف',
        },
        {...rows[1], 'entered': 0, 'complete': false},
        {
          ...rows[1],
          'course': 'رياضيات /12 (إثرائي)',
          'status': 'Approved',
          'status_label': 'معتمد',
        },
      ],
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
    testWidgets('hand in complete marks, after asking ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherTermScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('رياضيات /12'), findsNWidgets(2));
      await shoot(tester, 'term-1-$lang');
      await tester.tap(find.text(ar ? 'ترحيل' : 'Hand in').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'ترحيل للإدارة' : 'Hand in').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((p) => p.method == 'gradeflow.submit_term')
            .body,
        {'student_group': 'توجيهي - أ', 'course': 'رياضيات /12'},
      );
    });

    testWidgets('returned, incomplete and locked rows ($lang)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1500 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: _mixed());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const TeacherTermScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('راجع علامة يوسف'), findsOneWidget);
      expect(find.text(ar ? 'مُقفل' : 'Locked'), findsOneWidget);
      expect(
        find.text(
          ar
              ? 'أكمل إدخال علامات جميع الطلاب أولاً.'
              : 'Enter every pupil’s marks first.',
        ),
        findsOneWidget,
      );
      await shoot(tester, 'term-2-$lang');
      // The incomplete row cannot be handed in.
      final buttons = tester
          .widgetList<FilledButton>(find.byType(FilledButton))
          .toList();
      expect(buttons.where((b) => b.onPressed == null), hasLength(1));
    });

    testWidgets('marks record by subject and section ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const MarksRecordScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('يوسف سامر النجار'), findsOneWidget);
      expect(find.text('84.9%'), findsWidgets);
      await tester.tap(find.text('يوسف سامر النجار'));
      await tester.pumpAndSettle();
      expect(find.text('اختبار قصير (2)'), findsOneWidget);
      expect(find.text(ar ? 'غير منشورة' : 'Unpublished'), findsOneWidget);
      await shoot(tester, 'record-1-$lang');
      expect(server.misses, isEmpty, reason: '${server.misses}');
    });
  }
}
