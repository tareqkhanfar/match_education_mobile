import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'home_screen.dart' show lessonStatus;
import 'lesson_plan_sheet.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';
import '../api/teacher_api.dart';
import '../widgets/teacher_kit.dart';
import 'staff/specialist_forms_screen.dart' show printFormHtml;

/// The week's timetable: a row of day chips, then that day's lessons as cards
/// with a tinted time chip — the prototype's `isSchedule` branch.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  /// The school week runs Sunday–Thursday, as the prototype's day strip does.
  /// Backend day keys. `academics.timetable` returns its `days` map keyed by
  /// the Arabic weekday name, not the English one — verified against the live
  /// site, where the keys come back as الأحد / الاثنين / …
  static const _dayKeys = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
  ];

  late List<DateTime> _week;
  late int _selected;
  late Future<
    ({Map<String, List<ScheduleSlot>> days, Map<String, dynamic> info})
  >
  _future;
  String? _loadedFor;

  /// A section's whole week instead of my own lessons (staff only).
  String? _group;
  String _groupLabel = '';

  /// Filters over the shown week.
  String _subject = '';
  String _section = '';

  @override
  void initState() {
    super.initState();
    _week = _currentWeek();
    final todayIndex = _week.indexWhere(_isToday);
    _selected = todayIndex >= 0 ? todayIndex : 0;
    _future = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A guardian switching child re-scopes the whole timetable.
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  /// Sunday of the current week, then the following four days.
  List<DateTime> _currentWeek([DateTime? at]) {
    final now = at ?? DateTime.now();
    // DateTime.weekday: Monday=1 … Sunday=7. Days since Sunday:
    final sinceSunday = now.weekday % 7;
    final sunday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: sinceSunday));
    return List.generate(5, (i) => sunday.add(Duration(days: i)));
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String _iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// One request covers the whole week; switching days is then instant.
  Future<({Map<String, List<ScheduleSlot>> days, Map<String, dynamic> info})>
  _load() {
    final app = context.read<AppState>();
    return context.read<Api>().timetableWeek(
      weekStart: _iso(_week.first),
      student: _group == null ? app.viewedStudent : null,
      studentGroup: _group,
    );
  }

  /// Any week, not only this one.
  void _goToWeek(DateTime at) {
    setState(() {
      _week = _currentWeek(at);
      final todayIndex = _week.indexWhere(_isToday);
      _selected = todayIndex >= 0 ? todayIndex : 0;
      _future = _load();
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _week.first,
      firstDate: DateTime(DateTime.now().year - 2),
      lastDate: DateTime(DateTime.now().year + 2),
    );
    if (picked != null) _goToWeek(picked);
  }

  /// «جدول شعبة»: my lessons, or one section's whole week.
  Future<void> _pickSection() async {
    final classes = await context.read<Api>().teacherClasses();
    if (!mounted) return;
    final picked = await showAppSheet<(String?, String)>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: L('عرض جدول', 'Show the timetable of').of(context),
          ),
          ListTile(
            leading: const Icon(Icons.person_rounded),
            title: Text(L('حصصي أنا', 'My lessons').of(context)),
            onTap: () => Navigator.of(context).pop((null, '')),
          ),
          for (final g in classes)
            ListTile(
              leading: const Icon(Icons.groups_rounded),
              title: Text(g.str('student_group_name', g.str('name'))),
              selected: _group == g.str('name'),
              onTap: () => Navigator.of(context).pop((
                g.str('name'),
                g.str('student_group_name', g.str('name')),
              )),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _group = picked.$1;
      _groupLabel = picked.$2;
      _subject = '';
      _section = '';
      _future = _load();
    });
  }

  void _pick(int index) => setState(() => _selected = index);

  /// «طباعة الخطة الأسبوعية»: الشعبة والأسبوع، ثم الخطة كما تُطبع.
  Future<void> _printWeeklyPlan() async {
    final api = context.read<Api>();
    final picked = await showAppSheet<(String, String)>(
      context,
      child: _WeeklyPlanPicker(firstWeek: _week.first),
    );
    if (picked == null || !mounted) return;
    await printFormHtml(
      context,
      () => api.weeklyPlan(studentGroup: picked.$1, weekStart: picked.$2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final staff = const {
      Role.teacher,
      Role.admin,
      Role.secretary,
    }.contains(context.watch<AppState>().role);
    final thisWeek = _week.first == _currentWeek().first;
    return Column(
      children: [
        if (staff)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ToolButton(
                  icon: Icons.groups_rounded,
                  label: _group == null
                      ? L('جدول شعبة', 'A section\'s week').of(context)
                      : _groupLabel,
                  tone: _group == null ? Tone.muted : Tone.primary,
                  onTap: _pickSection,
                ),
                ToolButton(
                  icon: Icons.print_rounded,
                  label: L(
                    'طباعة الخطة الأسبوعية',
                    'Print the weekly plan',
                  ).of(context),
                  tone: Tone.primary,
                  onTap: _printWeeklyPlan,
                ),
              ],
            ),
          ),
        // أي أسبوع، لا الحالي فقط.
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: L('الأسبوع السابق', 'Previous week').of(context),
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () =>
                    _goToWeek(_week.first.subtract(const Duration(days: 7))),
              ),
              Expanded(
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.event_rounded, size: 16, color: c.muted),
                        const SizedBox(width: 6),
                        Num(
                          '${_iso(_week.first)} — ${_iso(_week.last)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!thisWeek)
                TextButton(
                  onPressed: () => _goToWeek(DateTime.now()),
                  child: Text(L('هذا الأسبوع', 'This week').of(context)),
                ),
              IconButton(
                tooltip: L('الأسبوع التالي', 'Next week').of(context),
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () =>
                    _goToWeek(_week.first.add(const Duration(days: 7))),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: _week.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, i) {
              final active = i == _selected;
              return GestureDetector(
                onTap: () => _pick(i),
                child: Container(
                  width: 62,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: active ? c.primary : c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: active ? c.primary : c.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.weekdayNames[i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: active
                              ? Colors.white.withValues(alpha: 0.75)
                              : c.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Num(
                        '${_week[i].day}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: active ? Colors.white : c.fg,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          child:
              FutureBuilder<
                ({
                  Map<String, List<ScheduleSlot>> days,
                  Map<String, dynamic> info,
                })
              >(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                      itemCount: 5,
                      separatorBuilder: (_, _) => const SizedBox(height: 11),
                      itemBuilder: (_, _) => const Skeleton(height: 72),
                    );
                  }
                  if (snapshot.hasError) {
                    final error = snapshot.error;
                    return ErrorView(
                      error: error,
                      title: s.cannotLoadTimetable,
                      onRetry: () => setState(() {
                        _future = _load();
                      }),
                    );
                  }

                  final week =
                      snapshot.data?.days ??
                      const <String, List<ScheduleSlot>>{};
                  final info = snapshot.data?.info ?? const <String, dynamic>{};
                  final subjects = <String>{
                    for (final day in week.values)
                      for (final sl in day)
                        if (sl.subject.isNotEmpty) sl.subject,
                  }.toList()..sort();
                  final sections = <String>{
                    for (final day in week.values)
                      for (final sl in day)
                        if ((sl.className ?? '').isNotEmpty) sl.className!,
                  }.toList()..sort();
                  final subjectOn = subjects.contains(_subject) ? _subject : '';
                  final sectionOn = sections.contains(_section) ? _section : '';
                  final slots =
                      (week[_dayKeys[_selected]] ?? const <ScheduleSlot>[])
                          .where(
                            (sl) =>
                                (subjectOn.isEmpty ||
                                    sl.subject == subjectOn) &&
                                (sectionOn.isEmpty ||
                                    sl.className == sectionOn),
                          )
                          .toList();

                  final header = <Widget>[
                    if (info.containsKey('homeroom') ||
                        info.containsKey('quota'))
                      _InfoStrip(info: info),
                    if (subjects.length > 1 || sections.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (subjects.length > 1)
                              _FilterChipMenu(
                                label: subjectOn.isEmpty
                                    ? L('كل المواد', 'All subjects').of(context)
                                    : subjectOn,
                                options: subjects,
                                onSelected: (v) => setState(() => _subject = v),
                              ),
                            if (sections.length > 1)
                              _FilterChipMenu(
                                label: sectionOn.isEmpty
                                    ? L('كل الشعب', 'All sections').of(context)
                                    : sectionOn,
                                options: sections,
                                onSelected: (v) => setState(() => _section = v),
                              ),
                          ],
                        ),
                      ),
                  ];
                  if (slots.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                      children: [
                        ...header,
                        EmptyState(
                          icon: Icons.event_busy_rounded,
                          title: s.noLessonsThisDay,
                        ),
                      ],
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                    children: [
                      ...header,
                      for (final (i, sl) in slots.indexed) ...[
                        if (i > 0) const SizedBox(height: 11),
                        _SlotCard(slot: sl),
                      ],
                    ],
                  );
                },
              ),
        ),
      ],
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({required this.slot});

  final ScheduleSlot slot;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final status = lessonStatus(slot, Strings.of(context));
    final (bg, fg) = c.tone(status.tone);

    final card = AppCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      borderColor: status.tone == Tone.primary ? fg : null,
      child: Row(
        children: [
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Num(
                  slot.start,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Num(
                  slot.end,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: fg.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  slot.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                    decoration: slot.cancelled
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                if (_meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    _meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Pill(status.label, tone: status.tone),
              // علامة صامتة: الحصة التي لها تحضير منشور تُفتح، وغيرها لا
              // يُغري المستخدم بضغطة لا تُفضي إلى شيء.
              if (slot.hasPlan) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (slot.hasHomework) ...[
                      Icon(Icons.assignment_rounded, size: 13, color: c.warm),
                      const SizedBox(width: 4),
                    ],
                    Icon(Icons.menu_book_rounded, size: 13, color: c.primary),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );

    // الطاقم يفتح كل حصة ليحضّرها أو يوثّقها؛ الأسرة لا تفتح إلا ما له تحضير.
    final staff = const {
      Role.teacher,
      Role.admin,
      Role.secretary,
    }.contains(context.read<AppState>().role);
    if (!slot.hasPlan && (!staff || slot.cancelled)) return card;
    return InkWell(
      onTap: () =>
          showAppSheet<void>(context, child: LessonPlanSheet(slot: slot)),
      borderRadius: BorderRadius.circular(18),
      child: card,
    );
  }

  /// A teacher needs the section name to tell two lessons of the same subject
  /// apart; a student already knows their own class.
  String get _meta => [
    slot.className,
    slot.teacher,
    slot.room,
  ].where((v) => v != null && v.isNotEmpty).join(' · ').bidi;
}

class _WeeklyPlanPicker extends StatefulWidget {
  const _WeeklyPlanPicker({required this.firstWeek});

  final DateTime firstWeek;

  @override
  State<_WeeklyPlanPicker> createState() => _WeeklyPlanPickerState();
}

class _WeeklyPlanPickerState extends State<_WeeklyPlanPicker> {
  late final Future<List<Map<String, dynamic>>> _classes = context
      .read<Api>()
      .teacherClasses();
  late DateTime _week = widget.firstWeek;
  String? _group;

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _classes,
      builder: (context, snap) {
        final classes = snap.data ?? const [];
        _group ??= classes.isEmpty ? null : classes.first.str('name');
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: L(
                'طباعة الخطة الأسبوعية',
                'Print the weekly plan',
              ).of(context),
            ),
            if (!snap.hasData)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              FieldLabel(L('الشعبة', 'Section').of(context)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in classes)
                    ChoiceChip(
                      label: Text(g.str('student_group_name', g.str('name'))),
                      selected: _group == g.str('name'),
                      onSelected: (_) => setState(() => _group = g.str('name')),
                    ),
                ],
              ),
              FieldLabel(L('الأسبوع', 'Week').of(context)),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(
                      () => _week = _week.subtract(const Duration(days: 7)),
                    ),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                  Expanded(
                    child: Center(
                      child: Num(
                        '${_iso(_week)} – ${_iso(_week.add(const Duration(days: 4)))}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(
                      () => _week = _week.add(const Duration(days: 7)),
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: L('معاينة وطباعة', 'Preview & print').of(context),
                icon: Icons.print_rounded,
                onPressed: _group == null
                    ? null
                    : () => Navigator.of(context).pop((_group!, _iso(_week))),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Under the title: a section's class teacher and supervisors, or a teacher's
/// weekly quota against the lessons in their timetable.
class _InfoStrip extends StatelessWidget {
  const _InfoStrip({required this.info});

  final Map<String, dynamic> info;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final quota = info.intOr('quota');
    final weekly = info.integer('weeklyLessons');
    final over = quota != null && quota > 0 && weekly > quota;
    String chip(String label, String value) => '$label: $value';
    final items = <(String, Tone)>[
      if (info.containsKey('homeroom'))
        (
          chip(
            L('مربي الصف', 'Class teacher').of(context),
            info.str('homeroom').isEmpty
                ? L('غير محدد', 'Not set').of(context)
                : info.str('homeroom'),
          ),
          Tone.muted,
        ),
      if (info.containsKey('supervisors'))
        (
          chip(
            L('المشرف', 'Supervisor').of(context),
            info.strs('supervisors').isEmpty
                ? L('غير محدد', 'Not set').of(context)
                : info.strs('supervisors').join('، '),
          ),
          Tone.muted,
        ),
      if (info.containsKey('quota'))
        (
          '${chip(L('نصاب الحصص الأسبوعي', 'Weekly quota').of(context), quota == null || quota == 0 ? L('غير محدد', 'Not set').of(context) : '$quota')}'
              ' · ${chip(L('في الجدول', 'Scheduled').of(context), '$weekly')}'
              '${quota != null && quota > 0 ? (weekly >= quota ? (over ? ' (${L('زيادة', 'over by').of(context)} ${weekly - quota})' : ' (${L('مكتمل', 'complete').of(context)})') : ' (${L('متبقٍ', 'left').of(context)} ${quota - weekly})') : ''}',
          over ? Tone.danger : Tone.info,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (text, tone) in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.tone(tone).$1,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.tone(tone).$2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A chip that opens a menu of options; the first entry clears the filter.
class _FilterChipMenu extends StatelessWidget {
  const _FilterChipMenu({
    required this.label,
    required this.options,
    required this.onSelected,
  });

  final String label;
  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopupMenuButton<String>(
      onSelected: onSelected,
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(L('الكل', 'All').of(context))),
        for (final o in options) PopupMenuItem(value: o, child: Text(o)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.filter_list_rounded, size: 15, color: c.muted),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
