import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/staff_api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// نماذج التقييم للطاقم — نظير «نماذج المهارات والتقارير» في الويب.
///
/// نماذج تعرّفها المدرسة بنفسها (سلوك، مهارات، روضة، تقرير تقدّم…) ثم تُملأ
/// لشعبة كاملة أو لطالب واحد. على الهاتف تُملأ الشعبة بنداً بنداً: بند واحد
/// أمام كل الطلاب، وهو المسار الشائع (أغلب الصف يأخذ الجواب نفسه).
class StaffEvaluationsScreen extends StatefulWidget {
  const StaffEvaluationsScreen({super.key});

  @override
  State<StaffEvaluationsScreen> createState() => _StaffEvaluationsScreenState();
}

class _StaffEvaluationsScreenState extends State<StaffEvaluationsScreen> {
  int _tab = 0;
  int _version = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tabs = [
      L('تعبئة التقييم', 'Fill in'),
      L('إدارة النماذج', 'Manage forms'),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primarySoft : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: i == _tab ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        tabs[i].of(context),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == _tab ? c.primary : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [
              _FillTab(key: ValueKey('fill$_version')),
              _FormsTab(
                key: ValueKey('forms$_version'),
                onChanged: () => setState(() => _version++),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- مشتركات

/// آليات تُجاب بخيارات مقياس (لا برقم ولا بنص).
const _optionTypes = {'مقياس', 'نعم/لا'};

bool _isScale(Map<String, dynamic> form) =>
    _optionTypes.contains(form.str('scale_type'));

Tone _tone(String? name) => switch (name) {
  'success' => Tone.success,
  'warning' => Tone.warm,
  'danger' => Tone.danger,
  'info' => Tone.info,
  'primary' => Tone.primary,
  _ => Tone.muted,
};

const _scaleTypeLabels = {
  'مقياس': L('مقياس', 'Scale'),
  'علامة رقمية': L('علامة رقمية', 'Numeric mark'),
  'نعم/لا': L('نعم/لا', 'Yes/No'),
  'نص': L('نص', 'Text'),
};

String _scaleTypeLabel(BuildContext context, String t) =>
    _scaleTypeLabels[t]?.of(context) ?? t;

String _formTypeLabel(BuildContext context, String t) =>
    evaluationFormTypes[t]?.of(context) ?? t;

/// قيمة إجابة واحدة: درجتها بحسب نوع النموذج (كما يحسبها الخادم).
double _scoreOf(Map<String, dynamic> form, Map<String, dynamic> c, String v) {
  if (v.isEmpty) return 0;
  if (_isScale(form)) {
    return form
            .objs('scale')
            .where((o) => o.str('label') == v)
            .firstOrNull
            ?.dbl('score') ??
        0;
  }
  if (form.str('scale_type') == 'علامة رقمية') {
    final n = parseNumber(v) ?? 0;
    final max = c.dbl('max_score');
    return max > 0 && n > max ? max : n;
  }
  return 0;
}

/// الإجابة كما تُرسل: العلامة الرقمية بأرقام لاتينية (قد تُكتب ٥ أو 5).
String _wire(Map<String, dynamic> form, String v) {
  final t = v.trim();
  if (form.str('scale_type') != 'علامة رقمية' || t.isEmpty) return t;
  final n = parseNumber(t);
  return n == null ? t : fmtNum(n);
}

/// الإجابة على بند: خيارات المقياس رقائق، والعلامة رقم، والنص نص.
class EvaluationAnswer extends StatelessWidget {
  const EvaluationAnswer({
    super.key,
    required this.form,
    required this.criterion,
    required this.value,
    required this.onChanged,
    this.controller,
  });

  final Map<String, dynamic> form;
  final Map<String, dynamic> criterion;
  final String value;
  final ValueChanged<String> onChanged;

  /// لحقلي الرقم والنص: يبقى المؤشر في مكانه عند إعادة البناء.
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (_isScale(form)) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in form.objs('scale'))
            ChoiceChip(
              showCheckmark: false,
              label: Text(o.str('label')),
              selected: value == o.str('label'),
              selectedColor: c.tone(_tone(o.strOr('tone'))).$1,
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: value == o.str('label')
                    ? c.tone(_tone(o.strOr('tone'))).$2
                    : c.fg,
              ),
              // الضغط على المختار يمسحه.
              onSelected: (_) =>
                  onChanged(value == o.str('label') ? '' : o.str('label')),
            ),
        ],
      );
    }
    final numeric = form.str('scale_type') == 'علامة رقمية';
    final max = criterion.dbl('max_score');
    String? error;
    if (numeric && value.isNotEmpty) {
      final n = parseNumber(value);
      if (n == null || n < 0) {
        error = L('رقم غير صالح', 'Not a number').of(context);
      } else if (max > 0 && n > max) {
        error = L('أكبر من ${fmtNum(max)}', 'Over ${fmtNum(max)}').of(context);
      }
    }
    return AppTextField(
      controller: controller,
      initialValue: controller == null ? value : null,
      number: numeric,
      dense: true,
      suffix: numeric && max > 0 ? '/ ${fmtNum(max)}' : null,
      errorText: error,
      lines: numeric ? 1 : 2,
      hint: numeric ? null : L('اكتب الملاحظة…', 'Write…').of(context),
      onChanged: onChanged,
    );
  }
}

// ------------------------------------------------------------ تعبئة الشعبة

class _FillTab extends StatefulWidget {
  const _FillTab({super.key});

  @override
  State<_FillTab> createState() => _FillTabState();
}

class _FillTabState extends State<_FillTab> {
  late final Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _meta =
      _loadMeta();
  String? _form;
  String? _group;
  Future<Map<String, dynamic>>? _grid;
  int _criterion = 0;
  final Map<String, Map<String, String>> _draft = {};
  final Map<String, TextEditingController> _fields = {};
  bool _saving = false;

  Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _loadMeta() async {
    final api = context.read<Api>();
    final forms = api.evaluationForms();
    final classes = api.teacherClasses();
    return (await forms, await classes);
  }

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _loadGrid() {
    _draft.clear();
    for (final f in _fields.values) {
      f.dispose();
    }
    _fields.clear();
    _criterion = 0;
    _grid = (_form != null && _group != null)
        ? context.read<Api>().evaluationGrid(_form!, _group!)
        : null;
  }

  String _valueAt(Map<String, dynamic> grid, String student, String key) =>
      _draft[student]?[key] ??
      grid.obj('answers').obj(student).obj(key).str('value');

  void _set(String student, String key, String value) {
    setState(() => (_draft[student] ??= {})[key] = value);
  }

  TextEditingController _field(
    Map<String, dynamic> grid,
    String student,
    String key,
  ) => _fields.putIfAbsent(
    '$student|$key',
    () => TextEditingController(text: _valueAt(grid, student, key)),
  );

  Future<void> _fillColumn(
    Map<String, dynamic> grid,
    Map<String, dynamic> form,
    String key,
  ) async {
    var onlyEmpty = true;
    final picked = await showAppSheet<String>(
      context,
      child: StatefulBuilder(
        builder: (context, setSheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: L('تعبئة البند للجميع', 'Fill for everyone').of(context),
            ),
            SwitchRow(
              title: L('الخانات الفارغة فقط', 'Empty answers only').of(context),
              value: onlyEmpty,
              onChanged: (v) => setSheet(() => onlyEmpty = v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in form.objs('scale'))
                  ActionChip(
                    label: Text(o.str('label')),
                    onPressed: () => Navigator.of(context).pop(o.str('label')),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      for (final s in grid.objs('students')) {
        final id = s.str('id');
        if (onlyEmpty && _valueAt(grid, id, key).isNotEmpty) continue;
        (_draft[id] ??= {})[key] = picked;
      }
    });
  }

  bool _invalid(Map<String, dynamic> form) {
    if (form.str('scale_type') != 'علامة رقمية') return false;
    final criteria = {for (final c in form.objs('criteria')) c.str('key'): c};
    for (final row in _draft.values) {
      for (final e in row.entries) {
        if (e.value.isEmpty) continue;
        final n = parseNumber(e.value);
        final max = criteria[e.key]?.dbl('max_score') ?? 0;
        if (n == null || n < 0 || (max > 0 && n > max)) return true;
      }
    }
    return false;
  }

  Future<void> _save(Map<String, dynamic> grid) async {
    final form = grid.obj('form');
    if (_invalid(form)) {
      showAppToast(
        context,
        L(
          'صحّح العلامات المعلَّمة بالأحمر قبل الحفظ.',
          'Fix the marks flagged in red first.',
        ).of(context),
      );
      return;
    }
    final criteria = form.objs('criteria');
    final rows = <String, dynamic>{
      for (final student in _draft.keys)
        student: {
          // كل إجابات الطالب، لا المتغيّر فقط: الخادم يستبدل المجموعة كاملة.
          'values': {
            for (final c in criteria)
              if (_valueAt(grid, student, c.str('key')).isNotEmpty)
                c.str('key'): {
                  'value': _wire(form, _valueAt(grid, student, c.str('key'))),
                },
          },
        },
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveEvaluationGrid({
        'form': _form,
        'student_group': _group,
        'rows': rows,
      }),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) _loadGrid();
    });
  }

  Future<void> _publish(Map<String, dynamic> grid, bool show) async {
    final entries = [
      for (final s in grid.objs('students'))
        if (s.strOr('entry') != null) s.str('entry'),
    ];
    if (entries.isEmpty) {
      showAppToast(
        context,
        L('لا توجد تقييمات محفوظة بعد', 'Nothing saved yet').of(context),
      );
      return;
    }
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.publishEvaluations(entries, show),
    );
    if (res != null && mounted) setState(_loadGrid);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Map<String, dynamic>, List<Map<String, dynamic>>)>(
      future: _meta,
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
        final (meta, classes) = snap.data!;
        final forms = meta.objs('forms').where((f) => f.flag('is_active'));
        return FutureBuilder<Map<String, dynamic>>(
          future: _grid,
          builder: (context, g) {
            final grid = g.data;
            final list = ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
              children: [
                const ReadOnlyPeriodBanner(),
                FieldLabel(L('النموذج', 'Form').of(context)),
                if (forms.isEmpty)
                  Text(
                    L(
                      'لا نماذج بعد — أنشئ نموذجاً من «إدارة النماذج».',
                      'No forms yet — create one under “Manage forms”.',
                    ).of(context),
                    style: TextStyle(fontSize: 12.5, color: context.c.muted),
                  ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in forms)
                      ChoiceChip(
                        label: Text(f.str('title')),
                        selected: _form == f.str('id'),
                        onSelected: (_) => setState(() {
                          _form = f.str('id');
                          _loadGrid();
                        }),
                      ),
                  ],
                ),
                FieldLabel(L('الشعبة', 'Section').of(context)),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cl in classes)
                      ChoiceChip(
                        label: Text(
                          cl.str('student_group_name', cl.str('name')),
                        ),
                        selected: _group == cl.str('name'),
                        onSelected: (_) => setState(() {
                          _group = cl.str('name');
                          _loadGrid();
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_grid == null)
                  EmptyState(
                    icon: Icons.fact_check_outlined,
                    title: L(
                      'اختر نموذجاً وشعبة',
                      'Pick a form and a section',
                    ).of(context),
                    subtitle: L(
                      'ستظهر البنود بنداً بنداً أمام طلاب الشعبة.',
                      'Each line appears in turn against the whole class.',
                    ).of(context),
                  )
                else if (g.connectionState == ConnectionState.waiting)
                  const Skeleton(height: 200, radius: 18)
                else if (g.hasError)
                  ErrorView(
                    error: g.error,
                    title: L(
                      'تعذّر تحميل التقييم',
                      'Could not load',
                    ).of(context),
                    onRetry: () => setState(_loadGrid),
                  )
                else
                  ..._sheet(grid!),
              ],
            );
            final pending = _draft.length;
            return Column(
              children: [
                Expanded(child: list),
                if (grid != null && grid.objs('students').isNotEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                      child: PrimaryButton(
                        label: pending == 0
                            ? L('لا تغييرات', 'No changes').of(context)
                            : L(
                                'حفظ تقييم $pending طالباً',
                                'Save $pending pupil(s)',
                              ).of(context),
                        icon: Icons.check_rounded,
                        loading: _saving,
                        onPressed:
                            pending == 0 ||
                                _saving ||
                                !context.watch<AppState>().periodWritable
                            ? null
                            : () => _save(grid),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _sheet(Map<String, dynamic> grid) {
    final c = context.c;
    final form = grid.obj('form');
    final criteria = form.objs('criteria');
    final students = grid.objs('students');
    if (students.isEmpty) {
      return [
        EmptyState(
          icon: Icons.groups_rounded,
          title: L(
            'لا يوجد طلاب في هذه الشعبة',
            'No pupils in this section',
          ).of(context),
        ),
      ];
    }
    if (criteria.isEmpty) return const [];
    final i = _criterion.clamp(0, criteria.length - 1);
    final crit = criteria[i];
    final key = crit.str('key');
    int filledOf(String k) =>
        students.where((s) => _valueAt(grid, s.str('id'), k).isNotEmpty).length;
    final filled = criteria.fold<int>(0, (n, k) => n + filledOf(k.str('key')));
    final published = students.where((s) => s.flag('is_published')).length;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              '${form.str('title')} · ${_scaleTypeLabel(context, form.str('scale_type'))}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
          ),
          Pill(
            '$filled/${students.length * criteria.length}',
            tone: filled == students.length * criteria.length
                ? Tone.success
                : Tone.info,
          ),
        ],
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          ActionChip(
            avatar: const Icon(Icons.visibility_rounded, size: 16),
            label: Text(L('إظهار للأهالي', 'Show to families').of(context)),
            onPressed: () => _publish(grid, true),
          ),
          ActionChip(
            avatar: const Icon(Icons.visibility_off_rounded, size: 16),
            label: Text(L('إخفاء', 'Hide').of(context)),
            onPressed: () => _publish(grid, false),
          ),
          if (published > 0)
            Pill(
              L(
                '$published ظاهر للأهل',
                '$published visible to families',
              ).of(context),
              tone: Tone.success,
            ),
        ],
      ),
      SectionLabel(
        L(
          'البند ${i + 1} من ${criteria.length}',
          'Line ${i + 1} of ${criteria.length}',
        ).of(context),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: L('البند السابق', 'Previous line').of(context),
              onPressed: i == 0
                  ? null
                  : () => setState(() => _criterion = i - 1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              tooltip: L('البند التالي', 'Next line').of(context),
              onPressed: i == criteria.length - 1
                  ? null
                  : () => setState(() => _criterion = i + 1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (j, k) in criteria.indexed) ...[
              if (j > 0) const SizedBox(width: 6),
              ChoiceChip(
                showCheckmark: false,
                // علامة خضراء حين يُجاب البند لكل الطلاب.
                avatar: filledOf(k.str('key')) == students.length
                    ? Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: c.success,
                      )
                    : null,
                label: Text('${j + 1}'),
                tooltip: k.str('item'),
                selected: j == i,
                onSelected: (_) => setState(() => _criterion = j),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(12),
        color: c.primarySoft,
        borderColor: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (crit.str('category').isNotEmpty)
              Text(
                crit.str('category'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: c.primary,
                ),
              ),
            Text(
              crit.str('item'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
            if (crit.str('help_text').isNotEmpty)
              Text(
                crit.str('help_text'),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
          ],
        ),
      ),
      if (_isScale(form))
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => _fillColumn(grid, form, key),
            icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
            label: Text(L('تعبئة للجميع…', 'Fill for everyone…').of(context)),
          ),
        ),
      const SizedBox(height: 4),
      for (final s in students)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.all(12),
            borderColor: _draft.containsKey(s.str('id'))
                ? c.warm.withValues(alpha: .6)
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.str('name', s.str('id')),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    if (_draft.containsKey(s.str('id')))
                      Pill(
                        L('غير محفوظ', 'Not saved').of(context),
                        tone: Tone.warm,
                      )
                    else if (s.flag('is_published'))
                      Pill(
                        L('ظاهر للأهل', 'Visible').of(context),
                        tone: Tone.success,
                      ),
                    const SizedBox(width: 6),
                    Pill(
                      '${fmtNum(criteria.fold<double>(0, (n, k) => n + _scoreOf(form, k, _valueAt(grid, s.str('id'), k.str('key')))))}/${fmtNum(form.dblOr('max_total'))}',
                      tone: Tone.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                EvaluationAnswer(
                  key: ValueKey('${s.str('id')}|$key'),
                  form: form,
                  criterion: crit,
                  value: _valueAt(grid, s.str('id'), key),
                  controller: _isScale(form)
                      ? null
                      : _field(grid, s.str('id'), key),
                  onChanged: (v) => _set(s.str('id'), key, v),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

// ------------------------------------------------------------ إدارة النماذج

class _FormsTab extends StatefulWidget {
  const _FormsTab({super.key, required this.onChanged});

  final VoidCallback onChanged;

  @override
  State<_FormsTab> createState() => _FormsTabState();
}

class _FormsTabState extends State<_FormsTab> {
  String? _type;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().evaluationForms(formType: _type);

  Future<void> _open([String? id]) async {
    final saved = await pushPage<bool>(
      context,
      EvaluationFormBuilderScreen(formId: id),
    );
    if (saved == true && mounted) widget.onChanged();
  }

  Future<void> _delete(Map<String, dynamic> f) async {
    final used = f.integer('entry_count');
    final ok = await confirmAction(
      context,
      title: L(
        'حذف النموذج «${f.str('title')}»؟',
        'Delete “${f.str('title')}”?',
      ).of(context),
      body: used > 0
          ? L(
              'النموذج مستخدم في $used تقييماً، لذلك سيتم تعطيله بدل حذفه حتى تبقى التقييمات السابقة مقروءة.',
              'It was used in $used assessment(s), so it is switched off instead, keeping them readable.',
            ).of(context)
          : L(
              'لم يُستخدم بعد، وسيُحذف نهائياً.',
              'It has not been used and will be deleted.',
            ).of(context),
      confirm: used > 0
          ? L('تعطيل', 'Switch off').of(context)
          : L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.deleteEvaluationForm(f.str('id')),
    );
    if (res != null && mounted) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        const pad = EdgeInsets.fromLTRB(18, 0, 18, 24);
        final header = PrimaryButton(
          label: L('نموذج جديد', 'New form').of(context),
          icon: Icons.add_rounded,
          onPressed: writable ? () => _open() : null,
        );
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: pad,
            children: [
              header,
              const SizedBox(height: 12),
              const Skeleton(height: 90, radius: 18),
            ],
          );
        }
        if (snap.hasError) {
          return ListView(
            padding: pad,
            children: [
              header,
              ErrorView(
                error: snap.error,
                title: L(
                  'تعذّر تحميل النماذج',
                  'Could not load forms',
                ).of(context),
                onRetry: () => setState(() {
                  _future = _load();
                }),
              ),
            ],
          );
        }
        final data = snap.data!;
        final forms = data.objs('forms');
        return ListView(
          padding: pad,
          children: [
            header,
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(L('كل الأنواع', 'All types').of(context)),
                    selected: _type == null,
                    onSelected: (_) => setState(() {
                      _type = null;
                      _future = _load();
                    }),
                  ),
                  for (final t in data.strs('form_types')) ...[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(_formTypeLabel(context, t)),
                      selected: _type == t,
                      onSelected: (_) => setState(() {
                        _type = t;
                        _future = _load();
                      }),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (forms.isEmpty)
              EmptyState(
                icon: Icons.layers_rounded,
                title: L('لا توجد نماذج بعد', 'No forms yet').of(context),
                subtitle: L(
                  'أنشئ نموذجاً وحدّد بنوده ومقياسه، ثم استخدمه لتقييم طالب أو شعبة كاملة.',
                  'Create a form with its lines and scale, then use it for a pupil or a class.',
                ).of(context),
              ),
            for (final f in forms)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.str('title'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Pill(
                                  _formTypeLabel(context, f.str('form_type')),
                                  tone: Tone.primary,
                                ),
                                Pill(
                                  _scaleTypeLabel(context, f.str('scale_type')),
                                  tone: Tone.muted,
                                ),
                                if (!f.flag('is_active'))
                                  Pill(
                                    L('معطّل', 'Off').of(context),
                                    tone: Tone.danger,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              L(
                                '${f.integer('criteria_count')} بنداً · استُخدم في ${f.integer('entry_count')} تقييماً',
                                '${f.integer('criteria_count')} lines · used ${f.integer('entry_count')} times',
                              ).of(context),
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      if (f.flag('can_edit') && writable) ...[
                        IconButton(
                          tooltip: L('تعديل', 'Edit').of(context),
                          onPressed: () => _open(f.str('id')),
                          icon: Icon(
                            Icons.edit_rounded,
                            color: c.muted,
                            size: 19,
                          ),
                        ),
                        IconButton(
                          tooltip: L('حذف', 'Delete').of(context),
                          onPressed: () => _delete(f),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: c.danger,
                            size: 19,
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
    );
  }
}

// -------------------------------------------------------------- بناء نموذج

class _Option {
  _Option(String label, double score, this.tone)
    : label = TextEditingController(text: label),
      score = TextEditingController(text: fmtNum(score));
  final TextEditingController label;
  final TextEditingController score;
  String tone;
  void dispose() {
    label.dispose();
    score.dispose();
  }
}

class _Line {
  _Line(String category, String item, double max)
    : category = TextEditingController(text: category),
      item = TextEditingController(text: item),
      max = TextEditingController(text: max == 0 ? '' : fmtNum(max));
  final TextEditingController category;
  final TextEditingController item;
  final TextEditingController max;
  void dispose() {
    category.dispose();
    item.dispose();
    max.dispose();
  }
}

/// بناء نموذج: بنوده ومجالاتها، والكلمات التي يُجاب بها.
class EvaluationFormBuilderScreen extends StatefulWidget {
  const EvaluationFormBuilderScreen({super.key, this.formId});

  final String? formId;

  @override
  State<EvaluationFormBuilderScreen> createState() =>
      _EvaluationFormBuilderScreenState();
}

class _EvaluationFormBuilderScreenState
    extends State<EvaluationFormBuilderScreen> {
  late final Future<void> _future = _load();
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _type = 'سلوك';
  String _scaleType = 'مقياس';
  List<String> _types = const [];
  List<String> _scaleTypes = const [];
  Map<String, dynamic> _presets = const {};
  final List<_Option> _scale = [];
  final List<_Line> _lines = [];
  bool _saving = false;

  Future<void> _load() async {
    final api = context.read<Api>();
    final meta = await api.evaluationForms();
    _types = meta.strs('form_types');
    _scaleTypes = meta.strs('scale_types');
    _presets = meta.obj('presets');
    if (widget.formId != null) {
      final f = await api.evaluationForm(widget.formId!);
      _title.text = f.str('title');
      _description.text = f.str('description');
      _type = f.str('form_type', 'سلوك');
      _scaleType = f.str('scale_type', 'مقياس');
      for (final o in f.objs('scale')) {
        _scale.add(
          _Option(o.str('label'), o.dbl('score'), o.str('tone', 'muted')),
        );
      }
      for (final c in f.objs('criteria')) {
        _lines.add(_Line(c.str('category'), c.str('item'), c.dbl('max_score')));
      }
    } else {
      // نموذج جديد يبدأ بمقياس جاهز: أول ما يراه المعلّم نموذج يعمل.
      _applyPreset('مقياس');
      _lines.add(_Line('', '', 0));
    }
    if (mounted) setState(() {});
  }

  void _applyPreset(String key) {
    for (final o in _scale) {
      o.dispose();
    }
    _scale
      ..clear()
      ..addAll([
        for (final p in asMaps(_presets[key]))
          _Option(p.str('label'), p.dbl('score'), p.str('tone', 'muted')),
      ]);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    for (final o in _scale) {
      o.dispose();
    }
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  bool get _needsScale => _optionTypes.contains(_scaleType);

  Future<void> _save() async {
    final lines = _lines.where((l) => l.item.text.trim().isNotEmpty).toList();
    final options = _scale
        .where((o) => o.label.text.trim().isNotEmpty)
        .toList();
    String? problem;
    if (_title.text.trim().isEmpty) {
      problem = L('اسم النموذج مطلوب.', 'The form needs a name.').of(context);
    } else if (lines.isEmpty) {
      problem = L(
        'أضف بنداً واحداً على الأقل.',
        'Add at least one line.',
      ).of(context);
    } else if (_needsScale && options.isEmpty) {
      problem = L('حدّد خيارات المقياس.', 'Set the scale options.').of(context);
    }
    if (problem != null) {
      showAppToast(context, problem);
      return;
    }
    final payload = {
      if (widget.formId != null) 'form': widget.formId,
      'title': _title.text.trim(),
      'form_type': _type,
      'scale_type': _scaleType,
      'description': _description.text.trim(),
      'criteria': [
        for (final (i, l) in lines.indexed)
          {
            'category': l.category.text.trim(),
            'item': l.item.text.trim(),
            'max_score': _scaleType == 'علامة رقمية'
                ? (parseNumber(l.max.text) ?? 0)
                : 0,
            'sort_order': i,
          },
      ],
      'scale': _needsScale
          ? [
              for (final (i, o) in options.indexed)
                {
                  'label': o.label.text.trim(),
                  'score': parseNumber(o.score.text) ?? 0,
                  'tone': o.tone,
                  'sort_order': i,
                },
            ]
          : <Map<String, dynamic>>[],
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(context, () => api.saveEvaluationForm(payload));
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.formId == null
          ? L('نموذج تقييم جديد', 'New assessment form').of(context)
          : L('تعديل النموذج', 'Edit form').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ النموذج', 'Save form').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: FutureBuilder<void>(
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
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              FieldLabel(
                L('اسم النموذج', 'Form name').of(context),
                required: true,
              ),
              AppTextField(
                controller: _title,
                hint: L(
                  'مثال: تقييم سلوك الطالب في الصف',
                  'e.g. Classroom behaviour',
                ).of(context),
              ),
              FieldLabel(L('النوع', 'Type').of(context)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in _types)
                    ChoiceChip(
                      label: Text(_formTypeLabel(context, t)),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              FieldLabel(L('آلية التقييم', 'Answered with').of(context)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in _scaleTypes)
                    ChoiceChip(
                      label: Text(_scaleTypeLabel(context, t)),
                      selected: _scaleType == t,
                      onSelected: (_) => setState(() {
                        _scaleType = t;
                        if (t == 'نعم/لا' && _presets['نعم/لا'] != null) {
                          _applyPreset('نعم/لا');
                        } else if (t == 'مقياس' && _scale.isEmpty) {
                          _applyPreset('مقياس');
                        }
                      }),
                    ),
                ],
              ),
              FieldLabel(L('وصف مختصر', 'Short description').of(context)),
              AppTextField(controller: _description),
              if (_needsScale) ...[
                SectionLabel(L('خيارات المقياس', 'Scale options').of(context)),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final k in _presets.keys)
                      ActionChip(
                        avatar: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                        ),
                        label: Text(k),
                        onPressed: () => setState(() => _applyPreset(k)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final (i, o) in _scale.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: c.tone(_tone(o.tone)).$2,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: AppTextField(
                            controller: o.label,
                            dense: true,
                            hint: L('دائماً', 'Always').of(context),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: AppTextField(
                            controller: o.score,
                            dense: true,
                            number: true,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        IconButton(
                          tooltip: L('حذف الخيار', 'Remove option').of(context),
                          onPressed: () => setState(() {
                            _scale.removeAt(i).dispose();
                          }),
                          icon: Icon(
                            Icons.close_rounded,
                            color: c.danger,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _scale.add(_Option('', 0, 'muted'))),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(L('خيار', 'Option').of(context)),
                ),
                Text(
                  L(
                    'القيمة تُستخدم لحساب المجموع، فيمكن بناء نموذج من كلمات ويبقى قابلاً للجمع.',
                    'The value counts towards the total, so a form of words still adds up.',
                  ).of(context),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
              SectionLabel(
                '${L('البنود', 'Lines').of(context)} (${_lines.length})',
              ),
              for (final (i, l) in _lines.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            children: [
                              AppTextField(
                                controller: l.category,
                                dense: true,
                                hint: L(
                                  'المجال (اختياري)',
                                  'Domain (optional)',
                                ).of(context),
                              ),
                              const SizedBox(height: 6),
                              AppTextField(
                                controller: l.item,
                                dense: true,
                                lines: 2,
                                hint: L(
                                  'نص البند — مثال: يستمع لزملائه دون مقاطعة',
                                  'e.g. Listens without interrupting',
                                ).of(context),
                              ),
                              if (_scaleType == 'علامة رقمية') ...[
                                const SizedBox(height: 6),
                                AppTextField(
                                  controller: l.max,
                                  dense: true,
                                  number: true,
                                  hint: L(
                                    'العلامة العظمى للبند',
                                    'Maximum for this line',
                                  ).of(context),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: L('أعلى', 'Up').of(context),
                              onPressed: i == 0
                                  ? null
                                  : () => setState(() {
                                      _lines.insert(i - 1, _lines.removeAt(i));
                                    }),
                              icon: const Icon(
                                Icons.arrow_upward_rounded,
                                size: 18,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: L('أسفل', 'Down').of(context),
                              onPressed: i == _lines.length - 1
                                  ? null
                                  : () => setState(() {
                                      _lines.insert(i + 1, _lines.removeAt(i));
                                    }),
                              icon: const Icon(
                                Icons.arrow_downward_rounded,
                                size: 18,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: L(
                                'حذف البند',
                                'Remove line',
                              ).of(context),
                              onPressed: () => setState(() {
                                _lines.removeAt(i).dispose();
                              }),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: c.danger,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: () => setState(() {
                  // يرث مجال البند السابق: البنود تُكتب مجالاً مجالاً.
                  _lines.add(
                    _Line(
                      _lines.isEmpty ? '' : _lines.last.category.text,
                      '',
                      0,
                    ),
                  );
                }),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(L('بند', 'Line').of(context)),
              ),
              Text(
                L(
                  'البنود التي تحمل نفس المجال تُعرض تحت عنوان واحد.',
                  'Lines with the same domain are shown under one heading.',
                ).of(context),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------- تقييم طالب واحد

/// تقييم طالب بعينه من ملفه — حدث شيء اليوم مع هذا الطفل والمعلّم ينظر إليه.
/// النموذج الذي مُلئ له سابقاً يُفتح على ما سُجّل، فالحفظ تعديل لا بداية.
class StudentEvaluationScreen extends StatefulWidget {
  const StudentEvaluationScreen({
    super.key,
    required this.student,
    this.name,
    this.studentGroup,
  });

  final String student;
  final String? name;
  final String? studentGroup;

  @override
  State<StudentEvaluationScreen> createState() =>
      _StudentEvaluationScreenState();
}

class _StudentEvaluationScreenState extends State<StudentEvaluationScreen> {
  late final Future<(Map<String, dynamic>, Map<String, dynamic>)> _meta =
      _loadMeta();
  String? _formId;
  Future<Map<String, dynamic>>? _form;
  final Map<String, String> _values = {};
  final Map<String, TextEditingController> _fields = {};
  final _notes = TextEditingController();
  bool _published = false;
  bool _saving = false;

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _loadMeta() async {
    final api = context.read<Api>();
    final forms = api.evaluationForms(studentGroup: widget.studentGroup);
    final history = api.studentEvaluationsRaw(widget.student);
    return (await forms, await history);
  }

  @override
  void dispose() {
    _notes.dispose();
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _pick(String id, Map<String, dynamic> history) {
    setState(() {
      _formId = id;
      _values.clear();
      for (final f in _fields.values) {
        f.dispose();
      }
      _fields.clear();
      _form = context.read<Api>().evaluationForm(id).then((form) {
        // ما سُجّل سابقاً لهذا النموذج: الإجابات مربوطة بنص البند.
        final prior = history
            .objs('entries')
            .where((e) => e.str('form') == id)
            .firstOrNull;
        if (prior != null) {
          final byItem = {
            for (final c in form.objs('criteria')) c.str('item'): c.str('key'),
          };
          for (final a in prior.objs('answers')) {
            final key = byItem[a.str('item')];
            if (key != null) _values[key] = a.str('value');
          }
          _notes.text = prior.str('notes');
          _published = prior.flag('is_published');
        } else {
          _notes.clear();
          _published = false;
        }
        return form;
      });
    });
  }

  Future<void> _save(Map<String, dynamic> form) async {
    final values = {
      for (final e in _values.entries)
        if (e.value.trim().isNotEmpty) e.key: {'value': _wire(form, e.value)},
    };
    if (values.isEmpty) {
      showAppToast(
        context,
        L('لم يُقيَّم أي بند', 'No line has been answered').of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveEvaluationEntry({
        'form': _formId,
        'student': widget.student,
        'student_group': ?widget.studentGroup,
        'values': values,
        'notes': _notes.text.trim(),
        'is_published': _published ? 1 : 0,
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: L(
        'تقييم ${widget.name ?? 'الطالب'}',
        'Assess ${widget.name ?? 'pupil'}',
      ).of(context),
      body: FutureBuilder<(Map<String, dynamic>, Map<String, dynamic>)>(
        future: _meta,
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
          final (meta, history) = snap.data!;
          final forms = meta.objs('forms').where((f) => f.flag('is_active'));
          return FutureBuilder<Map<String, dynamic>>(
            future: _form,
            builder: (context, fs) {
              final form = fs.data;
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        FieldLabel(
                          L('النموذج', 'Form').of(context),
                          required: true,
                        ),
                        if (forms.isEmpty)
                          Text(
                            L(
                              'لا نماذج مفعّلة.',
                              'No active forms.',
                            ).of(context),
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final f in forms)
                              ChoiceChip(
                                label: Text(f.str('title')),
                                selected: _formId == f.str('id'),
                                onSelected: (_) => _pick(f.str('id'), history),
                              ),
                          ],
                        ),
                        if (_form == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: EmptyState(
                              icon: Icons.fact_check_outlined,
                              title: L(
                                'اختر نموذجاً للبدء',
                                'Pick a form to start',
                              ).of(context),
                            ),
                          )
                        else if (fs.connectionState == ConnectionState.waiting)
                          const Padding(
                            padding: EdgeInsets.only(top: 16),
                            child: Skeleton(height: 160, radius: 18),
                          )
                        else if (fs.hasError)
                          ErrorView(
                            error: fs.error,
                            title: L(
                              'تعذّر تحميل النموذج',
                              'Could not load',
                            ).of(context),
                          )
                        else ...[
                          for (final (i, crit)
                              in form!.objs('criteria').indexed) ...[
                            if (crit.str('category').isNotEmpty &&
                                (i == 0 ||
                                    form
                                            .objs('criteria')[i - 1]
                                            .str('category') !=
                                        crit.str('category')))
                              SectionLabel(crit.str('category')),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: AppCard(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      crit.str('item'),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.fg,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    EvaluationAnswer(
                                      form: form,
                                      criterion: crit,
                                      value: _values[crit.str('key')] ?? '',
                                      controller: _isScale(form)
                                          ? null
                                          : _fields.putIfAbsent(
                                              crit.str('key'),
                                              () => TextEditingController(
                                                text:
                                                    _values[crit.str('key')] ??
                                                    '',
                                              ),
                                            ),
                                      onChanged: (v) => setState(
                                        () => _values[crit.str('key')] = v,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (form.flag('allow_notes')) ...[
                            FieldLabel(L('ملاحظات', 'Notes').of(context)),
                            AppTextField(controller: _notes, lines: 3),
                          ],
                          const SizedBox(height: 8),
                          SwitchRow(
                            title: L(
                              'ظاهر للطالب وولي الأمر',
                              'Visible to the pupil and family',
                            ).of(context),
                            value: _published,
                            onChanged: (v) => setState(() => _published = v),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (form != null)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                        child: PrimaryButton(
                          label: L(
                            'حفظ التقييم',
                            'Save assessment',
                          ).of(context),
                          icon: Icons.check_rounded,
                          loading: _saving,
                          onPressed: _saving ? null : () => _save(form),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
