import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../activities_screen.dart';
import '../../widgets/bidi_text.dart';

/// إنشاء نشاط أو تعديله.
///
/// الخيارات من الخادم: المعلّم يرى شعبه وصفوفه ونفسه مشرفاً، ولا يُعرض عليه
/// «المدرسة كاملة»؛ والإدارة ترى كل شيء. يعيد `true` بعد الحفظ.
class ActivityFormScreen extends StatefulWidget {
  const ActivityFormScreen({super.key, this.activity, this.initialGroup});

  final Map<String, dynamic>? activity;

  /// الشعبة المقترحة لنشاط جديد (من مركز الشعبة).
  final String? initialGroup;

  @override
  State<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends State<ActivityFormScreen> {
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .activityOptions();
  late final Map<String, dynamic> _a = widget.activity ?? const {};
  late final _title = TextEditingController(text: _a.str('title'));
  late final _location = TextEditingController(text: _a.str('location'));
  late final _capacity = TextEditingController(
    text: '${_a.integer('capacity')}',
  );
  late final _fee = TextEditingController(
    text: _a.dbl('fee') == 0 ? '0' : fmtNum(_a.dbl('fee')),
  );
  late final _description = TextEditingController(
    text: stripHtml(_a.str('description')).trim(),
  );
  late String _type = _a.str('type', 'Trip');
  late String _status = _a.str('status', 'Open');
  late String? _start = _a.strOr('start_date');
  late String? _end = _a.strOr('end_date');
  late String? _from = _a.strOr('from_time');
  late String? _to = _a.strOr('to_time');
  late String? _deadline = _a.strOr('registration_deadline');
  late String? _supervisor = _a.strOr('supervisor');
  late String? _audience = _a.strOr('audience');
  late String? _program = _a.strOr('program');
  late String? _group = _a.strOr('student_group') ?? widget.initialGroup;
  late bool _consent = _a.flag('requires_consent');
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _capacity.dispose();
    _fee.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<String?> _pickDate(String? current) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current ?? '') ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    return d == null ? null : isoDate(d);
  }

  Future<String?> _pickTime(String? current) async {
    final parts = (current ?? '09:00').split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 9,
        minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
      ),
    );
    return t == null ? null : isoTime(t);
  }

  Future<void> _save(String audience) async {
    if (_title.text.trim().isEmpty || _start == null) {
      showAppToast(
        context,
        L(
          'العنوان وتاريخ البداية مطلوبان',
          'A title and a start date are required',
        ).of(context),
      );
      return;
    }
    if ((audience == 'Student Group' && _group == null) ||
        (audience == 'Program' && _program == null)) {
      showAppToast(context, Strings.of(context).activityNeedsTarget);
      return;
    }
    if (_end != null && _end!.compareTo(_start!) < 0) {
      showAppToast(
        context,
        L(
          'تاريخ النهاية قبل البداية',
          'The end date is before the start',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    String hms(String t) => t.length == 5 ? '$t:00' : t;
    final res = await runAction(
      context,
      () => api.saveActivityRecord({
        if (widget.activity != null) 'id': _a.str('id'),
        'title': _title.text.trim(),
        'activity_type': _type,
        'status': _status,
        'start_date': _start,
        'end_date': _end ?? _start,
        if (_from != null) 'from_time': hms(_from!),
        if (_to != null) 'to_time': hms(_to!),
        'location': _location.text.trim(),
        'capacity': int.tryParse(_capacity.text.trim()) ?? 0,
        'fee': double.tryParse(_fee.text.trim()) ?? 0,
        'supervisor': _supervisor ?? '',
        'target_audience': audience,
        'program': audience == 'Program' ? _program : '',
        'student_group': audience == 'Student Group' ? _group : '',
        'registration_deadline': _deadline ?? '',
        'requires_consent': _consent ? 1 : 0,
        'description': _description.text.trim().isEmpty
            ? ''
            : textToHtml(_description.text.trim()),
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final teacher = context.watch<AppState>().role == Role.teacher;
    return FutureBuilder<Map<String, dynamic>>(
      future: _options,
      builder: (context, snap) {
        final o = snap.data;
        final audiences = o == null
            ? const <String>[]
            : (o.strs('audiences').isEmpty
                  ? const ['All', 'Program', 'Student Group']
                  : o.strs('audiences'));
        final audience = audiences.contains(_audience)
            ? _audience!
            : (audiences.isEmpty
                  ? 'All'
                  : audiences.contains(teacher ? 'Student Group' : 'All')
                  ? (teacher ? 'Student Group' : 'All')
                  : audiences.first);
        return TeacherPage(
          title: widget.activity == null
              ? L('نشاط جديد', 'New activity').of(context)
              : L('تعديل النشاط', 'Edit activity').of(context),
          bottom: o == null
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: PrimaryButton(
                    label: L('حفظ', 'Save').of(context),
                    icon: Icons.check_rounded,
                    loading: _saving,
                    onPressed: _saving ? null : () => _save(audience),
                  ),
                ),
          body: Builder(
            builder: (context) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ErrorView(
                  error: snap.error,
                  title: L('تعذّر التحميل', 'Could not load').of(context),
                );
              }
              return _form(o!, audiences, audience);
            },
          ),
        );
      },
    );
  }

  Widget _chips(
    List<(String, String)> options,
    String? value,
    ValueChanged<String> pick,
  ) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (code, label) in options)
        ChoiceChip(
          label: Text(label),
          selected: value == code,
          onSelected: (_) => setState(() => pick(code)),
        ),
    ],
  );

  String _label(String code, String arabic) =>
      Strings.of(context).isArabic ? arabic : codeLabel(context, code);

  Widget _form(
    Map<String, dynamic> o,
    List<String> audiences,
    String audience,
  ) {
    final audienceLabels = {
      'All': L('كل المدرسة', 'Whole school'),
      'Program': L('صف محدد', 'One grade'),
      'Student Group': L('شعبة محددة', 'One section'),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        FieldLabel(L('عنوان النشاط', 'Title').of(context), required: true),
        AppTextField(controller: _title),
        const SizedBox(height: 12),
        FieldLabel(L('النوع', 'Type').of(context)),
        _chips(
          [
            for (final t in o.objs('types'))
              (t.str('code'), _label(t.str('code'), t.str('label'))),
          ],
          _type,
          (v) => _type = v,
        ),
        const SizedBox(height: 12),
        FieldLabel(L('الحالة', 'Status').of(context)),
        _chips(
          [
            for (final t in o.objs('statuses'))
              (t.str('code'), _label(t.str('code'), t.str('label'))),
          ],
          _status,
          (v) => _status = v,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(
                    L('تاريخ البداية', 'Starts').of(context),
                    required: true,
                  ),
                  PickerBox(
                    icon: Icons.event_rounded,
                    text: _start ?? L('اختر', 'Pick').of(context),
                    placeholder: _start == null,
                    onTap: () async {
                      final d = await _pickDate(_start);
                      if (d != null) setState(() => _start = d);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(L('تاريخ النهاية', 'Ends').of(context)),
                  PickerBox(
                    icon: Icons.event_rounded,
                    text: _end ?? L('نفس اليوم', 'Same day').of(context),
                    placeholder: _end == null,
                    onTap: () async {
                      final d = await _pickDate(_end ?? _start);
                      if (d != null) setState(() => _end = d);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(L('من الساعة', 'From').of(context)),
                  PickerBox(
                    icon: Icons.schedule_rounded,
                    text: _from ?? '—',
                    placeholder: _from == null,
                    onTap: () async {
                      final t = await _pickTime(_from);
                      if (t != null) setState(() => _from = t);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(L('إلى الساعة', 'To').of(context)),
                  PickerBox(
                    icon: Icons.schedule_rounded,
                    text: _to ?? '—',
                    placeholder: _to == null,
                    onTap: () async {
                      final t = await _pickTime(_to ?? _from);
                      if (t != null) setState(() => _to = t);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FieldLabel(L('المكان', 'Place').of(context)),
        AppTextField(controller: _location),
        const SizedBox(height: 12),
        FieldLabel(L('مفتوح لـ', 'Open to').of(context)),
        _chips(
          [
            for (final a in audiences)
              (a, (audienceLabels[a] ?? L(a, a)).of(context)),
          ],
          audience,
          (v) => _audience = v,
        ),
        if (audience == 'Program') ...[
          const SizedBox(height: 10),
          FieldLabel(L('الصف', 'Grade').of(context), required: true),
          _chips(
            [for (final p in sortGrades(o.strs('programs'))) (p, p)],
            _program,
            (v) => _program = v,
          ),
        ],
        if (audience == 'Student Group') ...[
          const SizedBox(height: 10),
          FieldLabel(L('الشعبة', 'Section').of(context), required: true),
          _chips(
            [for (final g in o.objs('groups')) (g.str('id'), g.str('name'))],
            _group,
            (v) => _group = v,
          ),
        ],
        const SizedBox(height: 12),
        FieldLabel(L('المشرف', 'Supervisor').of(context)),
        _chips(
          [
            if (o.objs('supervisors').length > 1)
              ('', L('بدون مشرف', 'None').of(context)),
            for (final sv in o.objs('supervisors'))
              (sv.str('id'), sv.str('name')),
          ],
          _supervisor ??
              (o.objs('supervisors').length == 1
                  ? o.objs('supervisors').first.str('id')
                  : ''),
          (v) => _supervisor = v.isEmpty ? null : v,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(
                    L(
                      'السعة (0 = غير محدودة)',
                      'Seats (0 = no limit)',
                    ).of(context),
                  ),
                  AppTextField(controller: _capacity, number: true),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(L('الرسوم', 'Fee').of(context)),
                  AppTextField(controller: _fee, number: true),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FieldLabel(L('آخر موعد للتسجيل', 'Registration closes').of(context)),
        PickerBox(
          icon: Icons.event_busy_rounded,
          text: _deadline ?? L('بلا موعد', 'No deadline').of(context),
          placeholder: _deadline == null,
          onTap: () async {
            final d = await _pickDate(_deadline ?? _start);
            if (d != null) setState(() => _deadline = d);
          },
        ),
        const SizedBox(height: 12),
        SwitchRow(
          title: L(
            'تحتاج موافقة ولي الأمر',
            'Needs parental consent',
          ).of(context),
          subtitle: L(
            'لن يُثبَّت تسجيل الطالب حتى يوافق ولي أمره — مناسب للرحلات.',
            'A pupil is confirmed only once a parent agrees — right for trips.',
          ).of(context),
          value: _consent,
          onChanged: (v) => setState(() => _consent = v),
        ),
        const SizedBox(height: 12),
        FieldLabel(L('الوصف', 'Description').of(context)),
        AppTextField(
          controller: _description,
          lines: 5,
          hint: L('تفاصيل النشاط…', 'Details…').of(context),
        ),
      ],
    );
  }
}
