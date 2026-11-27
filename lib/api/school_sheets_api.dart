import 'dart:convert';

import '../models/json.dart';
import 'api.dart';

/// The school's paper sheets, on the phone: «تحضير الحصص الأسبوعية»
/// (`weekly_prep.py`), «برنامج الامتحانات» (`exam_board.py`) and «برنامج
/// مراقبة الامتحانات» (`invigilation.py`) — the web's `app.weekly-prep.tsx`,
/// `app.exam-schedule.tsx` and `app.exam-invigilation.tsx`.
///
/// The phone reads all three and prints them; the weekly preparation is also
/// written here, a square at a time. Building an exam season or an
/// invigilation plan — a wide grid — stays on the web.
extension SchoolSheetsApi on Api {
  // ------------------------------------------------ weekly preparation

  Future<WeeklyPrepOptions> weeklyPrepOptions() async =>
      WeeklyPrepOptions.fromJson(
        asMap(await client.get<dynamic>('weekly_prep.options')),
      );

  Future<WeeklyPrepSheet> weeklyPrepSheet({
    required String program,
    required String weekStart,
  }) async => WeeklyPrepSheet.fromJson(
    asMap(
      await client.get<dynamic>('weekly_prep.sheet', {
        'program': program,
        'week_start': weekStart,
      }),
    ),
  );

  /// One square (or several): `{course, date, text}`.
  Future<({int saved, int refused})> saveWeeklyPrep({
    required String program,
    required String weekStart,
    required List<Map<String, String>> changes,
  }) async {
    final r = asMap(
      await client.post<dynamic>('weekly_prep.save', {
        'program': program,
        'week_start': weekStart,
        'changes': jsonEncode(changes),
      }),
    );
    return (saved: r.integer('saved'), refused: r.integer('refused'));
  }

  Future<Map<String, dynamic>> printWeeklyPrep({
    required String program,
    required String weekStart,
    String? hijriFrom,
    String? hijriTo,
  }) async => asMap(
    await client.get<dynamic>('weekly_prep.print_week', {
      'program': program,
      'week_start': weekStart,
      'hijri_from': ?hijriFrom,
      'hijri_to': ?hijriTo,
    }),
  );

  // ------------------------------------------------------ exam seasons

  Future<List<SheetListItem>> examSeasons() async {
    final r = asMap(await client.get<dynamic>('exam_board.seasons'));
    return [
      for (final s in r.objs('seasons'))
        SheetListItem(
          id: s.str('id'),
          title: s.str('title'),
          fromDate: s.str('fromDate'),
          note: s.flag('published') ? 'published' : '',
        ),
    ];
  }

  Future<ExamSeason> examSeason(String season) async => ExamSeason.fromJson(
    asMap(await client.get<dynamic>('exam_board.season', {'season': season})),
  );

  Future<Map<String, dynamic>> printExamSeason(String season) async => asMap(
    await client.get<dynamic>('exam_board.print_season', {'season': season}),
  );

  // ----------------------------------------------------- invigilation

  Future<List<SheetListItem>> invigilationPlans() async {
    final r = asMap(await client.get<dynamic>('invigilation.plans'));
    return [
      for (final s in r.objs('plans'))
        SheetListItem(
          id: s.str('id'),
          title: s.str('title'),
          fromDate: s.str('fromDate'),
        ),
    ];
  }

  Future<InvigilationPlan> invigilationPlan(String plan) async =>
      InvigilationPlan.fromJson(
        asMap(await client.get<dynamic>('invigilation.plan', {'plan': plan})),
      );

  Future<Map<String, dynamic>> printInvigilationPlan(String plan) async =>
      asMap(
        await client.get<dynamic>('invigilation.print_plan', {'plan': plan}),
      );
}

class SheetListItem {
  const SheetListItem({
    required this.id,
    required this.title,
    required this.fromDate,
    this.note = '',
  });

  final String id;
  final String title;
  final String fromDate;
  final String note;
}

class WeeklyPrepOptions {
  const WeeklyPrepOptions({required this.programs, required this.isTeacher});

  factory WeeklyPrepOptions.fromJson(Map<String, dynamic> j) =>
      WeeklyPrepOptions(
        programs: [
          for (final p in j.objs('programs'))
            (
              id: p.str('id'),
              label: p.str('label', p.str('id')),
              mine: p.flag('mine'),
            ),
        ],
        isTeacher: j.flag('isTeacher'),
      );

  final List<({String id, String label, bool mine})> programs;
  final bool isTeacher;
}

class PrepCell {
  const PrepCell({this.text = '', this.by = '', this.on = ''});

  factory PrepCell.fromJson(Map<String, dynamic> j) =>
      PrepCell(text: j.str('text'), by: j.str('by'), on: j.str('on'));

  final String text;
  final String by;
  final String on;
}

class PrepSubject {
  const PrepSubject({
    required this.id,
    required this.name,
    required this.canEdit,
    required this.mine,
    required this.cells,
  });

  factory PrepSubject.fromJson(Map<String, dynamic> j) => PrepSubject(
    id: j.str('id'),
    name: j.str('name', j.str('id')),
    canEdit: j.flag('canEdit'),
    mine: j.flag('mine'),
    cells: j.objs('cells').map(PrepCell.fromJson).toList(),
  );

  final String id;
  final String name;
  final bool canEdit;

  /// A subject the signed-in teacher teaches in this grade.
  final bool mine;

  /// One per day, in [WeeklyPrepSheet.days] order.
  final List<PrepCell> cells;
}

class WeeklyPrepSheet {
  const WeeklyPrepSheet({
    required this.program,
    required this.weekStart,
    required this.days,
    required this.subjects,
  });

  factory WeeklyPrepSheet.fromJson(Map<String, dynamic> j) => WeeklyPrepSheet(
    program: j.str('program'),
    weekStart: j.str('weekStart'),
    days: [
      for (final d in j.objs('days'))
        (date: d.str('date'), name: d.str('name')),
    ],
    subjects: j.objs('subjects').map(PrepSubject.fromJson).toList(),
  );

  final String program;
  final String weekStart;
  final List<({String date, String name})> days;
  final List<PrepSubject> subjects;
}

class ExamSeason {
  const ExamSeason({
    required this.id,
    required this.title,
    required this.fromDate,
    required this.toDate,
    required this.fromTime,
    required this.toTime,
    required this.notes,
    required this.publishedOn,
    required this.days,
    required this.programs,
    required this.cells,
  });

  factory ExamSeason.fromJson(Map<String, dynamic> j) => ExamSeason(
    id: j.str('id'),
    title: j.str('title'),
    fromDate: j.str('fromDate'),
    toDate: j.str('toDate'),
    fromTime: j.str('fromTime'),
    toTime: j.str('toTime'),
    notes: j.str('notes'),
    publishedOn: j.str('publishedOn'),
    days: [
      for (final d in j.objs('days'))
        (date: d.str('date'), label: d.str('label'), holiday: d.str('holiday')),
    ],
    programs: [
      for (final p in j.objs('programs'))
        (id: p.str('id'), label: p.str('label', p.str('id'))),
    ],
    cells: {
      for (final e in j.obj('cells').entries)
        e.key: asMap(e.value).str('name', asMap(e.value).str('course')),
    },
  );

  final String id;
  final String title;
  final String fromDate;
  final String toDate;
  final String fromTime;
  final String toTime;
  final String notes;
  final String publishedOn;
  final List<({String date, String label, String holiday})> days;
  final List<({String id, String label})> programs;

  /// `date|program` → the subject's name.
  final Map<String, String> cells;

  String? subject(String date, String program) => cells['$date|$program'];
}

class InvigilationPlan {
  const InvigilationPlan({
    required this.id,
    required this.title,
    required this.fromDate,
    required this.toDate,
    required this.notes,
    required this.days,
    required this.tables,
    required this.cells,
    required this.me,
  });

  factory InvigilationPlan.fromJson(Map<String, dynamic> j) => InvigilationPlan(
    id: j.str('id'),
    title: j.str('title'),
    fromDate: j.str('fromDate'),
    toDate: j.str('toDate'),
    notes: j.str('notes'),
    days: [
      for (final d in j.objs('days'))
        (date: d.str('date'), label: d.str('label')),
    ],
    tables: [
      for (final t in j.objs('tables'))
        (
          id: t.str('id'),
          title: t.str('title'),
          columns: [
            for (final c in t.objs('columns'))
              (key: c.str('key'), label: c.str('label', c.str('key'))),
          ],
        ),
    ],
    cells: {
      for (final e in j.obj('cells').entries)
        e.key: (
          teacher: asMap(e.value).str('teacher'),
          name: asMap(e.value).str('name'),
        ),
    },
    me: j.str('me'),
  );

  final String id;
  final String title;
  final String fromDate;
  final String toDate;
  final String notes;
  final List<({String date, String label})> days;
  final List<
    ({String id, String title, List<({String key, String label})> columns})
  >
  tables;

  /// `date|column` → who invigilates there.
  final Map<String, ({String teacher, String name})> cells;

  /// The signed-in teacher's record, to pick out their own sittings.
  final String me;

  ({String teacher, String name})? at(String date, String column) =>
      cells['$date|$column'];
}

String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
