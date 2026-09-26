import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension OfficeHoursApi on Api {
  /// `{hours: [...], days: [{key, label}], teaching: [{day, from_time, to_time}]}`.
  Future<Map<String, dynamic>> myOfficeHours() async =>
      asMap(await client.get<dynamic>('appointments.my_office_hours'));

  /// يستبدل الساعات كلها بما يُرسل.
  Future<Map<String, dynamic>> saveOfficeHours(
    List<Map<String, dynamic>> hours,
  ) async => asMap(
    await client.post<dynamic>('appointments.save_office_hours', {
      'payload': {'hours': hours},
    }),
  );
}

const _days = [
  ('Sunday', L('الأحد', 'Sunday')),
  ('Monday', L('الإثنين', 'Monday')),
  ('Tuesday', L('الثلاثاء', 'Tuesday')),
  ('Wednesday', L('الأربعاء', 'Wednesday')),
  ('Thursday', L('الخميس', 'Thursday')),
  ('Friday', L('الجمعة', 'Friday')),
  ('Saturday', L('السبت', 'Saturday')),
];

class _Window {
  _Window({
    required this.day,
    required this.from,
    required this.to,
    this.slot = 15,
    String location = '',
    this.active = true,
    this.students = true,
    this.guardians = true,
    this.notes,
  }) : location = TextEditingController(text: location);

  final String day;
  TimeOfDay from;
  TimeOfDay to;
  int slot;
  final TextEditingController location;
  bool active;
  bool students;
  bool guardians;
  final String? notes;

  int get start => from.hour * 60 + from.minute;
  int get end => to.hour * 60 + to.minute;
}

TimeOfDay _t(String hhmm, TimeOfDay fallback) {
  final p = hhmm.split(':');
  if (p.length < 2) return fallback;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  return h == null || m == null ? fallback : TimeOfDay(hour: h, minute: m);
}

String _hhmm(TimeOfDay t) => isoTime(t).substring(0, 5);

/// ساعاتي المكتبية: فترات الاستقبال الأسبوعية التي يحجز منها الطلاب
/// والأهالي. الخادم يطرح منها حصص المعلّم والمواعيد المحجوزة، وحصص كل يوم
/// تظهر هنا حتى لا يعلن المعلّم نفسه متاحاً في وقت حصته.
class OfficeHoursScreen extends StatefulWidget {
  const OfficeHoursScreen({super.key});

  @override
  State<OfficeHoursScreen> createState() => _OfficeHoursScreenState();
}

class _OfficeHoursScreenState extends State<OfficeHoursScreen> {
  late final Future<Map<String, dynamic>> _future = _load();
  final List<_Window> _rows = [];
  bool _dirty = false;
  bool _saving = false;

  Future<Map<String, dynamic>> _load() async {
    final d = await context.read<Api>().myOfficeHours();
    for (final h in d.objs('hours')) {
      _rows.add(
        _Window(
          day: h.str('day'),
          from: _t(h.str('from_time'), const TimeOfDay(hour: 10, minute: 0)),
          to: _t(h.str('to_time'), const TimeOfDay(hour: 11, minute: 0)),
          slot: h.integer('slot_minutes', 15),
          location: h.str('location'),
          active: h.flag('is_active'),
          students: h.flag('allow_students'),
          guardians: h.flag('allow_guardians'),
          notes: h.strOr('notes'),
        ),
      );
    }
    return d;
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.location.dispose();
    }
    super.dispose();
  }

  void _changed(VoidCallback fn) => setState(() {
    fn();
    _dirty = true;
  });

  Future<void> _pick(_Window w, bool from) async {
    final t = await showTimePicker(
      context: context,
      initialTime: from ? w.from : w.to,
    );
    if (t == null || !mounted) return;
    _changed(() {
      if (from) {
        w.from = t;
      } else {
        w.to = t;
      }
    });
  }

  /// ما يرفضه الخادم يُقال هنا قبل الإرسال.
  String? _problem() {
    for (final (key, label) in _days) {
      final same = _rows.where((r) => r.day == key).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      for (final w in same) {
        if (w.end <= w.start) {
          return L(
            'وقت النهاية يجب أن يكون بعد البداية (${label.ar}).',
            'A window must end after it starts (${label.en}).',
          ).of(context);
        }
        if (w.slot > w.end - w.start) {
          return L(
            'مدة الموعد أطول من الفترة نفسها (${label.ar}).',
            'The slot is longer than the window (${label.en}).',
          ).of(context);
        }
      }
      for (var i = 1; i < same.length; i++) {
        if (same[i].start < same[i - 1].end) {
          return L(
            'فترتان متداخلتان في يوم ${label.ar}.',
            'Two windows overlap on ${label.en}.',
          ).of(context);
        }
      }
    }
    return null;
  }

  Future<void> _save() async {
    final problem = _problem();
    if (problem != null) {
      showAppToast(context, problem);
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveOfficeHours([
        for (final r in _rows)
          {
            'day': r.day,
            'from_time': _hhmm(r.from),
            'to_time': _hhmm(r.to),
            'slot_minutes': r.slot,
            'location': r.location.text.trim(),
            'is_active': r.active,
            'allow_students': r.students,
            'allow_guardians': r.guardians,
            'notes': ?r.notes,
          },
      ]),
      success: L('تم حفظ الساعات المكتبية.', 'Office hours saved.').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) _dirty = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: L('ساعاتي المكتبية', 'My office hours').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: _dirty
              ? L('حفظ', 'Save').of(context)
              : L('لا تغييرات', 'No changes').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: !_dirty || _saving ? null : _save,
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
            );
          }
          final teaching = snap.data!.objs('teaching')
            ..sort((a, b) => a.str('from_time').compareTo(b.str('from_time')));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Text(
                L(
                  'حدّد أوقات استقبالك أسبوعياً. تُطرح منها الحصص التي تدرّسها والمواعيد المحجوزة تلقائياً.',
                  'Set when you receive visitors each week. Your lessons and booked appointments are taken out automatically.',
                ).of(context),
                style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
              ),
              const SizedBox(height: 10),
              for (final (key, label) in _days)
                _day(key, label, [
                  for (final t in teaching)
                    if (t.str('day') == key)
                      '‎${t.str('from_time')}–${t.str('to_time')}',
                ]),
            ],
          );
        },
      ),
    );
  }

  Widget _day(String key, L label, List<String> lessons) {
    final c = context.c;
    final rows = _rows.where((r) => r.day == key).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label.of(context),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _changed(
                    () => _rows.add(
                      _Window(
                        day: key,
                        from: const TimeOfDay(hour: 10, minute: 0),
                        to: const TimeOfDay(hour: 11, minute: 0),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(L('فترة', 'Window').of(context)),
                ),
              ],
            ),
            if (lessons.isNotEmpty)
              Text(
                '${L('حصصك', 'Your lessons').of(context)}: ${lessons.join('، ')}',
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  L('لا توجد فترات استقبال.', 'No windows.').of(context),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
            for (final w in rows) _window(w),
          ],
        ),
      ),
    );
  }

  Widget _window(_Window w) {
    final c = context.c;
    // Material لا Container ملوّن: مفاتيح SwitchRow من ListTile تحتاج سطح
    // Material لترسم عليه.
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: c.bg,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 4, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PickerBox(
                      icon: Icons.schedule_rounded,
                      text: '${L('من', 'From').of(context)} ${_hhmm(w.from)}',
                      onTap: () => _pick(w, true),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: PickerBox(
                      icon: Icons.schedule_rounded,
                      text: '${L('إلى', 'To').of(context)} ${_hhmm(w.to)}',
                      onTap: () => _pick(w, false),
                    ),
                  ),
                  IconButton(
                    tooltip: L('حذف الفترة', 'Remove window').of(context),
                    onPressed: () => _changed(() {
                      _rows.remove(w);
                      w.location.dispose();
                    }),
                    icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                L('مدة الموعد', 'Slot length').of(context),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final m in const [10, 15, 20, 30, 45, 60])
                    ChoiceChip(
                      label: Text(L('$m د', '$m min').of(context)),
                      selected: w.slot == m,
                      onSelected: (_) => _changed(() => w.slot = m),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              AppTextField(
                controller: w.location,
                dense: true,
                hint: L(
                  'المكان — غرفة المعلمين',
                  'Place — staff room',
                ).of(context),
                onChanged: (_) => setState(() => _dirty = true),
              ),
              SwitchRow(
                title: L('يحجز الطلاب', 'Pupils may book').of(context),
                value: w.students,
                onChanged: (v) => _changed(() => w.students = v),
              ),
              SwitchRow(
                title: L('يحجز أولياء الأمور', 'Parents may book').of(context),
                value: w.guardians,
                onChanged: (v) => _changed(() => w.guardians = v),
              ),
              SwitchRow(
                title: L('مفعّلة', 'Active').of(context),
                value: w.active,
                onChanged: (v) => _changed(() => w.active = v),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
