// Activities: a parent signs a child up and answers consent; a teacher
// creates, edits their own, and records who came; the office deletes.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/screens/activities_screen.dart';
import 'package:match_education/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _list = 'activities.list_activities?page_size=50';

Map<String, dynamic> _fixtures({String role = 'teacher'}) {
  final page = teacherLive[_list] as Map<String, dynamic>;
  final items = (page['items'] as List).cast<Map<String, dynamic>>();
  final me = teacherLive['auth.me'] as Map<String, dynamic>;
  return {
    ...teacherLive,
    if (role == 'parent')
      'auth.me': {
        ...me,
        'user': 'parent@match-edu.ps',
        'role': 'parent',
        'name': 'سامر النجار',
        'scope': {
          'student': null,
          'instructor': null,
          'guardian': 'EDU-GRD-0001',
          'students': ['EDU-STU-2026-00351', 'EDU-STU-2026-00352'],
          'children': [
            {'id': 'EDU-STU-2026-00351', 'name': 'يوسف سامر النجار'},
            {'id': 'EDU-STU-2026-00352', 'name': 'آدم سامر النجار'},
          ],
        },
      },
    _list: {
      ...page,
      'items': [
        {
          ...items[0],
          'my_enrolments': role == 'parent'
              ? [
                  {
                    'id': 'MS-AEN-2026-00004',
                    'student': 'EDU-STU-2026-00351',
                    'student_name': 'يوسف سامر النجار',
                    'status': 'Confirmed',
                    'status_label': 'مؤكد',
                    'consent_status': 'Granted',
                    'consent_label': 'تمت الموافقة',
                  },
                  {
                    'id': 'MS-AEN-2026-00006',
                    'student': 'EDU-STU-2026-00352',
                    'student_name': 'آدم سامر النجار',
                    'status': 'Registered',
                    'status_label': 'مُسجّل',
                    'consent_status': 'Pending',
                    'consent_label': 'بانتظار الموافقة',
                  },
                ]
              : [],
        },
        {...items[1], 'open': true},
        // نشاط يشرف عليه المعلّم نفسه: يعدّله.
        {
          ...items[1],
          'id': 'MS-ACT-2026-00009',
          'title': 'نادي الرياضيات',
          'supervisor': 'أ. سارة درويش',
          'audience': 'Student Group',
          'student_group': 'توجيهي - أ',
          'capacity': 0,
        },
      ],
    },
  };
}

Future<void> _tall(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<(FakeServer, Api, AppState)> _parent() async {
  final server = FakeServer(fixtures: _fixtures(role: 'parent'));
  final api = server.api();
  final app = AppState(api: api);
  await app.signIn('parent@match-edu.ps', 'x');
  await app.loadPeriod();
  return (server, api, app);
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
    testWidgets('a parent approves, withdraws and signs up ($lang)', (
      tester,
    ) async {
      await _tall(tester);
      final (server, api, app) = await _parent();
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ActivitiesScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text('آدم سامر النجار'), findsOneWidget);
      // No staff tools for a family.
      expect(find.text(ar ? 'نشاط جديد' : 'New activity'), findsNothing);
      await shoot(tester, 'activities-parent-$lang');

      await tester.tap(find.text(ar ? 'أوافق على المشاركة' : 'I approve'));
      await tester.pumpAndSettle();
      expect(server.posts.last.method, 'activities.give_consent');
      expect(server.posts.last.body, {
        'enrolment': 'MS-AEN-2026-00006',
        'granted': 1,
      });

      await tester.tap(find.text(ar ? 'انسحاب' : 'Withdraw'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'انسحاب' : 'Withdraw').last);
      await tester.pumpAndSettle();
      expect(server.posts.last.body, {'enrolment': 'MS-AEN-2026-00004'});

      // Both children are on the trip: it offers no sign-up; the club does,
      // and the closed maths club says so.
      expect(find.text(ar ? 'سجّل الآن' : 'Sign up'), findsOneWidget);
      expect(
        find.text(ar ? 'التسجيل مغلق' : 'Registration closed'),
        findsOneWidget,
      );
      await tester.tap(find.text(ar ? 'سجّل الآن' : 'Sign up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('آدم سامر النجار').last);
      await tester.pumpAndSettle();
      expect(server.posts.last.method, 'activities.register');
      expect(server.posts.last.body, {
        'activity': 'MS-ACT-2026-00003',
        'student': 'EDU-STU-2026-00352',
      });
    });

    testWidgets('a teacher edits her own and records attendance ($lang)', (
      tester,
    ) async {
      await _tall(tester);
      final server = FakeServer(fixtures: _fixtures());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ActivitiesScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      // Only the activity she supervises has an options menu, and no delete.
      expect(find.byType(PopupMenuButton<String>), findsOneWidget);
      await shoot(tester, 'activities-teacher-$lang');

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'حذف' : 'Delete'), findsNothing);
      await tester.tap(find.text(ar ? 'تعديل' : 'Edit'));
      await tester.pumpAndSettle();
      await shoot(tester, 'activities-form-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final saved = server.posts.last.body['payload'] as Map;
      expect(saved['id'], 'MS-ACT-2026-00009');
      expect(saved['title'], 'نادي الرياضيات');
      expect(saved['target_audience'], 'Student Group');
      expect(saved['student_group'], 'توجيهي - أ');
      expect(saved['supervisor'], 'أ. سارة درويش');

      await tester.tap(find.text(ar ? 'المشاركون (2)' : 'Participants (2)'));
      await tester.pumpAndSettle();
      expect(find.text('يوسف سامر النجار'), findsOneWidget);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await shoot(tester, 'activities-participants-$lang');
      await tester.tap(
        find.text(ar ? 'حفظ الحضور (1)' : 'Save attendance (1)'),
      );
      await tester.pumpAndSettle();
      expect(server.posts.last.method, 'activities.mark_attendance');
      expect(server.posts.last.body, {
        'entries': [
          {'id': 'MS-AEN-2026-00004', 'attended': 1},
        ],
      });
    });
  }
}
