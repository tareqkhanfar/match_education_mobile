// Announcements (teachers post; the office edits and deletes, keeping the
// audience), office hours, and a teacher answering appointment requests.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/appointments_screen.dart';
import 'package:match_education/screens/chat_screen.dart';
import 'package:match_education/screens/staff/announcement_form_screen.dart';
import 'package:match_education/screens/staff/office_hours_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Map<String, dynamic> _asAdmin(Map<String, dynamic> extra) => {
  ...teacherLive,
  ...extra,
  'auth.me': {
    ...(teacherLive['auth.me'] as Map<String, dynamic>),
    'role': 'admin',
  },
};

final _parentsOnly = {
  'communication.list_announcements': [
    {
      'id': 'MS-ANN-1',
      'title': 'اجتماع أولياء الأمور',
      'body': '<p>يوم <b>الخميس</b> الساعة ٥ مساءً.</p>',
      'date': '2026-09-20',
      'expires_on': '2026-10-01',
      'type': 'حدث',
      'type_raw': 'Event',
      'audience': 'أولياء الأمور',
    },
  ],
};

Map<String, dynamic> _requests() => {
  ...teacherLive,
  'appointments.list_appointments?scope=all': {
    'appointments': [
      {
        'id': 'APT-1',
        'status': 'Requested',
        'status_label': 'بانتظار الموافقة',
        'status_tone': 'warning',
        'staff_name': 'معلم تجريبي',
        'requester_name': 'سامر خليل النجار',
        'date': '2026-09-29',
        'day_label': 'الثلاثاء',
        'from_time': '12:00',
        'to_time': '12:15',
        'subject': 'متابعة مستوى يوسف في الرياضيات',
        'student_name': 'يوسف سامر النجار',
        'location': 'غرفة المعلمين',
        'is_staff': true,
        'can_decide': true,
        'can_cancel': true,
      },
      {
        'id': 'APT-2',
        'status': 'Confirmed',
        'status_label': 'مؤكَّد',
        'status_tone': 'success',
        'staff_name': 'معلم تجريبي',
        'requester_name': 'سامر خليل النجار',
        'date': '2026-09-30',
        'from_time': '12:00',
        'to_time': '12:15',
        'subject': 'نتيجة الاختبار',
        'is_staff': true,
        'can_decide': false,
        'can_cancel': true,
      },
    ],
    'counts': {'awaiting_me': 1, 'upcoming': 1, 'mine_open': 0},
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
    testWidgets('a teacher posts an announcement ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: {...teacherLive, ..._parentsOnly});
      final (api, app) = await teacher(server);
      await tester.pumpWidget(host(api, app, const ChatScreen(), locale: lang));
      await tester.pumpAndSettle();
      // Posting yes; editing the board is the office's.
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      await tester.tap(find.text(ar ? 'إعلان جديد' : 'New announcement'));
      await tester.pumpAndSettle();
      expect(find.byType(AnnouncementFormScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'تغيير موعد الحصة');
      await tester.tap(find.widgetWithText(ChoiceChip, ar ? 'حدث' : 'Event'));
      await tester.tap(
        find.widgetWithText(ChoiceChip, ar ? 'أولياء الأمور' : 'Parents'),
      );
      await tester.enterText(
        find.byType(TextField).last,
        'الحصة الأولى\nتبدأ ٨:١٥',
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'ann-1-new-$lang');
      await tester.tap(find.text(ar ? 'نشر' : 'Publish'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere(
                    (x) => x.method == 'communication.save_announcement',
                  )
                  .body['payload']
              as Map<String, dynamic>;
      expect(p, {
        'title': 'تغيير موعد الحصة',
        'body': '<p>الحصة الأولى</p><p>تبدأ ٨:١٥</p>',
        'type': 'Event',
        'audience': 'Parents',
      });
    });

    testWidgets('the office edits (audience kept) and deletes ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _asAdmin(_parentsOnly));
      final (api, app) = await teacher(server);
      await tester.pumpWidget(host(api, app, const ChatScreen(), locale: lang));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'تعديل' : 'Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ التعديلات' : 'Save changes'));
      await tester.pumpAndSettle();
      final p =
          server.posts
                  .singleWhere(
                    (x) => x.method == 'communication.save_announcement',
                  )
                  .body['payload']
              as Map<String, dynamic>;
      expect(p, {
        'id': 'MS-ANN-1',
        'title': 'اجتماع أولياء الأمور',
        'body': '<p>يوم <b>الخميس</b> الساعة ٥ مساءً.</p>',
        'type': 'Event',
        'audience': 'Parents',
        'expires_on': '2026-10-01',
      });

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((x) => x.method == 'communication.delete_announcement')
            .body,
        {'announcement': 'MS-ANN-1'},
      );
    });

    testWidgets('office hours: add, overlap refused, save ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const OfficeHoursScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      // Her lessons that day are shown so she does not overlap them.
      expect(find.textContaining(ar ? 'حصصك' : 'Your lessons'), findsWidgets);
      final addSunday = find.text(ar ? 'فترة' : 'Window').first;
      await tester.tap(addSunday);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, ar ? '30 د' : '30 min'));
      await tester.pumpAndSettle();
      await shoot(tester, 'hours-1-$lang');
      // A second, identical window overlaps the first.
      await tester.tap(addSunday);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      final hours =
          (server.posts
                      .singleWhere(
                        (x) => x.method == 'appointments.save_office_hours',
                      )
                      .body['payload']
                  as Map)['hours']
              as List;
      expect(hours, [
        {
          'day': 'Sunday',
          'from_time': '10:00',
          'to_time': '11:00',
          'slot_minutes': 30,
          'location': '',
          'is_active': true,
          'allow_students': true,
          'allow_guardians': true,
        },
      ]);
    });

    testWidgets('a teacher confirms and declines requests ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: _requests());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const AppointmentsScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      // She sees who asked, not herself.
      expect(find.text('سامر خليل النجار'), findsNWidgets(2));
      expect(find.text(ar ? 'بانتظار ردّك' : 'Awaiting you'), findsOneWidget);
      await shoot(tester, 'apt-1-staff-$lang');
      await tester.tap(find.text(ar ? 'تأكيد' : 'Confirm'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .singleWhere((x) => x.method == 'appointments.set_status')
            .body,
        {'appointment': 'APT-1', 'status': 'Confirmed'},
      );
      await tester.tap(find.text(ar ? 'اعتذار' : 'Decline').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'لديّ اجتماع');
      await tester.tap(find.text(ar ? 'اعتذار' : 'Decline').last);
      await tester.pumpAndSettle();
      expect(
        server.posts
            .where((x) => x.method == 'appointments.set_status')
            .last
            .body,
        {'appointment': 'APT-1', 'status': 'Declined', 'reason': 'لديّ اجتماع'},
      );
      await tester.tap(find.text(ar ? 'تم اللقاء' : 'Met'));
      await tester.pumpAndSettle();
      expect(
        server.posts
            .where((x) => x.method == 'appointments.set_status')
            .last
            .body,
        {'appointment': 'APT-2', 'status': 'Completed'},
      );
    });
  }
}
