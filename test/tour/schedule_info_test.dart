import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/schedule_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Map<String, dynamic> _week(Map<String, dynamic> info) => {
  'week_start': '2026-10-11',
  'days': {
    'الأحد': [
      {
        'id': 'CS-1',
        'from_time': '08:00:00',
        'to_time': '08:45:00',
        'subject': 'الرياضيات',
        'class_name': 'الصف الأول - أ',
      },
      {
        'id': 'CS-2',
        'from_time': '08:45:00',
        'to_time': '09:30:00',
        'subject': 'العلوم',
        'class_name': 'الصف الأول - ب',
      },
    ],
  },
  'info': info,
};

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  for (final lang in ['ar', 'en']) {
    testWidgets(
      'teacher sees the weekly quota and moves between weeks ($lang)',
      (tester) async {
        phone(tester);
        final server = FakeServer(
          fixtures: {
            ...teacherLive,
            'academics.timetable': _week({
              'quota': 20,
              'weeklyLessons': 22,
              'thisWeek': 2,
            }),
          },
        );
        final (api, app) = await teacher(server);
        await tester.pumpWidget(
          host(api, app, const ScheduleScreen(), locale: lang),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            lang == 'ar' ? 'نصاب الحصص الأسبوعي: 20' : 'Weekly quota: 20',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(lang == 'ar' ? 'زيادة 2' : 'over by 2'),
          findsOneWidget,
        );
        await shoot(tester, 'schedule-quota-$lang');

        final before = server.gets
            .where((g) => g.startsWith('academics.timetable'))
            .length;
        await tester.tap(
          find.byTooltip(lang == 'ar' ? 'الأسبوع التالي' : 'Next week'),
        );
        await tester.pumpAndSettle();
        final reads = server.gets
            .where((g) => g.startsWith('academics.timetable'))
            .toList();
        expect(reads.length, before + 1);
        expect(reads.last, isNot(reads[before - 1]));
        expect(
          find.text(lang == 'ar' ? 'هذا الأسبوع' : 'This week'),
          findsOneWidget,
        );
      },
    );

    testWidgets('a section shows its class teacher and supervisor ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(
        fixtures: {
          ...teacherLive,
          'academics.timetable': _week({
            'homeroom': 'أ. سلمى النجار',
            'supervisors': ['أ. خالد المصري'],
          }),
        },
      );
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ScheduleScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('أ. سلمى النجار'), findsOneWidget);
      expect(find.textContaining('أ. خالد المصري'), findsOneWidget);
    });
  }
}
