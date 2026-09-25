import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/teacher_api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart' show Role;
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/period_sheet.dart';
import '../widgets/teacher_kit.dart';
import 'teacher/exam_form_screen.dart';

/// جدول الامتحانات لكل الأدوار.
///
/// `exams.schedule` يعيد الامتحانات قائمة واحدة، وكل امتحان يحمل `upcoming`
/// و`days_away` ولون نوعه — فالتقسيم إلى قادمة وسابقة والتجميع باليوم هنا،
/// كما يفعل الويب. المعلّم والإدارة يجدولون ويعدّلون ويحذفون؛ والمعلّم لا
/// يرى أزرار التعديل إلا على مواده (الخادم يرفض غيرها أصلاً).
class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsData {
  const _ExamsData(this.exams, this.types, this.options);
  final List<Map<String, dynamic>> exams;
  final List<Map<String, dynamic>> types;

  /// خيارات نموذج الجدولة — لمن يجدول فقط، و`null` إن تعذّر تحميلها.
  final Map<String, dynamic>? options;
}

class _ExamsScreenState extends State<ExamsScreen> {
  late final bool _canSchedule = {
    Role.admin,
    Role.secretary,
    Role.teacher,
  }.contains(context.read<AppState>().role);
  late Future<_ExamsData> _future = _load();
  int _tab = 0;
  String? _type;
  String? _group;

  Future<_ExamsData> _load() async {
    final api = context.read<Api>();
    final app = context.read<AppState>();
    final options = _canSchedule
        ? api.examFormOptions().then<Map<String, dynamic>?>(
            (o) => o,
            onError: (_) => null,
          )
        : Future<Map<String, dynamic>?>.value();
    final data = await api.examSchedule(
      student: app.role == Role.parent ? app.activeChild : null,
    );
    return _ExamsData(data.objs('exams'), data.objs('types'), await options);
  }

  void _reload() => setState(() {
    _future = _load();
  });

  /// هل يملك المستخدم تعديل هذا الامتحان؟ المعلّم: شعبته ومادته فقط.
  bool _editable(_ExamsData d, Map<String, dynamic> e) {
    if (!_canSchedule || d.options == null) return false;
    if (context.read<AppState>().role != Role.teacher) return true;
    final courses = d.options!.strs('courses');
    final groups = d.options!.objs('groups').map((g) => g.str('id'));
    return courses.contains(e.str('course')) &&
        groups.contains(e.str('student_group'));
  }

  Future<void> _openForm(_ExamsData d, [Map<String, dynamic>? exam]) async {
    final options = d.options;
    if (options == null) {
      _reload();
      return;
    }
    final saved = await pushPage<bool>(
      context,
      ExamFormScreen(options: options, exam: exam),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف امتحان ${e.str('course')}؟',
        'Delete the ${e.str('course')} exam?',
      ).of(context),
      body: L(
        '${examDay(context, e.str('date'))} — ${e.str('student_group')}. سيُحذف من جدول جميع الطلاب.',
        '${examDay(context, e.str('date'))} — ${e.str('student_group')}. It is removed from every pupil’s timetable.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(
      context,
      () async {
        await api.deleteExam(e.str('id'));
        return true;
      },
      success: L(
        'تم حذف الامتحان من الجدول',
        'Exam removed from the schedule',
      ).of(context),
    );
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final writable = context.watch<AppState>().periodWritable;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future.then((_) {}, onError: (_) {});
      },
      child: FutureBuilder<_ExamsData>(
        future: _future,
        builder: (context, snap) {
          const pad = EdgeInsets.fromLTRB(18, 0, 18, 22);
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: pad,
              children: [
                for (var i = 0; i < 4; i++)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 11),
                    child: Skeleton(height: 92, radius: 17),
                  ),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              padding: pad,
              children: [
                ErrorView(
                  error: snap.error,
                  title: s.cannotLoadExams,
                  onRetry: _reload,
                ),
              ],
            );
          }
          final d = snap.data!;
          final all = d.exams;
          final upcoming = all.where((e) => e.flag('upcoming')).toList()
            ..sort(_byDateTime);
          final next = upcoming.firstOrNull;
          final thisWeek = upcoming.where((e) {
            final days = e.intOr('days_away');
            return days != null && days <= 7;
          }).length;
          final groups = {for (final e in all) e.str('student_group')}.toList()
            ..sort();

          final visible = all.where((e) {
            if (e.flag('upcoming') != (_tab == 0)) return false;
            if (_type != null && e.str('exam_type') != _type) return false;
            if (_group != null && e.str('student_group') != _group) {
              return false;
            }
            return true;
          }).toList();
          // مجمّعة باليوم لتُقرأ كتقويم: القادمة من الأقرب، والسابقة من الأحدث.
          final byDate = <String, List<Map<String, dynamic>>>{};
          for (final e in visible) {
            byDate.putIfAbsent(e.str('date'), () => []).add(e);
          }
          final dates = byDate.keys.toList()
            ..sort((a, b) => _tab == 0 ? a.compareTo(b) : b.compareTo(a));

          return ListView(
            padding: pad,
            children: [
              if (_canSchedule) ...[
                const ReadOnlyPeriodBanner(),
                PrimaryButton(
                  label: L('جدولة امتحان', 'Schedule an exam').of(context),
                  icon: Icons.add_rounded,
                  onPressed: writable && d.options != null
                      ? () => _openForm(d)
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              StatRow(
                tiles: [
                  StatTile(
                    value: '${upcoming.length}',
                    label: L('قادمة', 'Upcoming').of(context),
                  ),
                  StatTile(
                    value: '$thisWeek',
                    label: L('خلال أسبوع', 'This week').of(context),
                    tone: Tone.warm,
                  ),
                  StatTile(
                    value: '${all.length - upcoming.length}',
                    label: L('منتهية', 'Done').of(context),
                    tone: Tone.info,
                  ),
                ],
              ),
              if (next != null && _tab == 0) ...[
                const SizedBox(height: 12),
                _NextExam(exam: next),
              ],
              const SizedBox(height: 12),
              _Tabs(
                labels: [s.upcomingExams, s.pastExams],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              if (d.types.isNotEmpty) ...[
                const SizedBox(height: 10),
                _ChipsRow(
                  children: [
                    ChoiceChip(
                      label: Text(L('كل الأنواع', 'All types').of(context)),
                      selected: _type == null,
                      onSelected: (_) => setState(() => _type = null),
                    ),
                    for (final t in d.types)
                      ChoiceChip(
                        avatar: CircleAvatar(
                          radius: 5,
                          backgroundColor:
                              hexColour(t.str('colour')) ?? context.c.primary,
                        ),
                        label: Text(examTypeLabel(context, t)),
                        showCheckmark: false,
                        selected: _type == t.str('code'),
                        onSelected: (_) =>
                            setState(() => _type = t.str('code')),
                      ),
                  ],
                ),
              ],
              if (groups.length > 1) ...[
                const SizedBox(height: 6),
                _ChipsRow(
                  children: [
                    ChoiceChip(
                      label: Text(L('كل الشُعب', 'All sections').of(context)),
                      selected: _group == null,
                      onSelected: (_) => setState(() => _group = null),
                    ),
                    for (final g in groups)
                      ChoiceChip(
                        label: Text(g),
                        selected: _group == g,
                        onSelected: (_) => setState(() => _group = g),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (dates.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: EmptyState(
                    icon: Icons.event_note_rounded,
                    title: _tab == 0 ? s.noUpcomingExams : s.noPastExams,
                    subtitle: _canSchedule
                        ? L(
                            'استخدم «جدولة امتحان» لإضافة موعد جديد.',
                            'Use “Schedule an exam” to add one.',
                          ).of(context)
                        : null,
                  ),
                ),
              for (final date in dates) ...[
                _DayHeader(date: date, first: byDate[date]!.first),
                for (final e in byDate[date]!..sort(_byDateTime))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ExamCard(
                      exam: e,
                      onEdit: writable && _editable(d, e)
                          ? () => _openForm(d, e)
                          : null,
                      onDelete: writable && _editable(d, e)
                          ? () => _delete(e)
                          : null,
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

int _byDateTime(Map<String, dynamic> a, Map<String, dynamic> b) {
  final byDate = a.str('date').compareTo(b.str('date'));
  return byDate != 0
      ? byDate
      : a.str('from_time').compareTo(b.str('from_time'));
}

/// `#rrggbb` من الخادم إلى لون؛ `null` إن كان غير صالح.
Color? hexColour(String? hex) {
  if (hex == null || hex.length != 7 || !hex.startsWith('#')) return null;
  final v = int.tryParse(hex.substring(1), radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

const _typesEn = {
  'Quiz': 'Short test',
  'Midterm': 'Midterm',
  'Final': 'Final',
  'Practical': 'Practical',
  'Oral': 'Oral',
  'Makeup': 'Make-up',
};

/// اسم نوع الامتحان: العربي من الخادم، والإنجليزي من رمزه.
String examTypeLabel(BuildContext context, Map<String, dynamic> t) {
  final code = t.str('code', t.str('exam_type'));
  final ar = t.str('label', t.str('exam_type_label', code));
  return Strings.of(context).isArabic ? ar : (_typesEn[code] ?? ar);
}

const _weekdaysAr = [
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _weekdaysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// «الثلاثاء 2026-09-29».
String examDay(BuildContext context, String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final names = Strings.of(context).isArabic ? _weekdaysAr : _weekdaysEn;
  // علامة LTR قبل التاريخ: بعد اسم يوم عربي تتحوّل أرقامه إلى أرقام عربية
  // الاتجاه فينقلب ترتيبها (29-09-2026).
  return '${names[d.weekday - 1]} \u200E$iso';
}

/// «اليوم» / «غداً» / «بعد ٣ أيام» — أوضح من تاريخ مجرّد.
(String, bool)? countdown(BuildContext context, int? days) {
  if (days == null || days < 0) return null;
  if (days == 0) return (L('اليوم', 'Today').of(context), true);
  if (days == 1) return (L('غداً', 'Tomorrow').of(context), true);
  if (days <= 10) {
    return (L('بعد $days أيام', 'In $days days').of(context), days <= 3);
  }
  return (L('بعد $days يوماً', 'In $days days').of(context), false);
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == index ? c.primarySoft : c.card,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: i == index ? c.primary : c.border),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: i == index ? c.primary : c.muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ChipsRow extends StatelessWidget {
  const _ChipsRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (i, w) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          w,
        ],
      ],
    ),
  );
}

/// أقرب امتحان، ليكون أول ما يُرى.
class _NextExam extends StatelessWidget {
  const _NextExam({required this.exam});

  final Map<String, dynamic> exam;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final colour = hexColour(exam.str('colour')) ?? c.primary;
    final left = countdown(context, exam.intOr('days_away'));
    final room = exam.strOr('room_name');
    return AppCard(
      padding: const EdgeInsets.all(14),
      color: c.primarySoft,
      borderColor: c.primary.withValues(alpha: .25),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: colour,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.event_available_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L('الامتحان القادم', 'Next exam').of(context),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.primary,
                  ),
                ),
                Text(
                  exam.str('course'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                Text(
                  [
                    examDay(context, exam.str('date')),
                    exam.str('from_time'),
                    ?room,
                  ].join(' • '),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          if (left != null) ...[
            const SizedBox(width: 8),
            Pill(left.$1, tone: left.$2 ? Tone.danger : Tone.primary),
          ],
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date, required this.first});

  final String date;
  final Map<String, dynamic> first;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final left = countdown(context, first.intOr('days_away'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              examDay(context, date),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
          ),
          if (left != null)
            Pill(left.$1, tone: left.$2 ? Tone.danger : Tone.info)
          else if (!first.flag('upcoming'))
            Pill(L('منتهٍ', 'Done').of(context), tone: Tone.muted),
        ],
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.exam, this.onEdit, this.onDelete});

  final Map<String, dynamic> exam;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final accent = hexColour(exam.str('colour')) ?? c.primary;
    final title = exam.str('title', exam.str('course'));
    final room = exam.strOr('room_name');
    final examiner = exam.strOr('examiner_name');
    final duration = exam.integer('duration');
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // شريط بلون نوع الامتحان — يميّز النهائي عن القصير بلمحة.
          Container(
            width: 4,
            height: 58,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Num(
                  exam.str('from_time'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              if (exam.str('to_time').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Num(
                    exam.str('to_time'),
                    style: TextStyle(fontSize: 10.5, color: c.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Pill(examTypeLabel(context, exam), tone: Tone.muted),
                    if (title != exam.str('course'))
                      Pill(exam.str('course'), tone: Tone.info),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 5,
                  children: [
                    _Fact(
                      icon: Icons.groups_rounded,
                      text: exam.str('student_group'),
                    ),
                    if (room != null)
                      _Fact(icon: Icons.meeting_room_rounded, text: room),
                    if (duration > 0)
                      _Fact(
                        icon: Icons.timer_outlined,
                        text: L('$duration دقيقة', '$duration min').of(context),
                      ),
                    _Fact(
                      icon: Icons.grade_outlined,
                      text: L(
                        'من ${fmtNum(exam.dblOr('max'))}',
                        'Out of ${fmtNum(exam.dblOr('max'))}',
                      ).of(context),
                    ),
                    if (examiner != null)
                      _Fact(icon: Icons.person_rounded, text: examiner),
                  ],
                ),
              ],
            ),
          ),
          if (onEdit != null || onDelete != null)
            Column(
              children: [
                if (onEdit != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('تعديل', 'Edit').of(context),
                    onPressed: onEdit,
                    icon: Icon(Icons.edit_rounded, size: 19, color: c.muted),
                  ),
                if (onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('حذف', 'Delete').of(context),
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: c.danger,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c.muted),
        const SizedBox(width: 4),
        // نص بالاتجاه المحيط: «قاعة 101» و«90 دقيقة» تنقلب داخل LTR مفروض.
        Text(text, style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    );
  }
}
