// The school agenda: the office adds, edits and deletes events; everyone else
// reads them. Events are dated relative to today so the month grid and the
// "coming up" list always hold them, whatever day the suite runs.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/agenda_event_sheet.dart';
import 'package:match_education/screens/calendar_screen.dart';
import 'package:match_education/widgets/teacher_kit.dart' show isoDate;
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _in(int days) {
  final t = _today();
  return isoDate(DateTime(t.year, t.month, t.day + days));
}

Map<String, dynamic> _event(
  String id,
  String title,
  String type,
  String typeLabel,
  String color,
  String date, {
  String audience = 'school',
  String audienceLabel = 'كل المدرسة',
  String fromTime = '',
  String toTime = '',
  String location = '',
  int staffOnly = 0,
}) => {
  'id': id,
  'source': 'event',
  'title': title,
  'type': type,
  'typeLabel': typeLabel,
  'color': color,
  'icon': 'calendar',
  'status': 'مؤكد',
  'from': date,
  'to': date,
  'allDay': fromTime.isEmpty ? 1 : 0,
  'fromTime': fromTime,
  'toTime': toTime,
  'audience': audience,
  'audienceLabel': audienceLabel,
  'groups': <String>[],
  'programs': <String>[],
  'location': location,
  'description': '',
  'noLessons': 0,
  'closesSchool': 0,
  'examPeriod': 0,
  'staffOnly': staffOnly,
};

/// The recorded fixtures, with today's agenda in place of the recorded one.
Map<String, dynamic> _fixtures(
  Map<String, dynamic> base, {
  required bool office,
}) {
  final options = Map<String, dynamic>.from(
    base['agenda.options'] as Map<String, dynamic>,
  );
  final out = Map<String, dynamic>.from(base)
    ..removeWhere((k, _) => k.startsWith('agenda.events'));
  out['agenda.options'] = {...options, 'canEdit': office};
  out['agenda.events'] = {
    'events': [
      if (office)
        _event(
          'MS-AGD-1',
          'اجتماع الهيئة التدريسية',
          'meeting',
          'اجتماع',
          'blue',
          _in(2),
          audience: 'staff',
          audienceLabel: 'الطاقم فقط',
          fromTime: '12:30',
          toTime: '13:30',
          location: 'غرفة المعلمين',
          staffOnly: 1,
        ),
      _event(
        'MS-AGD-2',
        'حفل تكريم المتفوقين',
        'event',
        'فعالية / حفل',
        'pink',
        _in(3),
        location: 'قاعة المدرسة',
      ),
    ],
    'canEdit': office,
  };
  return out;
}

Finder _inSheet(Finder f) =>
    find.descendant(of: find.byType(AgendaEventSheet), matching: f);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';

    testWidgets('office edits an event ($lang)', (tester) async {
      tall(tester);
      final server = FakeServer(fixtures: _fixtures(adminLive, office: true));
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: CalendarScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'حدث جديد' : 'New event'), findsOneWidget);
      // Both reads the screen makes are answered.
      expect(
        server.gets.where((g) => g.startsWith('agenda.events')),
        hasLength(2),
      );

      if (ar) await shoot(tester, 'calendar-office');
      await tester.tap(find.text('اجتماع الهيئة التدريسية').last);
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'تعديل الحدث' : 'Edit the event'), findsOneWidget);
      if (ar) await shoot(tester, 'calendar-edit-sheet');
      // The type's effects are shown, read-only.
      expect(
        _inSheet(find.text(ar ? 'للطاقم فقط' : 'Staff only')),
        findsWidgets,
      );
      await tester.enterText(
        find.byType(TextField).first,
        'اجتماع الهيئة التدريسية الموسّع',
      );
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AgendaEventSheet), findsNothing);
      expect(
        server.posts.singleWhere((p) => p.method == 'agenda.save_event').body,
        {
          'payload': {
            'id': 'MS-AGD-1',
            'title': 'اجتماع الهيئة التدريسية الموسّع',
            'type': 'meeting',
            'status': 'مؤكد',
            'from': _in(2),
            'to': _in(2),
            'allDay': 0,
            'fromTime': '12:30',
            'toTime': '13:30',
            'audience': 'staff',
            'groups': <String>[],
            'programs': <String>[],
            'location': 'غرفة المعلمين',
            'description': '',
            'noLessons': 0,
            'notify': 0,
          },
        },
      );
      expect(
        find.text(ar ? 'تم تحديث الحدث' : 'Event updated'),
        findsOneWidget,
      );
    });

    testWidgets('office adds an event on a day ($lang)', (tester) async {
      tall(tester);
      final server = FakeServer(fixtures: _fixtures(adminLive, office: true));
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: CalendarScreen()), locale: lang),
      );
      await tester.pumpAndSettle();

      // Today holds nothing, so tapping it opens a new event on it.
      await tester.tap(find.byKey(ValueKey('agenda-day-${_in(0)}')));
      await tester.pumpAndSettle();
      expect(
        find.text(ar ? 'حدث جديد على الأجندة' : 'New agenda event'),
        findsOneWidget,
      );
      await tester.tap(_inSheet(find.text('رحلة')));
      await tester.pumpAndSettle();
      // A trip already suspends lessons, so the sheet doesn't offer it.
      expect(
        _inSheet(find.text(ar ? 'تعليق الحصص' : 'Suspend lessons')),
        findsNothing,
      );
      expect(
        _inSheet(
          find.text(
            ar ? 'تُعلَّق حصص الفئة المعنية' : "The audience's lessons stop",
          ),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byType(TextField).first,
        'رحلة التوجيهي إلى نابلس',
      );
      await tester.tap(_inSheet(find.text(ar ? 'شعب محددة' : 'Some sections')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      // Sections are required for a sections event; nothing was sent.
      expect(
        find.text(ar ? 'اختر الشعب المعنية.' : 'Choose the sections.'),
        findsOneWidget,
      );
      expect(
        server.posts.where((p) => p.method == 'agenda.save_event'),
        isEmpty,
      );

      await tester.tap(_inSheet(find.text('توجيهي - أ')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'agenda.save_event').body,
        {
          'payload': {
            'title': 'رحلة التوجيهي إلى نابلس',
            'type': 'trip',
            'status': 'مؤكد',
            'from': _in(0),
            'to': _in(0),
            'allDay': 1,
            'fromTime': '',
            'toTime': '',
            'audience': 'groups',
            'groups': ['توجيهي - أ'],
            'programs': <String>[],
            'location': '',
            'description': '',
            'noLessons': 0,
            'notify': 1,
          },
        },
      );
      expect(
        find.text(ar ? 'أُضيف الحدث إلى الأجندة' : 'Added to the agenda'),
        findsOneWidget,
      );
    });

    testWidgets('office deletes an event ($lang)', (tester) async {
      tall(tester);
      final server = FakeServer(fixtures: _fixtures(adminLive, office: true));
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: CalendarScreen()), locale: lang),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('حفل تكريم المتفوقين').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف الحدث' : 'Delete the event'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'حذف' : 'Delete').last);
      await tester.pumpAndSettle();
      expect(
        server.posts.singleWhere((p) => p.method == 'agenda.delete_event').body,
        {'event': 'MS-AGD-2'},
      );
      expect(find.byType(AgendaEventSheet), findsNothing);
    });

    testWidgets('a parent reads the agenda and filters it ($lang)', (
      tester,
    ) async {
      tall(tester);
      final server = FakeServer(fixtures: _fixtures(parentLive, office: false));
      final (api, app) = await family(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: CalendarScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'حدث جديد' : 'New event'), findsNothing);

      // An empty day does nothing for a reader.
      await tester.tap(find.byKey(ValueKey('agenda-day-${_in(0)}')));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.text('حفل تكريم المتفوقين').last);
      await tester.pumpAndSettle();
      expect(find.byType(AgendaDetailsSheet), findsOneWidget);
      if (ar) await shoot(tester, 'calendar-details-sheet');
      expect(find.text('قاعة المدرسة'), findsWidgets);
      expect(find.text(ar ? 'حفظ' : 'Save'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // The legend doubles as a filter.
      await tester.tap(find.text('فعالية / حفل').first);
      await tester.pumpAndSettle();
      expect(find.text('حفل تكريم المتفوقين'), findsNothing);
      expect(
        find.text(ar ? 'لا أحداث قادمة' : 'Nothing coming up'),
        findsOneWidget,
      );
      expect(server.posts, isEmpty);
    });
  }
}
