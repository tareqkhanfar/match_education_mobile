import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/client.dart';
import '../../api/school_sheets_api.dart';
import '../../l10n/strings.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import 'specialist_forms_screen.dart' show printFormHtml;

/// The Sunday a day's school week starts on.
DateTime _sundayOf(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.subtract(Duration(days: day.weekday % 7));
}

String _slashed(String iso) => iso.replaceAll('-', '/');

/// A picker sheet: one line per option, the current one ticked.
Future<String?> _pick(
  BuildContext context, {
  required String title,
  required List<({String id, String label, String? note})> options,
  String? current,
}) => showAppSheet<String>(
  context,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader(title: title),
      const SizedBox(height: 8),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final o in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  o.label,
                  style: TextStyle(
                    fontWeight: o.id == current
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: context.c.fg,
                  ),
                ),
                subtitle: o.note == null
                    ? null
                    : Text(o.note!, style: TextStyle(color: context.c.success)),
                trailing: o.id == current
                    ? Icon(Icons.check_rounded, color: context.c.primary)
                    : null,
                onTap: () => Navigator.of(context).pop(o.id),
              ),
          ],
        ),
      ),
    ],
  ),
);

class _Bar extends StatelessWidget {
  const _Bar({
    required this.title,
    required this.onPick,
    this.subtitle,
    this.onPrint,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onPick;
  final VoidCallback? onPrint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      onTap: onPick,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
              ],
            ),
          ),
          if (onPick != null) Icon(Icons.unfold_more_rounded, color: c.muted),
          if (onPrint != null)
            IconButton(
              tooltip: context.isArabic ? 'طباعة' : 'Print',
              icon: Icon(Icons.print_rounded, color: c.primary),
              onPressed: onPrint,
            ),
        ],
      ),
    );
  }
}

// ======================================================================
// «تحضير الحصص الأسبوعية»
// ======================================================================

/// A grade's week, subject by subject, as the teachers fill it. On the
/// phone a day is a card and a subject a line in it; tapping a line opens
/// it for writing. Every teacher may fill any square (the school's rule);
/// one's own subjects are marked.
class WeeklyPrepScreen extends StatefulWidget {
  const WeeklyPrepScreen({super.key});

  @override
  State<WeeklyPrepScreen> createState() => _WeeklyPrepScreenState();
}

class _WeeklyPrepScreenState extends State<WeeklyPrepScreen> {
  late final Future<WeeklyPrepOptions> _options = context
      .read<Api>()
      .weeklyPrepOptions();
  String? _program;
  DateTime _week = _sundayOf(DateTime.now());
  Future<WeeklyPrepSheet>? _sheet;
  bool _mineOnly = false;

  String _t(String ar, String en) => context.isArabic ? ar : en;

  void _load() {
    final p = _program;
    if (p == null) return;
    setState(() {
      _sheet = context.read<Api>().weeklyPrepSheet(
        program: p,
        weekStart: isoDate(_week),
      );
    });
  }

  Future<void> _edit(
    WeeklyPrepSheet sheet,
    PrepSubject subject,
    int day,
  ) async {
    final d = sheet.days[day];
    final cell = subject.cells.length > day
        ? subject.cells[day]
        : const PrepCell();
    final controller = TextEditingController(text: cell.text);
    final text = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title:
                '${subject.name} — ${d.name} ${_slashed(d.date).substring(5)}',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            minLines: 4,
            maxLines: 9,
            decoration: InputDecoration(
              hintText: _t(
                'ماذا ستُعطي في هذه الحصة؟',
                'What this lesson covers',
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          if (cell.by.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _t('آخر من كتب: ${cell.by}', 'Last written by ${cell.by}'),
              style: TextStyle(fontSize: 11, color: context.c.muted),
            ),
          ],
          const SizedBox(height: 12),
          Builder(
            builder: (sheetContext) => PrimaryButton(
              label: _t('حفظ', 'Save'),
              onPressed: () => Navigator.of(sheetContext).pop(controller.text),
            ),
          ),
        ],
      ),
    );
    if (text == null || text.trim() == cell.text.trim() || !mounted) return;
    try {
      final r = await context.read<Api>().saveWeeklyPrep(
        program: sheet.program,
        weekStart: sheet.weekStart,
        changes: [
          {'course': subject.id, 'date': d.date, 'text': text.trim()},
        ],
      );
      if (!mounted) return;
      showAppToast(
        context,
        r.saved > 0
            ? _t('تم الحفظ', 'Saved')
            : _t(
                'لم يُحفظ — الخانة ليست من موادك',
                'Not saved — not your subject',
              ),
      );
      _load();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return FutureBuilder<WeeklyPrepOptions>(
      future: _options,
      builder: (context, os) {
        if (os.hasError) {
          return ErrorView(error: os.error, title: s.errGeneric);
        }
        final opts = os.data;
        if (opts == null) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Skeleton(height: 220, radius: 20),
          );
        }
        if (opts.programs.isEmpty) {
          return EmptyState(
            icon: Icons.edit_calendar_outlined,
            title: _t('لا توجد صفوف', 'No grades'),
          );
        }
        if (_program == null) {
          final first = opts.programs.firstWhere(
            (p) => p.mine,
            orElse: () => opts.programs.first,
          );
          _program = first.id;
          _sheet = context.read<Api>().weeklyPrepSheet(
            program: first.id,
            weekStart: isoDate(_week),
          );
        }
        final label = opts.programs
            .where((p) => p.id == _program)
            .map((p) => p.label)
            .firstOrNull;
        return RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              _Bar(
                title: _t('الصف ${label ?? ''}', 'Grade ${label ?? ''}'),
                subtitle: _t('اضغط لتغيير الصف', 'Tap to change grade'),
                onPick: () async {
                  final id = await _pick(
                    context,
                    title: _t('اختر الصف', 'Pick a grade'),
                    current: _program,
                    options: [
                      for (final p in opts.programs)
                        (
                          id: p.id,
                          label: p.label,
                          note: p.mine ? _t('من صفوفي', 'I teach here') : null,
                        ),
                    ],
                  );
                  if (id != null && id != _program) {
                    _program = id;
                    _load();
                  }
                },
                onPrint: () => printFormHtml(
                  context,
                  () => context.read<Api>().printWeeklyPrep(
                    program: _program!,
                    weekStart: isoDate(_week),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    tooltip: _t('الأسبوع السابق', 'Previous week'),
                    icon: Icon(
                      context.isArabic
                          ? Icons.chevron_right_rounded
                          : Icons.chevron_left_rounded,
                    ),
                    onPressed: () {
                      _week = _week.subtract(const Duration(days: 7));
                      _load();
                    },
                  ),
                  Expanded(
                    child: Num(
                      '${_slashed(isoDate(_week))} — ${_slashed(isoDate(_week.add(const Duration(days: 4))))}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: _t('الأسبوع التالي', 'Next week'),
                    icon: Icon(
                      context.isArabic
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                    ),
                    onPressed: () {
                      _week = _week.add(const Duration(days: 7));
                      _load();
                    },
                  ),
                ],
              ),
              if (opts.isTeacher)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _mineOnly,
                  onChanged: (v) => setState(() => _mineOnly = v),
                  title: Text(
                    _t('موادي فقط', 'My subjects only'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.fg),
                  ),
                ),
              FutureBuilder<WeeklyPrepSheet>(
                future: _sheet,
                builder: (context, ss) {
                  if (ss.connectionState == ConnectionState.waiting) {
                    return const Skeleton(height: 260, radius: 20);
                  }
                  if (ss.hasError) {
                    return ErrorView(
                      error: ss.error,
                      title: s.errGeneric,
                      onRetry: _load,
                    );
                  }
                  final sheet = ss.data;
                  if (sheet == null || sheet.subjects.isEmpty) {
                    return EmptyState(
                      icon: Icons.menu_book_outlined,
                      title: _t(
                        'لا توجد مواد لهذا الصف',
                        'No subjects for this grade',
                      ),
                    );
                  }
                  final subjects = [
                    for (final sub in sheet.subjects)
                      if (!_mineOnly || sub.mine) sub,
                  ];
                  return Column(
                    children: [
                      for (var di = 0; di < sheet.days.length; di++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: AppCard(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      sheet.days[di].name,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w900,
                                        color: c.fg,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Num(
                                      _slashed(sheet.days[di].date),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                for (final sub in subjects)
                                  _PrepLine(
                                    subject: sub,
                                    cell: sub.cells.length > di
                                        ? sub.cells[di]
                                        : const PrepCell(),
                                    onTap: sub.canEdit
                                        ? () => _edit(sheet, sub, di)
                                        : null,
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PrepLine extends StatelessWidget {
  const _PrepLine({required this.subject, required this.cell, this.onTap});

  final PrepSubject subject;
  final PrepCell cell;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.name,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  if (subject.mine)
                    Text(
                      ar ? 'من موادك' : 'yours',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: c.success,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cell.text.isEmpty ? '—' : cell.text,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: cell.text.isEmpty ? c.muted : c.fg,
                    ),
                  ),
                  if (cell.by.isNotEmpty)
                    Text(
                      cell.by,
                      style: TextStyle(fontSize: 10, color: c.muted),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.edit_rounded, size: 16, color: c.muted),
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// «برنامج الامتحانات»
// ======================================================================

/// An exam season as the school prints it: each exam day, and the subject
/// each grade sits. Built on the web; read and printed here.
class ExamScheduleScreen extends StatefulWidget {
  const ExamScheduleScreen({super.key});

  @override
  State<ExamScheduleScreen> createState() => _ExamScheduleScreenState();
}

class _ExamScheduleScreenState extends State<ExamScheduleScreen> {
  late final Future<List<SheetListItem>> _list = context
      .read<Api>()
      .examSeasons();
  String? _season;
  Future<ExamSeason>? _detail;
  String? _grade;

  String _t(String ar, String en) => context.isArabic ? ar : en;

  void _open(String id) => setState(() {
    _season = id;
    _grade = null;
    _detail = context.read<Api>().examSeason(id);
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return FutureBuilder<List<SheetListItem>>(
      future: _list,
      builder: (context, ls) {
        if (ls.hasError) return ErrorView(error: ls.error, title: s.errGeneric);
        final list = ls.data;
        if (list == null) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Skeleton(height: 220, radius: 20),
          );
        }
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.calendar_month_outlined,
            title: _t('لا يوجد برنامج امتحانات بعد', 'No exam programme yet'),
            subtitle: _t(
              'تُعدّه الإدارة من الموقع.',
              'The office builds it on the web.',
            ),
          );
        }
        if (_season == null) {
          _season = list.first.id;
          _detail = context.read<Api>().examSeason(_season!);
        }
        final current = list.firstWhere(
          (x) => x.id == _season,
          orElse: () => list.first,
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
          children: [
            _Bar(
              title: current.title,
              subtitle: current.note == 'published'
                  ? _t('منشور للشعب', 'Published to sections')
                  : _t('لم يُنشر بعد', 'Not published yet'),
              onPick: list.length > 1
                  ? () async {
                      final id = await _pick(
                        context,
                        title: _t('برنامج الامتحانات', 'Exam programme'),
                        current: _season,
                        options: [
                          for (final x in list)
                            (
                              id: x.id,
                              label: x.title,
                              note: _slashed(x.fromDate),
                            ),
                        ],
                      );
                      if (id != null && id != _season) _open(id);
                    }
                  : null,
              onPrint: () => printFormHtml(
                context,
                () => context.read<Api>().printExamSeason(_season!),
              ),
            ),
            const SizedBox(height: 10),
            FutureBuilder<ExamSeason>(
              future: _detail,
              builder: (context, ds) {
                if (ds.connectionState == ConnectionState.waiting) {
                  return const Skeleton(height: 300, radius: 20);
                }
                if (ds.hasError) {
                  return ErrorView(error: ds.error, title: s.errGeneric);
                }
                final d = ds.data!;
                final grades = _grade == null
                    ? d.programs
                    : d.programs.where((p) => p.id == _grade).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (d.fromTime.isNotEmpty || d.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          [
                            if (d.fromTime.isNotEmpty)
                              _t(
                                'من \u2066${d.fromTime}\u2069 إلى \u2066${d.toTime}\u2069',
                                '${d.fromTime}–${d.toTime}',
                              ),
                            if (d.notes.isNotEmpty) d.notes,
                          ].join(' · '),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _Choice(
                            label: _t('كل الصفوف', 'All grades'),
                            on: _grade == null,
                            onTap: () => setState(() => _grade = null),
                          ),
                          for (final p in d.programs)
                            _Choice(
                              label: p.label,
                              on: _grade == p.id,
                              onTap: () => setState(() => _grade = p.id),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final day in d.days)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    day.label,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: c.fg,
                                    ),
                                  ),
                                ],
                              ),
                              if (day.holiday.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Pill(day.holiday, tone: Tone.warm),
                                )
                              else
                                for (final p in grades)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 7),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            p.label,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: c.muted,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          d.subject(day.date, p.id) ?? '—',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color:
                                                d.subject(day.date, p.id) ==
                                                    null
                                                ? c.muted
                                                : c.fg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: on,
        onSelected: (_) => onTap(),
        selectedColor: c.primarySoft,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: on ? c.primary : c.fg,
        ),
      ),
    );
  }
}

// ======================================================================
// «برنامج مراقبة الامتحانات»
// ======================================================================

/// Who invigilates which section or hall on each exam day. A teacher sees
/// their own sittings first («مراقباتي») and can switch to the whole plan.
class InvigilationScreen extends StatefulWidget {
  const InvigilationScreen({super.key});

  @override
  State<InvigilationScreen> createState() => _InvigilationScreenState();
}

class _InvigilationScreenState extends State<InvigilationScreen> {
  late final Future<List<SheetListItem>> _list = context
      .read<Api>()
      .invigilationPlans();
  String? _plan;
  Future<InvigilationPlan>? _detail;
  bool? _mine;

  String _t(String ar, String en) => context.isArabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return FutureBuilder<List<SheetListItem>>(
      future: _list,
      builder: (context, ls) {
        if (ls.hasError) return ErrorView(error: ls.error, title: s.errGeneric);
        final list = ls.data;
        if (list == null) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Skeleton(height: 220, radius: 20),
          );
        }
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.verified_user_outlined,
            title: _t('لا يوجد برنامج مراقبة بعد', 'No invigilation plan yet'),
            subtitle: _t(
              'تُعدّه الإدارة من الموقع.',
              'The office builds it on the web.',
            ),
          );
        }
        if (_plan == null) {
          _plan = list.first.id;
          _detail = context.read<Api>().invigilationPlan(_plan!);
        }
        final current = list.firstWhere(
          (x) => x.id == _plan,
          orElse: () => list.first,
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
          children: [
            _Bar(
              title: current.title,
              subtitle: _slashed(current.fromDate),
              onPick: list.length > 1
                  ? () async {
                      final id = await _pick(
                        context,
                        title: _t('برنامج المراقبة', 'Invigilation plan'),
                        current: _plan,
                        options: [
                          for (final x in list)
                            (id: x.id, label: x.title, note: null),
                        ],
                      );
                      if (id != null && id != _plan) {
                        setState(() {
                          _plan = id;
                          _mine = null;
                          _detail = context.read<Api>().invigilationPlan(id);
                        });
                      }
                    }
                  : null,
              onPrint: () => printFormHtml(
                context,
                () => context.read<Api>().printInvigilationPlan(_plan!),
              ),
            ),
            const SizedBox(height: 10),
            FutureBuilder<InvigilationPlan>(
              future: _detail,
              builder: (context, ds) {
                if (ds.connectionState == ConnectionState.waiting) {
                  return const Skeleton(height: 300, radius: 20);
                }
                if (ds.hasError) {
                  return ErrorView(error: ds.error, title: s.errGeneric);
                }
                final p = ds.data!;
                final mineCells = [
                  for (final day in p.days)
                    for (final t in p.tables)
                      for (final col in t.columns)
                        if (p.me.isNotEmpty &&
                            p.at(day.date, col.key)?.teacher == p.me)
                          (day: day, table: t.title, column: col.label),
                ];
                final mineOnly = _mine ?? (p.me.isNotEmpty);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (p.me.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.successSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.verified_user_rounded, color: c.success),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                mineCells.isEmpty
                                    ? _t(
                                        'لا مراقبات لك في هذا البرنامج',
                                        'No sittings for you in this plan',
                                      )
                                    : _t(
                                        'مراقباتك في هذا البرنامج: ${mineCells.length}',
                                        'Your sittings: ${mineCells.length}',
                                      ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: mineOnly,
                        onChanged: (v) => setState(() => _mine = v),
                        title: Text(
                          _t('مراقباتي فقط', 'My sittings only'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                      ),
                    ],
                    if (mineOnly && p.me.isNotEmpty)
                      for (final m in mineCells)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.event_available_rounded,
                                  color: c.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.day.label,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: c.fg,
                                        ),
                                      ),
                                      Text(
                                        [
                                          if (m.table.isNotEmpty) m.table,
                                          m.column,
                                        ].join(' · '),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                    else
                      for (final day in p.days)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      day.label,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: c.fg,
                                      ),
                                    ),
                                  ],
                                ),
                                for (final t in p.tables) ...[
                                  if (p.tables.length > 1 && t.title.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        t.title,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: c.primary,
                                        ),
                                      ),
                                    ),
                                  for (final col in t.columns)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              col.label,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: c.muted,
                                              ),
                                            ),
                                          ),
                                          Builder(
                                            builder: (context) {
                                              final who = p.at(
                                                day.date,
                                                col.key,
                                              );
                                              final me =
                                                  who != null &&
                                                  who.teacher == p.me &&
                                                  p.me.isNotEmpty;
                                              return Container(
                                                padding: me
                                                    ? const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      )
                                                    : null,
                                                decoration: me
                                                    ? BoxDecoration(
                                                        color: c.successSoft,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              99,
                                                            ),
                                                      )
                                                    : null,
                                                child: Text(
                                                  who?.name.isNotEmpty == true
                                                      ? who!.name
                                                      : '—',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: me
                                                        ? c.success
                                                        : (who == null
                                                              ? c.muted
                                                              : c.fg),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}
