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
  late Future<Map<String, List<ScheduleSlot>>> _future;
  String? _loadedFor;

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
  List<DateTime> _currentWeek() {
    final now = DateTime.now();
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
  Future<Map<String, List<ScheduleSlot>>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().weekTimetable(
      weekStart: _iso(_week.first),
      student: app.viewedStudent,
    );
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
    return Column(
      children: [
        if (staff)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ToolButton(
                icon: Icons.print_rounded,
                label: L(
                  'طباعة الخطة الأسبوعية',
                  'Print the weekly plan',
                ).of(context),
                tone: Tone.primary,
                onTap: _printWeeklyPlan,
              ),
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
          child: FutureBuilder<Map<String, List<ScheduleSlot>>>(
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
                  snapshot.data ?? const <String, List<ScheduleSlot>>{};
              final slots = week[_dayKeys[_selected]] ?? const <ScheduleSlot>[];
              if (slots.isEmpty) {
                return EmptyState(
                  icon: Icons.event_busy_rounded,
                  title: s.noLessonsThisDay,
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                itemCount: slots.length,
                separatorBuilder: (_, _) => const SizedBox(height: 11),
                itemBuilder: (context, i) => _SlotCard(slot: slots[i]),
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
