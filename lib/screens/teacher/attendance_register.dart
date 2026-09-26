import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/class_picker.dart';

/// سجل الحضور للطاقم — نظير صفحة الحضور في الويب.
///
/// الحالات ثلاث كما يقبلها الخادم ويعرضها الويب: حاضر، غائب، غائب بعذر (مع
/// سببه). «Leave» قديمة بمعنى «بعذر» فتُعرض كذلك ولا تُعرض زراً رابعاً.
/// لا يُرسل إلا ما تغيّر: السجل معتمد، وتصحيح طالب بإرسال الصف كاملاً كان
/// يلغي سجلات الجميع ويعيد إنشاءها. ولا شيء يصل الخادم قبل «حفظ» — السجل
/// وثيقة رسمية، والضغطة الخاطئة لا تكتب وحدها.
class AttendanceRegister extends StatefulWidget {
  const AttendanceRegister({super.key});

  @override
  State<AttendanceRegister> createState() => _AttendanceRegisterState();
}

const _selectable = ['Present', 'Absent', 'Excused'];

bool _excused(String? s) => s == 'Excused' || s == 'Leave';

class _AttendanceRegisterState extends State<AttendanceRegister> {
  late Future<List<Map<String, dynamic>>> _groups = context
      .read<Api>()
      .attendanceGroups();
  late final Future<Map<String, dynamic>> _holidays = context
      .read<Api>()
      .upcomingHolidays()
      .catchError((_) => <String, dynamic>{});
  String? _group;
  DateTime _day = DateTime.now();
  Future<Map<String, dynamic>>? _sheet;
  Future<Map<String, dynamic>>? _report;

  final Map<String, String> _edits = {};
  final Map<String, String> _reasons = {};
  final Map<String, TextEditingController> _reasonFields = {};
  final _bulkReason = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _bulkReason.dispose();
    for (final c in _reasonFields.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _reasonField(Map<String, dynamic> row) =>
      _reasonFields.putIfAbsent(
        row.str('student'),
        () => TextEditingController(text: _reason(row)),
      );

  void _select(String group) {
    setState(() {
      _group = group;
      _loadSheet();
      _report = context.read<Api>().groupAttendanceReport(group);
    });
  }

  void _loadSheet() {
    _edits.clear();
    _reasons.clear();
    _bulkReason.clear();
    for (final c in _reasonFields.values) {
      c.dispose();
    }
    _reasonFields.clear();
    _sheet = context.read<Api>().attendanceSheet(_group!, isoDate(_day));
  }

  void _setDay(DateTime d) {
    final today = DateTime.now();
    if (DateTime(
      d.year,
      d.month,
      d.day,
    ).isAfter(DateTime(today.year, today.month, today.day))) {
      return;
    }
    setState(() {
      _day = d;
      if (_group != null) _loadSheet();
    });
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (d != null && mounted) _setDay(d);
  }

  String _mark(Map<String, dynamic> row) =>
      _edits[row.str('student')] ?? row.strOr('status') ?? 'Present';

  String _reason(Map<String, dynamic> row) =>
      _reasons[row.str('student')] ?? row.str('reason');

  /// هل يختلف الصف عمّا يحمله الخادم؟ (منقولة من الويب حرفياً.)
  bool _pending(Map<String, dynamic> row) {
    final student = row.str('student');
    final stored = row.strOr('status');
    final local = _edits[student];
    // لم يُرصد بعد: حتى «حاضر» يستحق الحفظ إن اختاره المعلّم.
    if (stored == null) return local != null;
    final mark = local ?? stored;
    if (_excused(mark) && _excused(stored)) {
      return _reason(row) != row.str('reason');
    }
    if (local == null) return false;
    return local != stored;
  }

  void _markAll(List<Map<String, dynamic>> rows, String status) {
    setState(() {
      for (final r in rows) {
        _edits[r.str('student')] = status;
      }
      if (!_excused(status)) _bulkReason.clear();
    });
  }

  void _applyBulkReason(List<Map<String, dynamic>> rows, String value) {
    setState(() {
      for (final r in rows) {
        if (_excused(_mark(r))) {
          _reasons[r.str('student')] = value;
          _reasonField(r).text = value;
        }
      }
    });
  }

  Future<void> _save(List<Map<String, dynamic>> rows) async {
    final entries = [
      for (final r in rows)
        if (_pending(r))
          {
            'student': r.str('student'),
            'status': _mark(r),
            'reason': _excused(_mark(r)) ? _reason(r).trim() : '',
          },
    ];
    if (entries.isEmpty) return;
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveAttendance(_group!, isoDate(_day), entries),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) {
        _loadSheet();
        _report = api.groupAttendanceReport(_group!);
      }
    });
  }

  /// سبب منع الرصد في هذا اليوم، كما يرفضه الخادم.
  String? _blocked(Map<String, dynamic> holidays) {
    final iso = isoDate(_day);
    final holiday = holidays
        .objs('holidays')
        .where((h) => h.str('date') == iso)
        .firstOrNull;
    if (holiday != null) {
      return L(
        'اليوم عطلة — ${_holidayName(context, holiday.str('reason'))}. لا يمكن تسجيل الحضور.',
        'The school is closed — ${_holidayName(context, holiday.str('reason'))}.',
      ).of(context);
    }
    if (iso.compareTo(isoDate(DateTime.now())) > 0) {
      return L(
        'لا يمكن تسجيل الحضور لتاريخ مستقبلي.',
        'Attendance cannot be recorded for a future date.',
      ).of(context);
    }
    final app = context.read<AppState>();
    if (!app.periodWritable) {
      return app.period?.readOnlyReason ??
          L('الفصل الدراسي مغلق.', 'This term is closed.').of(context);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _groups,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L(
              'تعذّر تحميل الشعب',
              'Could not load sections',
            ).of(context),
            onRetry: () => setState(() {
              _groups = context.read<Api>().attendanceGroups();
            }),
          );
        }
        final groups = snap.data ?? const [];
        if (groups.isEmpty) {
          return EmptyState(
            icon: Icons.groups_rounded,
            title: L(
              'لا شعب مسندة إليك',
              'No sections assigned to you',
            ).of(context),
          );
        }
        if (_group == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _group != null) return;
            final focus = ClassFocus.of(context);
            _select(
              groups.any((g) => g.str('name') == focus)
                  ? focus!
                  : groups.first.str('name'),
            );
          });
          return const Center(child: CircularProgressIndicator());
        }
        return FutureBuilder<Map<String, dynamic>>(
          future: _holidays,
          builder: (context, h) => _body(groups, h.data ?? const {}),
        );
      },
    );
  }

  Widget _body(
    List<Map<String, dynamic>> groups,
    Map<String, dynamic> holidays,
  ) {
    final c = context.c;
    final blocked = _blocked(holidays);
    return FutureBuilder<Map<String, dynamic>>(
      future: _sheet,
      builder: (context, snap) {
        final sheet = snap.data;
        final rows = sheet?.objs('students') ?? const <Map<String, dynamic>>[];
        final marks = [for (final r in rows) _mark(r)];
        final present = marks.where((m) => m == 'Present').length;
        final absent = marks.where((m) => m == 'Absent').length;
        final excused = marks.where(_excused).length;
        final pending = rows.where(_pending).length;
        final canMark = blocked == null;

        final list = ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            if (groups.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, g) in groups.indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      ChoiceChip(
                        label: Text(g.str('student_group_name', g.str('name'))),
                        selected: _group == g.str('name'),
                        onSelected: (_) => _select(g.str('name')),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 10),
            DayBar(
              day: _day,
              onPrev: () => _setDay(_day.subtract(const Duration(days: 1))),
              onNext: () => _setDay(_day.add(const Duration(days: 1))),
              onPick: _pickDay,
              nextEnabled: isoDate(_day).compareTo(isoDate(DateTime.now())) < 0,
            ),
            if (blocked != null) ...[
              const SizedBox(height: 10),
              _Banner(text: blocked),
            ],
            const SizedBox(height: 10),
            StatRow(
              tiles: [
                StatTile(
                  value: '$present',
                  label: L('حاضر', 'Present').of(context),
                  tone: Tone.success,
                ),
                StatTile(
                  value: '$absent',
                  label: L('غائب', 'Absent').of(context),
                  tone: Tone.danger,
                ),
                StatTile(
                  value: '$excused',
                  label: L('بعذر', 'Excused').of(context),
                  tone: Tone.warm,
                ),
              ],
            ),
            if (snap.connectionState == ConnectionState.waiting) ...[
              const SizedBox(height: 12),
              const Skeleton(height: 74, radius: 16),
              const SizedBox(height: 8),
              const Skeleton(height: 74, radius: 16),
            ] else if (snap.hasError)
              ErrorView(
                error: snap.error,
                title: L(
                  'تعذّر تحميل الكشف',
                  'Could not load the register',
                ).of(context),
                onRetry: () => setState(_loadSheet),
              )
            else ...[
              if (canMark && rows.isNotEmpty) ...[
                SectionLabel(
                  L('تعيين الجميع', 'Mark everyone').of(context),
                  trailing: Text(
                    '${sheet!.integer('marked')}/${sheet.integer('total')} ${L('مسجّل', 'recorded').of(context)}',
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in _selectable)
                      ActionChip(
                        avatar: Icon(
                          _icon(st),
                          size: 16,
                          color: _colour(context, st),
                        ),
                        label: Text(_label(context, st)),
                        onPressed: () => _markAll(rows, st),
                      ),
                  ],
                ),
                if (excused > 0) ...[
                  const SizedBox(height: 8),
                  AppTextField(
                    controller: _bulkReason,
                    dense: true,
                    hint: L(
                      'سبب الغياب للجميع — يُطبَّق على كل الغائبين بعذر',
                      'One reason for every excused absence',
                    ).of(context),
                    onChanged: (v) => _applyBulkReason(rows, v),
                  ),
                ],
              ],
              SectionLabel(
                L('الطلاب', 'Pupils').of(context),
                trailing: Pill('${rows.length}', tone: Tone.muted),
              ),
              if (rows.isEmpty)
                EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: L(
                    'لا يوجد طلاب في هذه الشعبة',
                    'No pupils in this section',
                  ).of(context),
                ),
              for (final (i, r) in rows.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Row(
                    index: i + 1,
                    row: r,
                    mark: _mark(r),
                    reason: _reasonField(r),
                    pending: _pending(r),
                    enabled: canMark,
                    onMark: (st) =>
                        setState(() => _edits[r.str('student')] = st),
                    onReason: (v) =>
                        setState(() => _reasons[r.str('student')] = v),
                  ),
                ),
              _GroupReport(future: _report),
            ],
          ],
        );

        return Column(
          children: [
            Expanded(child: list),
            if (rows.isNotEmpty)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                  child: PrimaryButton(
                    label: pending == 0
                        ? L('لا تغييرات', 'No changes').of(context)
                        : L(
                            'حفظ الحضور ($pending)',
                            'Save attendance ($pending)',
                          ).of(context),
                    icon: Icons.check_rounded,
                    loading: _saving,
                    onPressed: (!canMark || pending == 0 || _saving)
                        ? null
                        : () => _save(rows),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

const _dayNames = {
  'Sunday': 'الأحد',
  'Monday': 'الإثنين',
  'Tuesday': 'الثلاثاء',
  'Wednesday': 'الأربعاء',
  'Thursday': 'الخميس',
  'Friday': 'الجمعة',
  'Saturday': 'السبت',
};

/// العطلة الأسبوعية يسمّيها الخادم باسم اليوم بالإنجليزية.
String _holidayName(BuildContext context, String reason) =>
    Strings.of(context).isArabic ? (_dayNames[reason] ?? reason) : reason;

IconData _icon(String status) => switch (status) {
  'Present' => Icons.check_rounded,
  'Absent' => Icons.close_rounded,
  _ => Icons.schedule_rounded,
};

Color _colour(BuildContext context, String status) => switch (status) {
  'Present' => context.c.success,
  'Absent' => context.c.danger,
  _ => context.c.warm,
};

String _label(BuildContext context, String status) => switch (status) {
  'Present' => L('حاضر', 'Present').of(context),
  'Absent' => L('غائب', 'Absent').of(context),
  _ => L('غائب بعذر', 'Excused').of(context),
};

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.c.tone(Tone.warm);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.event_busy_rounded, size: 19, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, height: 1.5, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.index,
    required this.row,
    required this.mark,
    required this.reason,
    required this.pending,
    required this.enabled,
    required this.onMark,
    required this.onReason,
  });

  final int index;
  final Map<String, dynamic> row;
  final String mark;
  final TextEditingController reason;
  final bool pending;
  final bool enabled;
  final ValueChanged<String> onMark;
  final ValueChanged<String> onReason;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      borderColor: pending ? c.warm.withValues(alpha: .6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '$index',
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.str('student_name', row.str('student')),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    if (pending)
                      Text(
                        L('غير محفوظ', 'Not saved').of(context),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: c.warm,
                        ),
                      ),
                  ],
                ),
              ),
              for (final st in _selectable) ...[
                const SizedBox(width: 6),
                _MarkButton(
                  status: st,
                  active: st == mark || (st == 'Excused' && mark == 'Leave'),
                  onTap: enabled ? () => onMark(st) : null,
                ),
              ],
            ],
          ),
          if (_excused(mark)) ...[
            const SizedBox(height: 8),
            AppTextField(
              controller: reason,
              dense: true,
              enabled: enabled,
              hint: L('سبب الغياب…', 'Reason for absence…').of(context),
              onChanged: onReason,
            ),
          ],
        ],
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({required this.status, required this.active, this.onTap});

  final String status;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final colour = _colour(context, status);
    return Tooltip(
      message: _label(context, status),
      child: Semantics(
        button: true,
        selected: active,
        label: _label(context, status),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active ? colour : c.card,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: active ? colour : c.border),
            ),
            child: Icon(
              _icon(status),
              size: 20,
              color: active ? Colors.white : c.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// نسبة حضور الشعبة عبر الأيام، ومن يكثر غيابه (أقل من ٨٠٪).
class _GroupReport extends StatelessWidget {
  const _GroupReport({required this.future});

  final Future<Map<String, dynamic>>? future;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: future,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return const SizedBox.shrink();
        final summary = data.obj('summary');
        final days = data.objs('rows');
        final recent = days.length > 20 ? days.sublist(days.length - 20) : days;
        final chronic = data.objs('chronic_absentees');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(
              L('حضور الشعبة', 'Section attendance').of(context),
              trailing: summary.dblOr('rate') == null
                  ? null
                  : Pill(
                      '${fmtNum(summary.dblOr('rate'))}%',
                      tone: summary.dbl('rate') >= 90
                          ? Tone.success
                          : Tone.warm,
                    ),
            ),
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: recent.isEmpty
                  ? Text(
                      L(
                        'لا توجد بيانات حضور بعد',
                        'No attendance recorded yet',
                      ).of(context),
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 90,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (final d in recent)
                                  Expanded(
                                    child: Tooltip(
                                      message:
                                          '${d.str('date')}: ${fmtNum(d.dblOr('rate'))}%',
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 1.5,
                                        ),
                                        height: 6 + 84 * d.dbl('rate') / 100,
                                        decoration: BoxDecoration(
                                          color: d.dbl('rate') >= 80
                                              ? c.primary
                                              : c.danger,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          L(
                            'آخر ${recent.length} يوماً مسجّلاً',
                            'Last ${recent.length} recorded days',
                          ).of(context),
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ],
                    ),
            ),
            SectionLabel(
              L(
                'طلاب كثيرو الغياب (أقل من ٨٠٪)',
                'Frequently absent (under 80%)',
              ).of(context),
            ),
            if (chronic.isEmpty)
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Text(
                  L(
                    'لا يوجد طلاب بنسبة غياب مرتفعة',
                    'No pupils with high absence',
                  ).of(context),
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ),
            for (final s in chronic)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.str('student_name', s.str('student')),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: (s.dbl('rate') / 100).clamp(0, 1),
                                minHeight: 6,
                                color: s.dbl('rate') < 70 ? c.danger : c.warm,
                                backgroundColor: c.bg,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        children: [
                          Text(
                            '${fmtNum(s.dblOr('rate'))}%',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                          Pill(
                            L(
                              '${s.integer('absent')} غياب',
                              '${s.integer('absent')} absent',
                            ).of(context),
                            tone: Tone.danger,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
