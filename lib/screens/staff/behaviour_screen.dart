import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/class_picker.dart';
import '../../widgets/bidi_text.dart';

/// فئات السلوك كما في خيارات الحقل على الخادم. السجل الواحد قد يحمل أكثر من
/// فئة (متأخر *و* بلا واجب)، فتُخزَّن مفصولة بفواصل.
const behaviourCategories = [
  'Participation',
  'Helpfulness',
  'Academic Excellence',
  'Late Arrival',
  'Disruption',
  'Uniform',
  'Homework',
  'Other',
];

List<String> _split(String? v) => (v ?? '')
    .split(',')
    .map((x) => x.trim())
    .where((x) => x.isNotEmpty)
    .toList();

String categoriesLabel(BuildContext context, String? v) =>
    _split(v).map((c) => codeLabel(context, c)).join('، ');

extension BehaviourApi on Api {
  /// السجلات مع ملخّصها: `{items: [{…, can_edit}], total, summary}`.
  Future<Map<String, dynamic>> staffBehaviour({
    String? studentGroup,
    String? recordType,
    String? search,
    String? student,
    int pageSize = 100,
  }) async {
    final filters = {
      'student_group': ?studentGroup,
      'record_type': ?recordType,
      'search': ?search,
      'student': ?student,
    };
    return asMap(
      await client.get<dynamic>('wellbeing.list_behaviour', {
        if (filters.isNotEmpty) 'filters': filters,
        'page': 1,
        'page_size': pageSize,
      }),
    );
  }

  Future<Map<String, dynamic>> saveBehaviourRecord(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('wellbeing.save_behaviour', {
      'payload': payload,
    }),
  );

  Future<void> deleteBehaviourRecord(String record) =>
      client.post<dynamic>('wellbeing.delete_behaviour', {'record': record});
}

/// سجلات السلوك للطاقم: تسجيل وتعديل وحذف، وتصفية بالشعبة والنوع والفئة.
/// المعلّم لا يعدّل ولا يحذف إلا ما سجّله هو (`can_edit` من الخادم).
class StaffBehaviourList extends StatefulWidget {
  const StaffBehaviourList({super.key});

  @override
  State<StaffBehaviourList> createState() => _StaffBehaviourListState();
}

class _StaffBehaviourListState extends State<StaffBehaviourList> {
  late final Future<List<Map<String, dynamic>>> _classes = context
      .read<Api>()
      .teacherClasses();
  late String? _group = ClassFocus.of(context);
  String? _type;
  String? _category;
  String _search = '';
  Timer? _debounce;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() => context.read<Api>().staffBehaviour(
    studentGroup: _group,
    recordType: _type,
    search: _search.trim().isEmpty ? null : _search.trim(),
  );

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _open([Map<String, dynamic>? record]) async {
    final saved = await pushPage<bool>(
      context,
      BehaviourFormScreen(record: record, studentGroup: _group),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف سجل ${r.str('student_name')}؟',
        'Delete this record for ${r.str('student_name')}?',
      ).of(context),
      body: L(
        'لا يمكن التراجع عن هذا الإجراء.',
        'This cannot be undone.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(context, () async {
      await api.deleteBehaviourRecord(r.str('id'));
      return true;
    }, success: L('تم حذف السجل', 'Record deleted').of(context));
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future.then((_) {}, onError: (_) {});
      },
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          const pad = EdgeInsets.fromLTRB(18, 0, 18, 24);
          final filters = <Widget>[
            const ReadOnlyPeriodBanner(),
            PrimaryButton(
              label: L('سجل سلوكي جديد', 'New behaviour record').of(context),
              icon: Icons.add_rounded,
              onPressed: writable ? () => _open() : null,
            ),
            const SizedBox(height: 10),
            AppTextField(
              dense: true,
              hint: L('ابحث باسم الطالب…', 'Search by pupil…').of(context),
              onChanged: (v) {
                _search = v;
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), _reload);
              },
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _classes,
              builder: (context, cs) => _Chips(
                children: [
                  ChoiceChip(
                    label: Text(L('كل الشُعب', 'All sections').of(context)),
                    selected: _group == null,
                    onSelected: (_) {
                      _group = null;
                      _reload();
                    },
                  ),
                  for (final g in cs.data ?? const <Map<String, dynamic>>[])
                    ChoiceChip(
                      label: Text(g.str('student_group_name', g.str('name'))),
                      selected: _group == g.str('name'),
                      onSelected: (_) {
                        _group = g.str('name');
                        _reload();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            _Chips(
              children: [
                for (final (code, label) in [
                  (null, L('الكل', 'All')),
                  ('Positive', L('إيجابي', 'Positive')),
                  ('Negative', L('سلبي', 'Negative')),
                ])
                  ChoiceChip(
                    label: Text(label.of(context)),
                    selected: _type == code,
                    onSelected: (_) {
                      _type = code;
                      _reload();
                    },
                  ),
                const SizedBox(width: 4),
                for (final cat in behaviourCategories)
                  FilterChip(
                    label: Text(codeLabel(context, cat)),
                    selected: _category == cat,
                    onSelected: (on) =>
                        setState(() => _category = on ? cat : null),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ];
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: pad,
              children: [...filters, const Skeleton(height: 90, radius: 17)],
            );
          }
          if (snap.hasError) {
            return ListView(
              padding: pad,
              children: [
                ...filters,
                ErrorView(
                  error: snap.error,
                  title: Strings.of(context).cannotLoadBehaviour,
                  onRetry: _reload,
                ),
              ],
            );
          }
          final data = snap.data!;
          final summary = data.obj('summary');
          final items = data
              .objs('items')
              .where(
                (r) =>
                    _category == null ||
                    _split(r.strOr('category')).contains(_category),
              )
              .toList();
          return ListView(
            padding: pad,
            children: [
              ...filters,
              StatRow(
                tiles: [
                  StatTile(
                    value: '${summary.integer('positive')}',
                    label: L('إيجابية', 'Positive').of(context),
                    tone: Tone.success,
                  ),
                  StatTile(
                    value: '${summary.integer('negative')}',
                    label: L('مخالفات', 'Negative').of(context),
                    tone: Tone.danger,
                  ),
                  StatTile(
                    value: '${summary.integer('net_points')}',
                    label: L('صافي النقاط', 'Net points').of(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                EmptyState(
                  icon: Icons.emoji_emotions_rounded,
                  title: L(
                    'لا توجد سجلات سلوكية',
                    'No behaviour records',
                  ).of(context),
                ),
              for (final r in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecordCard(
                    record: r,
                    onEdit: writable && r.flag('can_edit')
                        ? () => _open(r)
                        : null,
                    onDelete: writable && r.flag('can_edit')
                        ? () => _delete(r)
                        : null,
                  ),
                ),
              if (data.integer('total') > data.objs('items').length)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    L(
                      'تُعرض أحدث ${data.objs('items').length} من ${data.integer('total')} — ضيّق البحث للوصول إلى الأقدم.',
                      'Showing the latest ${data.objs('items').length} of ${data.integer('total')} — narrow the search for older ones.',
                    ).of(context),
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.children});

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

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record, this.onEdit, this.onDelete});

  final Map<String, dynamic> record;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final positive = record.str('type_raw') == 'Positive';
    final tone = positive ? Tone.success : Tone.danger;
    final (bg, fg) = c.tone(tone);
    final points = record.integer('points');
    final cats = categoriesLabel(context, record.strOr('category'));
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              positive ? Icons.thumb_up_rounded : Icons.thumb_down_rounded,
              size: 19,
              color: fg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.str('student_name'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    Pill('\u200E${points > 0 ? '+' : ''}$points', tone: tone),
                  ],
                ),
                if (cats.isNotEmpty)
                  Text(
                    cats,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                if (record.str('description').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    record.str('description'),
                    style: TextStyle(fontSize: 12.5, height: 1.55, color: c.fg),
                  ),
                ],
                if (record.str('action_taken').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${L('الإجراء', 'Action').of(context)}: ${record.str('action_taken')}',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  [
                    record.str('date'),
                    record.str('student_group'),
                    if (record.flag('parent_notified'))
                      L('أُبلغ ولي الأمر', 'Parent notified').of(context),
                  ].where((x) => x.isNotEmpty).join(' · ').bidi,
                  style: TextStyle(fontSize: 11, color: c.muted),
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
                    icon: Icon(Icons.edit_rounded, size: 18, color: c.muted),
                  ),
                if (onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('حذف', 'Delete').of(context),
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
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

/// سجل سلوكي جديد أو تعديله: الطالب، النوع والنقاط، الفئات، التاريخ،
/// الوصف والإجراء، وإبلاغ ولي الأمر.
class BehaviourFormScreen extends StatefulWidget {
  const BehaviourFormScreen({
    super.key,
    this.record,
    this.studentGroup,
    this.student,
    this.studentName,
  });

  final Map<String, dynamic>? record;
  final String? studentGroup;

  /// طالب محدّد مسبقاً (من ملفه).
  final String? student;
  final String? studentName;

  @override
  State<BehaviourFormScreen> createState() => _BehaviourFormScreenState();
}

class _BehaviourFormScreenState extends State<BehaviourFormScreen> {
  late final _r = widget.record;
  late final Future<List<Map<String, dynamic>>> _classes = context
      .read<Api>()
      .teacherClasses();
  late String? _group = _r?.strOr('student_group') ?? widget.studentGroup;
  Future<Map<String, dynamic>>? _roster;
  late String? _student = _r?.strOr('student') ?? widget.student;
  late String? _studentName = _r?.strOr('student_name') ?? widget.studentName;
  late bool _positive =
      (_r?.str('type_raw', 'Positive') ?? 'Positive') == 'Positive';
  late int _points = (_r?.integer('points', 1) ?? 1).abs().clamp(1, 100);
  late final Set<String> _cats = _split(_r?.strOr('category')).toSet();
  late String _date = _r?.strOr('date') ?? isoDate(DateTime.now());
  late final _description = TextEditingController(
    text: _r?.str('description') ?? '',
  );
  late final _action = TextEditingController(
    text: _r?.str('action_taken') ?? '',
  );
  late bool _notify = _r?.flag('parent_notified') ?? false;
  bool _saving = false;

  bool get _editing => _r != null;

  @override
  void initState() {
    super.initState();
    if (_group != null && _student == null) _loadRoster();
  }

  @override
  void dispose() {
    _description.dispose();
    _action.dispose();
    super.dispose();
  }

  void _loadRoster() {
    _roster = context.read<Api>().attendanceSheet(
      _group!,
      isoDate(DateTime.now()),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (d != null && mounted) setState(() => _date = isoDate(d));
  }

  Future<void> _save() async {
    if (_student == null) {
      showAppToast(context, L('اختر الطالب', 'Pick the pupil').of(context));
      return;
    }
    final payload = {
      if (_editing) 'id': _r!.str('id'),
      'student': _student,
      'record_type': _positive ? 'Positive' : 'Negative',
      // الخادم يضبط الإشارة بحسب النوع؛ تُرسل موجبة كما يفعل الويب.
      'points': _points,
      'category': [
        for (final c in behaviourCategories)
          if (_cats.contains(c)) c,
      ].join(','),
      'record_date': _date,
      'student_group': ?_group,
      'description': _description.text.trim(),
      'action_taken': _action.text.trim(),
      'parent_notified': _notify ? 1 : 0,
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveBehaviourRecord(payload),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: _editing
          ? L('تعديل السجل السلوكي', 'Edit behaviour record').of(context)
          : L('سجل سلوكي جديد', 'New behaviour record').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          FieldLabel(L('الطالب', 'Pupil').of(context), required: true),
          if (_editing || widget.student != null)
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Text(
                _studentName ?? _student ?? '',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            )
          else ...[
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _classes,
              builder: (context, cs) => Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in cs.data ?? const <Map<String, dynamic>>[])
                    ChoiceChip(
                      label: Text(g.str('student_group_name', g.str('name'))),
                      selected: _group == g.str('name'),
                      onSelected: (_) => setState(() {
                        _group = g.str('name');
                        _student = null;
                        _loadRoster();
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_roster == null)
              Text(
                L(
                  'اختر الشعبة لتظهر أسماء طلابها.',
                  'Pick a section to see its pupils.',
                ).of(context),
                style: TextStyle(fontSize: 12.5, color: c.muted),
              )
            else
              FutureBuilder<Map<String, dynamic>>(
                future: _roster,
                builder: (context, rs) {
                  if (rs.connectionState == ConnectionState.waiting) {
                    return const Skeleton(height: 48, radius: 12);
                  }
                  final pupils = rs.data?.objs('students') ?? const [];
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in pupils)
                        ChoiceChip(
                          label: Text(p.str('student_name', p.str('student'))),
                          selected: _student == p.str('student'),
                          onSelected: (_) => setState(() {
                            _student = p.str('student');
                            _studentName = p.str('student_name');
                          }),
                        ),
                    ],
                  );
                },
              ),
          ],
          FieldLabel(L('النوع', 'Type').of(context)),
          Row(
            children: [
              for (final (pos, label, icon, tone) in [
                (
                  true,
                  L('إيجابي', 'Positive'),
                  Icons.thumb_up_rounded,
                  Tone.success,
                ),
                (
                  false,
                  L('سلبي', 'Negative'),
                  Icons.thumb_down_rounded,
                  Tone.danger,
                ),
              ]) ...[
                if (!pos) const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _positive = pos),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _positive == pos ? c.tone(tone).$1 : c.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _positive == pos ? c.tone(tone).$2 : c.border,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 18, color: c.tone(tone).$2),
                          const SizedBox(width: 6),
                          Text(
                            label.of(context),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _positive == pos ? c.tone(tone).$2 : c.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          FieldLabel(L('النقاط', 'Points').of(context)),
          Wrap(
            spacing: 6,
            children: [
              for (final p in const [1, 2, 3, 5, 10])
                ChoiceChip(
                  label: Text('$p'),
                  selected: _points == p,
                  onSelected: (_) => setState(() => _points = p),
                ),
            ],
          ),
          FieldLabel(
            L(
              'التصنيف (يمكن اختيار أكثر من واحد)',
              'Category (pick any that apply)',
            ).of(context),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final cat in behaviourCategories)
                FilterChip(
                  label: Text(codeLabel(context, cat)),
                  selected: _cats.contains(cat),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _cats.add(cat);
                    } else {
                      _cats.remove(cat);
                    }
                  }),
                ),
            ],
          ),
          FieldLabel(L('التاريخ', 'Date').of(context)),
          PickerBox(
            icon: Icons.event_rounded,
            text: weekdayDate(context, _date),
            onTap: _pickDate,
          ),
          FieldLabel(L('الوصف', 'Description').of(context)),
          AppTextField(controller: _description, lines: 3),
          FieldLabel(L('الإجراء المتخذ', 'Action taken').of(context)),
          AppTextField(controller: _action, lines: 2),
          const SizedBox(height: 8),
          SwitchRow(
            title: L('أُبلغ ولي الأمر', 'Parent notified').of(context),
            value: _notify,
            onChanged: (v) => setState(() => _notify = v),
          ),
        ],
      ),
    );
  }
}
