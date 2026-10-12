import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/agenda_api.dart';
import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';

// --- colours ----------------------------------------------------------------------

/// لون نوع من أنواع الأجندة: خلفية هادئة، ونص مقروء عليها، ونقطة مصمتة.
class AgendaTone {
  const AgendaTone(this.bg, this.fg, this.dot);
  final Color bg;
  final Color fg;
  final Color dot;
}

/// (‎-100 فاتح، ‎-700 نص فاتح، ‎-500 نقطة، ‎-300 نص داكن) — نفس ألوان
/// `WS_COLORS` في الويب (blue = sky، green = emerald).
const _palette = <String, (int, int, int, int)>{
  'blue': (0xFFE0F2FE, 0xFF0369A1, 0xFF0EA5E9, 0xFF7DD3FC),
  'green': (0xFFD1FAE5, 0xFF047857, 0xFF10B981, 0xFF6EE7B7),
  'teal': (0xFFCCFBF1, 0xFF0F766E, 0xFF14B8A6, 0xFF5EEAD4),
  'violet': (0xFFEDE9FE, 0xFF6D28D9, 0xFF8B5CF6, 0xFFC4B5FD),
  'pink': (0xFFFCE7F3, 0xFFBE185D, 0xFFEC4899, 0xFFF9A8D4),
  'orange': (0xFFFFEDD5, 0xFFC2410C, 0xFFF97316, 0xFFFDBA74),
  'amber': (0xFFFEF3C7, 0xFFB45309, 0xFFF59E0B, 0xFFFCD34D),
  'red': (0xFFFEE2E2, 0xFFB91C1C, 0xFFEF4444, 0xFFFCA5A5),
};

AgendaTone agendaTone(BuildContext context, String key) {
  final c = context.c;
  if (key == 'gray') return AgendaTone(c.secondary, c.muted, c.muted);
  final p = _palette[key];
  if (p == null) return AgendaTone(c.primarySoft, c.primary, c.primary);
  final dark = Theme.of(context).brightness == Brightness.dark;
  final dot = Color(p.$3);
  return dark
      ? AgendaTone(
          Color.alphaBlend(dot.withValues(alpha: 0.2), c.card),
          Color(p.$4),
          dot,
        )
      : AgendaTone(Color(p.$1), Color(p.$2), dot);
}

// --- dates ------------------------------------------------------------------------

const _monthsAr = [
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيار',
  'حزيران',
  'تموز',
  'آب',
  'أيلول',
  'تشرين الأول',
  'تشرين الثاني',
  'كانون الأول',
];
const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdaysAr = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// «تشرين الأول 2026».
String agendaMonth(BuildContext context, DateTime d) {
  final ar = Strings.of(context).isArabic;
  return '${(ar ? _monthsAr : _monthsEn)[d.month - 1]} ${d.year}';
}

/// «الاثنين 12 تشرين الأول» — والسنة إن لم تكن هذه السنة.
String agendaDate(BuildContext context, DateTime d) {
  final ar = Strings.of(context).isArabic;
  final day = (ar ? _weekdaysAr : _weekdaysEn)[d.weekday - 1];
  final month = (ar ? _monthsAr : _monthsEn)[d.month - 1];
  final year = d.year == DateTime.now().year ? '' : ' ${d.year}';
  return '$day ${d.day} $month$year';
}

/// متى: يوم، أو من يوم إلى يوم، ثم الوقت إن لم يكن طوال اليوم.
String agendaSpan(BuildContext context, AgendaEvent ev) {
  final a = ev.start;
  final b = ev.end;
  if (a == null) return ev.from;
  final when = b == null || b == a
      ? agendaDate(context, a)
      : '${agendaDate(context, a)} — ${agendaDate(context, b)}';
  if (ev.allDay || ev.fromTime.isEmpty) return when;
  return '$when · ${ltr('${ev.fromTime}–${ev.toTime}')}';
}

String _hhmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay? _parseTime(String raw) {
  final p = raw.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  if (h == null || m == null) return null;
  return TimeOfDay(hour: h, minute: m);
}

// --- labels -----------------------------------------------------------------------

L audienceLabel(String key, String serverLabel) => switch (key) {
  'school' => L(
    serverLabel.isEmpty ? 'كل المدرسة' : serverLabel,
    'Whole school',
  ),
  'programs' => L(
    serverLabel.isEmpty ? 'صفوف محددة' : serverLabel,
    'Some grades',
  ),
  'groups' => L(
    serverLabel.isEmpty ? 'شعب محددة' : serverLabel,
    'Some sections',
  ),
  'staff' => L(serverLabel.isEmpty ? 'الطاقم فقط' : serverLabel, 'Staff only'),
  _ => L(serverLabel, serverLabel),
};

L statusLabel(String status) => switch (status) {
  agendaTentative => const L('مبدئي', 'Tentative'),
  agendaCancelled => const L('ملغى', 'Cancelled'),
  _ => const L('مؤكد', 'Confirmed'),
};

/// أثر النوع على الدوام، كما يُعرض ملاحظاتٍ صغيرة تحت اختيار النوع.
List<(IconData, L)> agendaEffects(AgendaType t) => [
  if (t.closesSchool)
    (
      Icons.block_rounded,
      const L(
        'عطلة: لا حضور ولا حصص ولا امتحانات',
        'Holiday: no attendance, lessons or exams',
      ),
    ),
  if (t.noLessons)
    (
      Icons.event_busy_rounded,
      const L('تُعلَّق حصص الفئة المعنية', "The audience's lessons stop"),
    ),
  if (t.examPeriod)
    (Icons.fact_check_rounded, const L('فترة امتحانات', 'Exam period')),
  if (t.staffOnly) (Icons.groups_rounded, const L('للطاقم فقط', 'Staff only')),
  if (t.notify)
    (
      Icons.notifications_active_rounded,
      const L('تنبيه الفئة عند الإضافة', 'Notifies the audience'),
    ),
];

/// ملاحظة صغيرة للقراءة فقط.
class EffectNote extends StatelessWidget {
  const EffectNote({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: c.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
          ),
        ],
      ),
    );
  }
}

/// شارة النوع بلونه.
class TypeBadge extends StatelessWidget {
  const TypeBadge({super.key, required this.label, required this.color});

  final String label;
  final String color;

  @override
  Widget build(BuildContext context) {
    final t = agendaTone(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: t.bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: t.fg,
        ),
      ),
    );
  }
}

/// زر اختيار صغير: بلون نوع إن أُعطي، وإلا بلون النظام.
class _SelectChip extends StatelessWidget {
  const _SelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = color == null ? null : agendaTone(context, color!);
    final bg = selected ? (tone?.bg ?? c.primarySoft) : c.card;
    final fg = selected ? (tone?.fg ?? c.primary) : c.fg;
    final border = selected ? (tone?.fg ?? c.primary) : c.border;
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: border, width: selected ? 1.4 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tone != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: tone.dot,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ] else if (selected) ...[
                Icon(Icons.check_rounded, size: 14, color: fg),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- add / edit -------------------------------------------------------------------

/// ما انتهت إليه ورقة التعديل.
enum AgendaSheetResult { saved, deleted }

/// إضافة حدث أو تعديله (المكتب). الورقة تحفظ بنفسها: رفض الخادم (مثلاً
/// «اختر الشعب المعنية») يظهر داخلها فلا يضيع ما كُتب.
class AgendaEventSheet extends StatefulWidget {
  const AgendaEventSheet({
    super.key,
    required this.options,
    this.event,
    this.date,
  });

  final AgendaOptions options;

  /// الحدث المعدَّل، أو `null` لحدث جديد.
  final AgendaEvent? event;

  /// يوم الحدث الجديد.
  final DateTime? date;

  @override
  State<AgendaEventSheet> createState() => _AgendaEventSheetState();
}

class _AgendaEventSheetState extends State<AgendaEventSheet> {
  late final AgendaEvent? _ev = widget.event;
  late String _type = _ev?.type ?? _firstType();
  late final _title = TextEditingController(text: _ev?.title ?? '');
  late final _location = TextEditingController(text: _ev?.location ?? '');
  late final _description = TextEditingController(text: _ev?.description ?? '');
  late DateTime _from = _ev?.start ?? _day(widget.date ?? DateTime.now());
  late DateTime _to = _ev?.end ?? _from;
  late bool _allDay = _ev?.allDay ?? true;
  late TimeOfDay? _fromTime = _parseTime(_ev?.fromTime ?? '');
  late TimeOfDay? _toTime = _parseTime(_ev?.toTime ?? '');
  late String _audience = _ev?.audience ?? 'school';
  late final Set<String> _groups = {...?_ev?.groups};
  late final Set<String> _programs = {...?_ev?.programs};
  late String _status = _ev?.status ?? agendaConfirmed;
  // «تُعلَّق الحصص» من النوع لا من الحدث: يُحفظ للحدث فقط ما زاده عليه.
  late bool _noLessons =
      (_ev?.noLessons ?? false) &&
      !(widget.options.type(_ev?.type ?? '')?.noLessons ?? false) &&
      !(widget.options.type(_ev?.type ?? '')?.closesSchool ?? false);
  // تعديل حدث لا يعيد تنبيه أحد إلا إن طُلب.
  late bool _notify = _ev == null;
  bool _busy = false;
  String? _error;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  String _firstType() {
    for (final t in widget.options.types) {
      if (t.isActive) return t.key;
    }
    return widget.options.types.isEmpty ? '' : widget.options.types.first.key;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  AgendaType? get _typeRow => widget.options.type(_type);

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final first = start ? DateTime(now.year - 2) : _from;
    final initial = start ? _from : (_to.isBefore(_from) ? _from : _to);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _from = _day(picked);
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = _day(picked);
      }
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          (start ? _fromTime : _toTime) ??
          TimeOfDay(hour: start ? 8 : 10, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() => start ? _fromTime = picked : _toTime = picked);
  }

  String? _validate(BuildContext context) {
    if (_type.isEmpty) {
      return L('اختر نوع الحدث.', 'Choose a type.').of(context);
    }
    if (_title.text.trim().isEmpty) {
      return L('اكتب عنوان الحدث.', 'Write a title.').of(context);
    }
    if (_audience == 'groups' && _groups.isEmpty) {
      return L('اختر الشعب المعنية.', 'Choose the sections.').of(context);
    }
    if (_audience == 'programs' && _programs.isEmpty) {
      return L('اختر الصفوف المعنية.', 'Choose the grades.').of(context);
    }
    if (!_allDay && (_fromTime == null || _toTime == null)) {
      return L(
        'حدّد وقت البداية والنهاية، أو اجعله طوال اليوم.',
        'Set the start and end times, or make it all day.',
      ).of(context);
    }
    return null;
  }

  Map<String, dynamic> _payload() {
    final t = _typeRow;
    final suspends = t != null && (t.noLessons || t.closesSchool);
    return {
      if (_ev != null) 'id': _ev.id,
      'title': _title.text.trim(),
      'type': _type,
      'status': _status,
      'from': isoDate(_from),
      'to': isoDate(_to.isBefore(_from) ? _from : _to),
      'allDay': _allDay ? 1 : 0,
      'fromTime': _allDay || _fromTime == null ? '' : _hhmm(_fromTime!),
      'toTime': _allDay || _toTime == null ? '' : _hhmm(_toTime!),
      'audience': _audience,
      'groups': _audience == 'groups' ? _groups.toList() : <String>[],
      'programs': _audience == 'programs' ? _programs.toList() : <String>[],
      'location': _location.text.trim(),
      'description': _description.text.trim(),
      'noLessons': !suspends && _noLessons ? 1 : 0,
      'notify': (t?.notify ?? false) && _notify ? 1 : 0,
    };
  }

  Future<void> _run(
    Future<Object?> Function(Api api) op,
    AgendaSheetResult result,
  ) async {
    final api = context.read<Api>();
    final arabic = Strings.of(context).isArabic;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await op(api);
      if (mounted) Navigator.of(context).pop(result);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.displayIn(arabic);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = Strings.of(context).errGeneric;
        });
      }
    }
  }

  Future<void> _save() async {
    final problem = _validate(context);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final payload = _payload();
    await _run((api) => api.saveAgendaEvent(payload), AgendaSheetResult.saved);
  }

  Future<void> _delete() async {
    final closes = _typeRow?.closesSchool ?? false;
    final ok = await confirmAction(
      context,
      title: L('حذف الحدث؟', 'Delete the event?').of(context),
      body: closes
          ? L(
              'سيُحذف الحدث وتعود أيامه أيام دوام عادية.',
              'The event goes and its days become school days again.',
            ).of(context)
          : L(
              'سيُحذف الحدث من الأجندة.',
              'The event will be removed from the agenda.',
            ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final id = _ev!.id;
    await _run((api) => api.deleteAgendaEvent(id), AgendaSheetResult.deleted);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final o = widget.options;
    final t = _typeRow;
    final effects = t == null ? const <(IconData, L)>[] : agendaEffects(t);
    final suspends = t != null && (t.noLessons || t.closesSchool);
    final height = MediaQuery.sizeOf(context).height;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.86),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: _ev == null
                ? L('حدث جديد على الأجندة', 'New agenda event').of(context)
                : L('تعديل الحدث', 'Edit the event').of(context),
          ),
          const SizedBox(height: 4),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(L('النوع', 'Type').of(context)),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final type in o.types)
                        if (type.isActive || type.key == _type)
                          _SelectChip(
                            label: type.label,
                            color: type.color,
                            selected: type.key == _type,
                            onTap: () => setState(() => _type = type.key),
                          ),
                    ],
                  ),
                  if (effects.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (icon, label) in effects)
                          EffectNote(icon: icon, label: label.of(context)),
                      ],
                    ),
                  ],
                  FieldLabel(L('العنوان', 'Title').of(context), required: true),
                  AppTextField(
                    controller: _title,
                    hint: (t?.closesSchool ?? false)
                        ? L(
                            'مثلاً: عطلة عيد الفطر',
                            'e.g. Eid al-Fitr holiday',
                          ).of(context)
                        : L(
                            'مثلاً: رحلة الصف السابع إلى أريحا',
                            'e.g. Grade 7 trip to Jericho',
                          ).of(context),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FieldLabel(L('من تاريخ', 'From').of(context)),
                            PickerBox(
                              icon: Icons.event_rounded,
                              text: agendaDate(context, _from),
                              onTap: () => _pickDate(start: true),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FieldLabel(L('إلى تاريخ', 'To').of(context)),
                            PickerBox(
                              icon: Icons.event_rounded,
                              text: agendaDate(context, _to),
                              onTap: () => _pickDate(start: false),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SwitchRow(
                    title: L('طوال اليوم', 'All day').of(context),
                    value: _allDay,
                    onChanged: (v) => setState(() => _allDay = v),
                  ),
                  if (!_allDay)
                    Row(
                      children: [
                        Expanded(
                          child: PickerBox(
                            icon: Icons.schedule_rounded,
                            text: _fromTime == null
                                ? L('من الساعة', 'Starts').of(context)
                                : _hhmm(_fromTime!),
                            placeholder: _fromTime == null,
                            onTap: () => _pickTime(start: true),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            L('إلى', 'to').of(context),
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ),
                        Expanded(
                          child: PickerBox(
                            icon: Icons.schedule_rounded,
                            text: _toTime == null
                                ? L('إلى الساعة', 'Ends').of(context)
                                : _hhmm(_toTime!),
                            placeholder: _toTime == null,
                            onTap: () => _pickTime(start: false),
                          ),
                        ),
                      ],
                    ),
                  FieldLabel(L('لمن', 'For whom').of(context)),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final a in o.audiences)
                        _SelectChip(
                          label: audienceLabel(a.id, a.label).of(context),
                          selected: _audience == a.id,
                          onTap: () => setState(() => _audience = a.id),
                        ),
                    ],
                  ),
                  if (_audience == 'programs' || _audience == 'groups') ...[
                    const SizedBox(height: 8),
                    _ChoiceBox(
                      choices: _audience == 'programs' ? o.programs : o.groups,
                      selected: _audience == 'programs' ? _programs : _groups,
                      empty: _audience == 'programs'
                          ? L('لا صفوف', 'No grades').of(context)
                          : L('لا شعب', 'No sections').of(context),
                      onToggle: (id) => setState(() {
                        final set = _audience == 'programs'
                            ? _programs
                            : _groups;
                        if (!set.remove(id)) set.add(id);
                      }),
                    ),
                  ],
                  if ((t?.closesSchool ?? false) &&
                      _audience != 'school' &&
                      _audience != 'staff') ...[
                    const SizedBox(height: 6),
                    Text(
                      L(
                        'عطلة لصفوف أو شعب بعينها لا تُغلق المدرسة كلها — تُعلَّق حصص هذه الفئة فقط.',
                        "A holiday for some grades or sections doesn't close the school — only their lessons stop.",
                      ).of(context),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: c.warmFg,
                      ),
                    ),
                  ],
                  FieldLabel(L('المكان', 'Location').of(context)),
                  AppTextField(
                    controller: _location,
                    hint: L('اختياري', 'Optional').of(context),
                  ),
                  FieldLabel(L('الحالة', 'Status').of(context)),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in const [
                        agendaConfirmed,
                        agendaTentative,
                        agendaCancelled,
                      ])
                        _SelectChip(
                          label: statusLabel(s).of(context),
                          selected: _status == s,
                          onTap: () => setState(() => _status = s),
                        ),
                    ],
                  ),
                  if (_status == agendaCancelled) ...[
                    const SizedBox(height: 6),
                    Text(
                      L(
                        'الملغى يبقى في السجل بلا أثر على الدوام.',
                        'A cancelled event stays on record with no effect.',
                      ).of(context),
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                  FieldLabel(L('الوصف', 'Description').of(context)),
                  AppTextField(
                    controller: _description,
                    lines: 3,
                    hint: L('اختياري', 'Optional').of(context),
                  ),
                  const SizedBox(height: 6),
                  if (!suspends)
                    SwitchRow(
                      title: L('تعليق الحصص', 'Suspend lessons').of(context),
                      subtitle: L(
                        'تُعلَّق حصص الفئة المعنية في أيام هذا الحدث',
                        "The audience's lessons stop on these days",
                      ).of(context),
                      value: _noLessons,
                      onChanged: (v) => setState(() => _noLessons = v),
                    ),
                  if (t?.notify ?? false)
                    SwitchRow(
                      title: _ev == null
                          ? L(
                              'تنبيه الفئة المعنية الآن',
                              'Notify the audience now',
                            ).of(context)
                          : L(
                              'إرسال تنبيه (إن لم يُرسل من قبل)',
                              "Send a notice (if it wasn't sent)",
                            ).of(context),
                      value: _notify,
                      onChanged: (v) => setState(() => _notify = v),
                    ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: c.dangerSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.danger,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          PrimaryButton(
            label: L('حفظ', 'Save').of(context),
            icon: Icons.check_rounded,
            loading: _busy,
            onPressed: _save,
          ),
          if (_ev != null) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: c.danger),
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(L('حذف الحدث', 'Delete the event').of(context)),
            ),
          ],
        ],
      ),
    );
  }
}

/// اختيار متعدد للصفوف أو الشعب، في صندوق يتمرّر إن طالت القائمة.
class _ChoiceBox extends StatelessWidget {
  const _ChoiceBox({
    required this.choices,
    required this.selected,
    required this.onToggle,
    required this.empty,
  });

  final List<AgendaChoice> choices;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      constraints: const BoxConstraints(maxHeight: 190),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: choices.isEmpty
          ? Text(empty, style: TextStyle(fontSize: 12, color: c.muted))
          : SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final ch in choices)
                    _SelectChip(
                      label: ch.label,
                      selected: selected.contains(ch.id),
                      onTap: () => onToggle(ch.id),
                    ),
                ],
              ),
            ),
    );
  }
}

// --- read-only --------------------------------------------------------------------

/// تفاصيل حدث لمن لا يعدّله: النوع، والفئة، ومتى وأين، وأثره على الدوام.
class AgendaDetailsSheet extends StatelessWidget {
  const AgendaDetailsSheet({super.key, required this.event, this.options});

  final AgendaEvent event;
  final AgendaOptions? options;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ev = event;
    final tone = agendaTone(context, ev.color);
    final names = {
      for (final p in options?.programs ?? const <AgendaChoice>[])
        p.id: p.label,
      for (final g in options?.groups ?? const <AgendaChoice>[]) g.id: g.label,
    };
    final who = ev.audience == 'groups'
        ? ev.groups
        : (ev.audience == 'programs' ? ev.programs : const <String>[]);
    final title = ev.isWeekly
        ? L('عطلة أسبوعية', 'Weekly day off').of(context)
        : ev.title;
    final height = MediaQuery.sizeOf(context).height;

    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, height: 1.5, color: c.fg),
            ),
          ),
        ],
      ),
    );

    Widget note(String text, Color bg, Color fg) => Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          height: 1.5,
          color: fg,
        ),
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: title),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      TypeBadge(label: ev.typeLabel, color: ev.color),
                      Pill(
                        audienceLabel(
                          ev.audience,
                          ev.audienceLabel,
                        ).of(context),
                        tone: Tone.muted,
                      ),
                      if (ev.status != agendaConfirmed)
                        Pill(
                          statusLabel(ev.status).of(context),
                          tone: Tone.warm,
                        ),
                    ],
                  ),
                  line(Icons.event_rounded, agendaSpan(context, ev)),
                  if (ev.location.isNotEmpty)
                    line(Icons.place_outlined, ev.location),
                  if (who.isNotEmpty)
                    line(
                      Icons.groups_rounded,
                      who.map((id) => names[id] ?? id).join('، '),
                    ),
                  if (ev.description.isNotEmpty)
                    line(Icons.notes_rounded, ev.description),
                  if (ev.closesSchool)
                    note(
                      L(
                        'المدرسة مغلقة: لا حضور ولا حصص ولا امتحانات.',
                        'The school is closed: no attendance, lessons or exams.',
                      ).of(context),
                      c.dangerSoft,
                      c.danger,
                    )
                  else if (ev.noLessons)
                    note(
                      L(
                        'تُعلَّق حصص الفئة المعنية في هذا اليوم.',
                        "The audience's lessons are suspended that day.",
                      ).of(context),
                      c.warmSoft,
                      c.warmFg,
                    ),
                  if (ev.examPeriod)
                    note(
                      L('فترة امتحانات.', 'Exam period.').of(context),
                      tone.bg,
                      tone.fg,
                    ),
                  if (ev.source == 'holiday')
                    line(
                      Icons.info_outline_rounded,
                      L(
                        'عطلة مسجّلة في قائمة العطل من خارج الأجندة.',
                        'A holiday entered on the holiday list, outside the agenda.',
                      ).of(context),
                    ),
                  if (ev.isWeekly)
                    line(
                      Icons.info_outline_rounded,
                      L(
                        'عطلة أسبوعية من إعدادات قائمة العطل.',
                        "A weekly day off from the holiday list's settings.",
                      ).of(context),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
