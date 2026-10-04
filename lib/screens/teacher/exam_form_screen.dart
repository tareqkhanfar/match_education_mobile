import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/client.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../exams_screen.dart' show examDay, examTypeLabel, hexColour;
import '../../widgets/bidi_text.dart';

/// جدولة امتحان أو تعديل موعده — نظير `ExamDialog` في الويب.
///
/// وقبل الحفظ يُعرض ما لدى طلاب الشعبة في ذلك اليوم (`exams.check_conflicts`)
/// فور اختيار التاريخ: امتحانان في يوم واحد قرار يتّخذه المعلّم والجدول أمامه،
/// لذا الخادم يُرجع الحفظ الأول بالجدول ويقبل الثاني مع
/// `acknowledge_conflicts`. أما القاعة المشغولة والعطلة فيرفضهما رفضاً.
class ExamFormScreen extends StatefulWidget {
  const ExamFormScreen({super.key, required this.options, this.exam});

  /// ردّ `exams.form_options`: `{groups, courses, rooms, types}`.
  final Map<String, dynamic> options;

  /// الامتحان المعدَّل كما جاء في `exams.schedule`، أو `null` لامتحان جديد.
  final Map<String, dynamic>? exam;

  @override
  State<ExamFormScreen> createState() => _ExamFormScreenState();
}

class _ExamFormScreenState extends State<ExamFormScreen> {
  late final _exam = widget.exam;
  late final _groups = widget.options.objs('groups');
  late final _courses = widget.options.strs('courses');

  /// A teacher's subjects per section (null for the office, which sees all):
  /// only the subjects taken in the chosen section are offered — English for
  /// grade 11 on a grade 12 section is refused on save.
  List<String> get _groupCourses {
    final byGroup = widget.options['coursesByGroup'];
    if (_group != null && byGroup is Map) {
      final list = byGroup[_group];
      if (list is List && list.isNotEmpty) return list.cast<String>();
    }
    return _courses;
  }

  late final _rooms = widget.options.objs('rooms');
  late final _types = widget.options.objs('types');

  late final _title = TextEditingController(text: _exam?.str('title') ?? '');
  late final _max = TextEditingController(
    text: fmtNum(_exam?.dblOr('max') ?? 100),
  );
  late String? _group =
      _exam?.strOr('student_group') ??
      (_groups.length == 1 ? _groups.first.str('id') : null);
  late String? _course =
      _exam?.strOr('course') ?? (_courses.length == 1 ? _courses.first : null);
  late String _type = _exam?.str('exam_type', 'Final') ?? 'Final';
  late String? _date = _exam?.strOr('date');
  late TimeOfDay _from = _time(_exam?.strOr('from_time')) ?? _nine;
  late TimeOfDay _to =
      _time(_exam?.strOr('to_time')) ?? const TimeOfDay(hour: 10, minute: 30);
  late String? _room = _exam?.strOr('room');

  static const _nine = TimeOfDay(hour: 9, minute: 0);

  Map<String, dynamic>? _conflicts;
  bool _checking = false;
  bool _saving = false;
  Timer? _debounce;
  int _checkSeq = 0;

  bool get _editing => _exam != null;

  static TimeOfDay? _time(String? hhmm) {
    if (hhmm == null) return null;
    final parts = hhmm.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  static int _mins(TimeOfDay t) => t.hour * 60 + t.minute;

  String _hhmm(TimeOfDay t) => isoTime(t).substring(0, 5);

  @override
  void initState() {
    super.initState();
    if (_date != null && _group != null) _scheduleCheck();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _title.dispose();
    _max.dispose();
    super.dispose();
  }

  /// يعيد فحص التعارضات بعد توقّف قصير عن التغيير.
  void _scheduleCheck() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _check);
  }

  Future<void> _check() async {
    final group = _group;
    final date = _date;
    if (group == null || date == null) {
      setState(() => _conflicts = null);
      return;
    }
    final seq = ++_checkSeq;
    setState(() => _checking = true);
    try {
      final res = await context.read<Api>().examConflicts(
        studentGroup: group,
        date: date,
        fromTime: isoTime(_from),
        toTime: isoTime(_to),
        exam: _exam?.strOr('id'),
      );
      if (!mounted || seq != _checkSeq) return;
      setState(() {
        _conflicts = res;
        _checking = false;
      });
    } catch (_) {
      if (!mounted || seq != _checkSeq) return;
      setState(() {
        _conflicts = null;
        _checking = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 1, now.month, now.day);
    final last = DateTime(now.year + 2, now.month, now.day);
    var initial = DateTime.tryParse(_date ?? '') ?? now;
    if (initial.isBefore(first) || initial.isAfter(last)) initial = now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (d == null || !mounted) return;
    setState(() => _date = isoDate(d));
    _scheduleCheck();
  }

  Future<void> _pickTime(bool from) async {
    final t = await showTimePicker(
      context: context,
      initialTime: from ? _from : _to,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (from) {
        // يحافظ على مدة الامتحان حين يتحرّك البدء.
        final length = _mins(_to) - _mins(_from);
        _from = t;
        if (length > 0) {
          final end = (_mins(t) + length).clamp(0, 23 * 60 + 59);
          _to = TimeOfDay(hour: end ~/ 60, minute: end % 60);
        }
      } else {
        _to = t;
      }
    });
    _scheduleCheck();
  }

  /// موعد من أسبوع الشعبة: يوم وحصة (أو حصص متتالية) — يُحوَّل إلى ساعات
  /// الحصص نفسها كما يقرؤها الخادم من دوام الشعبة.
  Future<void> _pickFromWeek() async {
    final group = _group;
    if (group == null) return;
    final picked = await showAppSheet<(String, String, String)>(
      context,
      child: _WeekPicker(
        group: group,
        exam: _exam?.strOr('id'),
        initialDate: _date,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = picked.$1;
      _from = _time(picked.$2) ?? _from;
      _to = _time(picked.$3) ?? _to;
    });
    _scheduleCheck();
  }

  Future<void> _pickRoom() async {
    final c = context.c;
    final picked = await showAppSheet<String>(
      context,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: L('القاعة', 'Room').of(context)),
            const SizedBox(height: 6),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.block_rounded, color: c.muted),
                    title: Text(L('بدون قاعة', 'No room').of(context)),
                    selected: _room == null,
                    onTap: () => Navigator.of(context).pop(''),
                  ),
                  for (final r in _rooms)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.meeting_room_rounded,
                        color: c.primary,
                      ),
                      title: Text(r.str('name', r.str('id'))),
                      trailing: r.integer('capacity') > 0
                          ? Num(
                              L(
                                'تتسع ${r.integer('capacity')}',
                                'Seats ${r.integer('capacity')}',
                              ).of(context),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            )
                          : null,
                      selected: _room == r.str('id'),
                      onTap: () => Navigator.of(context).pop(r.str('id')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _room = picked.isEmpty ? null : picked);
  }

  Future<void> _save({bool acknowledge = false}) async {
    final s = Strings.of(context);
    if (_group == null || _course == null || _date == null) {
      showAppToast(
        context,
        L(
          'الشعبة والمادة وتاريخ الامتحان مطلوبة',
          'Section, subject and date are required',
        ).of(context),
      );
      return;
    }
    if (_mins(_to) <= _mins(_from)) {
      showAppToast(
        context,
        L(
          'وقت الانتهاء يجب أن يكون بعد وقت البدء.',
          'The end time must be after the start time.',
        ).of(context),
      );
      return;
    }
    final max = parseNumber(_max.text);
    if (max != null && max <= 0) {
      showAppToast(
        context,
        L(
          'الدرجة العظمى يجب أن تكون أكبر من صفر',
          'The maximum must be above zero',
        ).of(context),
      );
      return;
    }
    final payload = <String, dynamic>{
      if (_editing) 'id': _exam!.str('id'),
      'title': _title.text.trim(),
      'student_group': _group,
      'course': _course,
      'exam_type': _type,
      'schedule_date': _date,
      'from_time': isoTime(_from),
      'to_time': isoTime(_to),
      'room': ?_room,
      'max': max ?? 100,
      if (acknowledge) 'acknowledge_conflicts': 1,
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    try {
      final res = await api.saveExam(payload);
      if (!mounted) return;
      showAppToast(
        context,
        serverMessage(context, res) ??
            (_editing
                    ? L('تم تحديث الامتحان', 'Exam updated')
                    : L('تمت جدولة الامتحان', 'Exam scheduled'))
                .of(context),
      );
      Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final detail = e.data is Map ? asMap(e.data) : const <String, dynamic>{};
      if (detail.flag('needs_confirmation')) {
        // الخادم يُرجع الحفظ الأول بجدول من لديه امتحان آخر ذلك اليوم.
        setState(() => _conflicts = detail.obj('conflicts'));
        final go = await confirmAction(
          context,
          title: L(
            'تعارض مع امتحانات أخرى',
            'Clashes with other exams',
          ).of(context),
          body: e.displayIn(s.isArabic),
          confirm: L('حفظ رغم ذلك', 'Save anyway').of(context),
        );
        if (go && mounted) await _save(acknowledge: true);
        return;
      }
      showAppToast(context, e.displayIn(s.isArabic));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, s.errGeneric);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final room = _rooms.where((r) => r.str('id') == _room).firstOrNull;
    final group = _groups.where((g) => g.str('id') == _group).firstOrNull;
    final overCapacity =
        room != null &&
        group != null &&
        room.integer('capacity') > 0 &&
        group.integer('students') > room.integer('capacity');
    final minutes = _mins(_to) - _mins(_from);

    return TeacherPage(
      title: _editing
          ? L('تعديل موعد الامتحان', 'Edit exam').of(context)
          : L('جدولة امتحان', 'Schedule an exam').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: _editing
              ? L('حفظ التعديلات', 'Save changes').of(context)
              : L('جدولة', 'Schedule').of(context),
          icon: Icons.event_available_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          FieldLabel(
            L('عنوان الامتحان (اختياري)', 'Title (optional)').of(context),
          ),
          AppTextField(
            controller: _title,
            hint: L(
              'يُشتق من المادة والشعبة إن تُرك فارغاً',
              'Taken from the subject and section if left empty',
            ).of(context),
          ),
          FieldLabel(L('الشعبة', 'Section').of(context), required: true),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in _groups)
                ChoiceChip(
                  // الاسم والعدد نصّان منفصلان: في سطر واحد يختلط اتجاههما.
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(g.str('name', g.str('id'))),
                      const SizedBox(width: 6),
                      Text(
                        L(
                          '${g.integer('students')} طالب',
                          g.integer('students') == 1
                              ? '1 pupil'
                              : '${g.integer('students')} pupils',
                        ).of(context),
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                  selected: _group == g.str('id'),
                  onSelected: (_) {
                    setState(() {
                      _group = g.str('id');
                      final allowed = _groupCourses;
                      if (_course != null && !allowed.contains(_course)) {
                        _course = null;
                      }
                      if (_course == null && allowed.length == 1) {
                        _course = allowed.first;
                      }
                    });
                    _scheduleCheck();
                  },
                ),
            ],
          ),
          if (_groups.isEmpty)
            Text(
              L(
                'لا شعب مسندة إليك في هذه الفترة.',
                'No sections are assigned to you this term.',
              ).of(context),
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          FieldLabel(L('المادة', 'Subject').of(context), required: true),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final course in _groupCourses)
                ChoiceChip(
                  label: Text(course),
                  selected: _course == course,
                  onSelected: (_) => setState(() => _course = course),
                ),
            ],
          ),
          FieldLabel(L('نوع الامتحان', 'Exam type').of(context)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in _types)
                ChoiceChip(
                  avatar: CircleAvatar(
                    radius: 5,
                    backgroundColor: hexColour(t.str('colour')) ?? c.primary,
                  ),
                  label: Text(examTypeLabel(context, t)),
                  showCheckmark: false,
                  selected: _type == t.str('code'),
                  onSelected: (_) => setState(() => _type = t.str('code')),
                ),
            ],
          ),
          if (_group != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: Text(
                L(
                  'اختيار الموعد من أسبوع الشعبة (بالحصص)',
                  "Pick from the section's week (by period)",
                ).of(context),
              ),
              onPressed: _pickFromWeek,
            ),
          ],
          FieldLabel(L('التاريخ', 'Date').of(context), required: true),
          PickerBox(
            icon: Icons.event_rounded,
            text: _date == null
                ? L('اختر تاريخ الامتحان', 'Pick the date').of(context)
                : examDay(context, _date!),
            placeholder: _date == null,
            onTap: _pickDate,
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FieldLabel(L('من الساعة', 'From').of(context)),
                    PickerBox(
                      icon: Icons.schedule_rounded,
                      text: _hhmm(_from),
                      onTap: () => _pickTime(true),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FieldLabel(L('إلى الساعة', 'To').of(context)),
                    PickerBox(
                      icon: Icons.schedule_rounded,
                      text: _hhmm(_to),
                      onTap: () => _pickTime(false),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              minutes > 0
                  ? L('المدة $minutes دقيقة', '$minutes minutes').of(context)
                  : L(
                      'وقت الانتهاء يجب أن يكون بعد وقت البدء.',
                      'The end time must be after the start time.',
                    ).of(context),
              style: TextStyle(
                fontSize: 11.5,
                color: minutes > 0 ? c.muted : c.danger,
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FieldLabel(L('القاعة', 'Room').of(context)),
                    PickerBox(
                      icon: Icons.meeting_room_rounded,
                      text: room == null
                          ? L('بدون قاعة', 'No room').of(context)
                          : room.str('name', room.str('id')),
                      placeholder: room == null,
                      onTap: _pickRoom,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FieldLabel(L('الدرجة العظمى', 'Maximum').of(context)),
                    AppTextField(
                      controller: _max,
                      number: true,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (overCapacity)
            _Notice(
              tone: Tone.warm,
              icon: Icons.warning_amber_rounded,
              text: L(
                'عدد طلاب الشعبة (${group.integer('students')}) أكبر من سعة القاعة (${room.integer('capacity')}).',
                'The section has ${group.integer('students')} pupils; the room seats ${room.integer('capacity')}.',
              ).of(context),
            ),
          const SizedBox(height: 14),
          _ConflictsPanel(
            conflicts: _conflicts,
            checking: _checking,
            ready: _group != null && _date != null,
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.tone, required this.icon, required this.text});

  final Tone tone;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.c.tone(tone);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// من لديه من طلاب الشعبة شيء آخر في ذلك اليوم — تلميذاً تلميذاً.
class _ConflictsPanel extends StatelessWidget {
  const _ConflictsPanel({
    required this.conflicts,
    required this.checking,
    required this.ready,
  });

  final Map<String, dynamic>? conflicts;
  final bool checking;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (!ready) return const SizedBox.shrink();
    final data = conflicts;
    final header = Row(
      children: [
        Icon(Icons.fact_check_rounded, size: 18, color: c.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            L(
              'امتحانات الطلاب في ذلك اليوم',
              'Pupils’ exams that day',
            ).of(context),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        if (checking)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
    if (data == null) {
      return AppCard(padding: const EdgeInsets.all(14), child: header);
    }
    final holiday = data.strOr('holiday');
    final students = data.objs('students');
    final overlapping = data.integer('overlapping');
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (holiday != null)
            _Notice(
              tone: Tone.danger,
              icon: Icons.event_busy_rounded,
              text: L(
                'المدرسة مغلقة في هذا اليوم — $holiday',
                'The school is closed that day — $holiday',
              ).of(context),
            ),
          if (students.isEmpty && holiday == null)
            _Notice(
              tone: Tone.success,
              icon: Icons.check_circle_rounded,
              text: L(
                'لا امتحانات أخرى لطلاب هذه الشعبة في هذا اليوم.',
                'No other exams for this section’s pupils that day.',
              ).of(context),
            ),
          if (students.isNotEmpty) ...[
            _Notice(
              tone: overlapping > 0 ? Tone.danger : Tone.warm,
              icon: Icons.warning_amber_rounded,
              text: [
                L(
                  'لدى ${students.length} طالباً امتحانات أخرى في هذا اليوم.',
                  '${students.length} pupil(s) already sit something that day.',
                ).of(context),
                if (overlapping > 0)
                  L(
                    '$overlapping منهم في الوقت نفسه.',
                    '$overlapping at the same time.',
                  ).of(context),
              ].join(' '),
            ),
            const SizedBox(height: 6),
            for (final st in students) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Text(
                  st.str('name', st.str('student')),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              for (final x in st.objs('conflicts'))
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8, top: 2),
                  child: Row(
                    children: [
                      Icon(
                        x.flag('overlapping')
                            ? Icons.error_rounded
                            : Icons.circle,
                        size: x.flag('overlapping') ? 14 : 6,
                        color: x.flag('overlapping') ? c.danger : c.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          [
                            x.str('course', x.str('title')),
                            x.str('student_group'),
                            if (x.str('from_time').isNotEmpty)
                              '\u200E${x.str('from_time')}–${x.str('to_time')}',
                          ].join(' · ').bidi,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: x.flag('overlapping') ? c.danger : c.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

/// أسبوع الشعبة حصةً حصة: الدرس، والامتحانات المحجوزة (للشعبة بالأحمر،
/// ولطلابها مع شعبة أخرى بالبرتقالي)، والعطل. لمسة على مربع تختار اليوم
/// والحصة، ولمسة على مربع لاحق في اليوم نفسه تمدّ الامتحان إليه.
class _WeekPicker extends StatefulWidget {
  const _WeekPicker({required this.group, this.exam, this.initialDate});

  final String group;
  final String? exam;
  final String? initialDate;

  @override
  State<_WeekPicker> createState() => _WeekPickerState();
}

class _WeekPickerState extends State<_WeekPicker> {
  late DateTime _week = _sunday(
    DateTime.tryParse(widget.initialDate ?? '') ?? DateTime.now(),
  );
  late Future<Map<String, dynamic>> _future = _load();
  String? _day;
  int _first = 0;
  int _last = 0;

  static DateTime _sunday(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday % 7));
  }

  Future<Map<String, dynamic>> _load() => context.read<Api>().examAvailability(
    studentGroup: widget.group,
    weekStart: isoDate(_week),
    exam: widget.exam,
  );

  void _move(int weeks) => setState(() {
    _week = _week.add(Duration(days: 7 * weeks));
    _future = _load();
  });

  void _tap(String date, int order) => setState(() {
    if (date == _day && _first > 0 && order > _first && _last == _first) {
      _last = order;
    } else {
      _day = date;
      _first = order;
      _last = order;
    }
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = Strings.of(context).isArabic;
    final today = isoDate(DateTime.now());
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          final data = snap.data;
          final periods = data?.objs('periods') ?? const [];
          final days = data?.objs('days') ?? const [];
          String time(int order, bool start) {
            for (final p in periods) {
              if (p.integer('order') == order) {
                return p.str(start ? 'from' : 'to');
              }
            }
            return '';
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: L(
                  'اختر من أسبوع الشعبة',
                  "The section's week",
                ).of(context),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => _move(-1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                  Expanded(
                    child: Center(
                      child: Num(
                        '${isoDate(_week)} – ${isoDate(_week.add(const Duration(days: 4)))}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _move(1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                ],
              ),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (periods.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    L(
                      'لا توجد أوقات حصص لهذه الشعبة — اختر الساعة يدوياً.',
                      'No period times for this section — set the clock by hand.',
                    ).of(context),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted),
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    child: Table(
                      columnWidths: const {0: FixedColumnWidth(54)},
                      children: [
                        TableRow(
                          children: [
                            const SizedBox.shrink(),
                            for (final d in days)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Column(
                                  children: [
                                    Text(
                                      d.str('label'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: c.fg,
                                      ),
                                    ),
                                    Num(
                                      d.str('date').length >= 10
                                          ? d.str('date').substring(5)
                                          : d.str('date'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        for (final (pi, p) in periods.indexed)
                          TableRow(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      p.str('name'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: c.fg,
                                      ),
                                    ),
                                    Num(
                                      p.str('from'),
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (final d in days)
                                Builder(
                                  builder: (context) {
                                    final cells = d.objs('cells');
                                    final cell = pi < cells.length
                                        ? cells[pi]
                                        : const <String, dynamic>{};
                                    final booked = cell.objs('exams');
                                    final holiday = d.str('holiday').isNotEmpty;
                                    final past =
                                        d.str('date').compareTo(today) < 0;
                                    final order = p.integer('order');
                                    final chosen =
                                        d.str('date') == _day &&
                                        order >= _first &&
                                        order <= _last &&
                                        _first > 0;
                                    final own = booked.any(
                                      (e) => e.flag('own'),
                                    );
                                    final (bg, fg) = chosen
                                        ? (c.primary, Colors.white)
                                        : holiday
                                        ? (c.bg, c.muted)
                                        : booked.isNotEmpty
                                        ? c.tone(own ? Tone.danger : Tone.warm)
                                        : (c.card, c.muted);
                                    return Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: holiday || past
                                            ? null
                                            : () => _tap(d.str('date'), order),
                                        child: Container(
                                          height: 44,
                                          alignment: Alignment.center,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: bg,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: chosen
                                                  ? c.primary
                                                  : c.border,
                                            ),
                                          ),
                                          child: Text(
                                            holiday
                                                ? (pi == 0
                                                      ? (ar ? 'عطلة' : 'Off')
                                                      : '')
                                                : booked.isNotEmpty
                                                ? booked.first.str('course')
                                                : cell.str('lesson'),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight:
                                                  booked.isNotEmpty || chosen
                                                  ? FontWeight.w800
                                                  : FontWeight.w500,
                                              color: past && !chosen
                                                  ? c.muted.withValues(
                                                      alpha: .5,
                                                    )
                                                  : fg,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                L(
                  'أحمر: امتحان للشعبة · برتقالي: امتحان لطلابها مع شعبة أخرى. المس مربعاً ثم مربعاً لاحقاً في اليوم نفسه للتمديد.',
                  'Red: this section has an exam · Orange: its pupils sit one with another section. Tap a square, then a later one the same day to extend.',
                ).of(context),
                style: TextStyle(fontSize: 10.5, height: 1.5, color: c.muted),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: _day == null
                    ? L('اختر مربعاً', 'Pick a square').of(context)
                    : '${L('اعتماد', 'Use').of(context)} ${time(_first, true)}–${time(_last, false)}',
                icon: Icons.check_rounded,
                onPressed: _day == null
                    ? null
                    : () => Navigator.of(
                        context,
                      ).pop((_day!, time(_first, true), time(_last, false))),
              ),
            ],
          );
        },
      ),
    );
  }
}
