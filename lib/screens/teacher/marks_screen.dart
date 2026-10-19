import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/class_picker.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/teacher_kit.dart';
import 'assessment_plan_screen.dart';
import 'grade_calculation_screen.dart';
import '../../widgets/bidi_text.dart';

/// ورقة العلامات للمعلّم.
///
/// على الويب جدولٌ كامل: الطلاب نزولاً والامتحانات عرضاً. شاشة الهاتف لا
/// تتّسع لذلك، فالورقة هنا عمودٌ واحد في كل مرة — يختار المعلّم الامتحان ثم
/// يُدخل علامات الطلاب. التعديلات تبقى محفوظة محلياً عبر الأعمدة حتى
/// «الحفظ»، فتُرسل كلها دفعة واحدة كما في الويب (`gradebook.save_grid`)،
/// والخادم لا يحفظ عموداً فيه علامة واحدة خاطئة.
class TeacherMarksScreen extends StatefulWidget {
  const TeacherMarksScreen({super.key});

  @override
  State<TeacherMarksScreen> createState() => _TeacherMarksScreenState();
}

class _Sheet {
  _Sheet(Map<String, dynamic> json)
    : components = json.objs('components'),
      stats = {
        for (final c in json.objs('columns')) c.str('component_name'): c,
      },
      parents = json.objs('parents'),
      rows = json.objs('rows'),
      academicTerm = json.strOr('academic_term'),
      program = json.strOr('program');

  final List<Map<String, dynamic>> components;
  final Map<String, Map<String, dynamic>> stats;
  final List<Map<String, dynamic>> parents;
  final List<Map<String, dynamic>> rows;
  final String? academicTerm;
  final String? program;

  /// العلامة المحفوظة لطالب في امتحان، أو `null` إن لم تُرصد.
  double? saved(String student, String component) {
    for (final r in rows) {
      if (r.str('student') != student) continue;
      for (final e in r.objs('entries')) {
        if (e.str('component_name') == component) return e.dblOr('score');
      }
    }
    return null;
  }

  Map<String, dynamic>? component(String name) {
    for (final c in components) {
      if (c.str('component_name') == name) return c;
    }
    return null;
  }

  Map<String, dynamic>? parentOf(String name) {
    for (final p in parents) {
      if (p.strs('children').contains(name)) return p;
    }
    return null;
  }
}

class _TeacherMarksScreenState extends State<TeacherMarksScreen> {
  ClassChoice? _choice;
  Future<_Sheet>? _future;
  String? _column;

  /// {طالب: {امتحان: النص المكتوب}} — ما لم يُحفظ بعد.
  final Map<String, Map<String, String>> _edits = {};
  bool _saving = false;

  /// الأرباع المطويّة — للعرض فقط؛ الحفظ والمجموع يشملان كل الأعمدة.
  final Set<String> _hiddenQuarters = {};

  bool get _dirty => _edits.values.any((m) => m.isNotEmpty);
  int get _dirtyCount => _edits.values.fold(0, (n, m) => n + m.length);

  void _choose(ClassChoice? choice) {
    if (choice?.group == _choice?.group && choice?.course == _choice?.course) {
      return;
    }
    setState(() {
      _choice = choice;
      _edits.clear();
      _column = null;
      _future = (choice?.course == null) ? null : _load();
    });
  }

  Future<_Sheet> _load() async {
    final choice = _choice!;
    final sheet = _Sheet(
      await context.read<Api>().entrySheet(choice.group, choice.course!),
    );
    final names = sheet.components.map((c) => c.str('component_name')).toList();
    if (!names.contains(_column)) _column = names.firstOrNull;
    return sheet;
  }

  void _reload() => setState(() {
    _future = _load();
  });

  String _text(_Sheet sheet, String student, String component) {
    final edited = _edits[student]?[component];
    if (edited != null) return edited;
    final v = sheet.saved(student, component);
    return v == null ? '' : fmtNum(v);
  }

  /// مشكلة علامة، أو `null` إن كانت سليمة — نفس قواعد الويب: رقم، غير
  /// سالب، لا يتجاوز العظمى، ومن مضاعفات النصف.
  String? _problem(String raw, double max) {
    if (raw.trim().isEmpty) return null;
    final v = parseNumber(raw);
    final ar = Strings.of(context).isArabic;
    if (v == null) return ar ? 'ليست رقماً' : 'Not a number';
    if (v < 0) return ar ? 'سالبة' : 'Negative';
    if (max > 0 && v > max) {
      return ar ? 'أكبر من ${fmtNum(max)}' : 'Over ${fmtNum(max)}';
    }
    if (((v * 2) - (v * 2).round()).abs() > 0.001) {
      return ar ? 'مضاعفات ٠٫٥' : 'Use halves';
    }
    return null;
  }

  List<String> _allProblems(_Sheet sheet) {
    final out = <String>[];
    for (final entry in _edits.entries) {
      final who = sheet.rows
          .firstWhere(
            (r) => r.str('student') == entry.key,
            orElse: () => const {},
          )
          .str('student_name', entry.key);
      for (final cell in entry.value.entries) {
        final max = sheet.component(cell.key)?.dbl('max_score') ?? 0;
        final p = _problem(cell.value, max);
        if (p != null) out.add('$who — ${cell.key}: $p');
      }
    }
    return out;
  }

  Future<void> _save(_Sheet sheet) async {
    final problems = _allProblems(sheet);
    if (problems.isNotEmpty) {
      showAppToast(context, '${problems.length} × ${problems.first}');
      return;
    }
    final touched = <String>{for (final m in _edits.values) ...m.keys};
    final columns = <Map<String, dynamic>>[];
    for (final comp in sheet.components) {
      final name = comp.str('component_name');
      if (!touched.contains(name)) continue;
      final marks = <Map<String, dynamic>>[];
      // علامة كانت محفوظة ثم مُسحت: تُحذف. تجاهلها كان يجعل المسح لا يحفظ
      // شيئاً ويعلن «تم حفظ 0 علامة».
      final clear = <String>[];
      for (final r in sheet.rows) {
        final student = r.str('student');
        final raw = _text(sheet, student, name);
        // خانة فارغة تعني «لم يُرصد بعد»، لا صفراً.
        if (raw.trim().isEmpty) {
          if (_edits[student]?.containsKey(name) == true &&
              sheet.saved(student, name) != null) {
            clear.add(student);
          }
          continue;
        }
        marks.add({'student': student, 'score': parseNumber(raw)});
      }
      if (marks.isEmpty && clear.isEmpty) continue;
      columns.add({
        'component_name': name,
        'component_type': comp.strOr('component_type'),
        'max_score': comp.dblOr('max_score'),
        'weight': comp.dblOr('weight'),
        'marks': marks,
        'clear': clear,
      });
    }
    if (columns.isEmpty) {
      setState(_edits.clear);
      return;
    }
    // من بقي بلا علامة في الأعمدة التي عُمل عليها — تنبيه لا منع.
    final missing = <String, List<String>>{};
    for (final col in columns) {
      final name = col['component_name'] as String;
      final who = [
        for (final r in sheet.rows)
          if (_text(sheet, r.str('student'), name).trim().isEmpty)
            r.str('student_name', r.str('student')),
      ];
      if (who.isNotEmpty) missing[name] = who;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveMarksGrid(
        studentGroup: _choice!.group,
        course: _choice!.course!,
        academicTerm: sheet.academicTerm,
        columns: columns,
      ),
      success: L('تم حفظ العلامات', 'Marks saved').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) {
        _edits.clear();
        _future = _load();
      }
    });
    if (res != null && missing.isNotEmpty && mounted) {
      await _warnMissing(missing);
    }
  }

  Future<void> _warnMissing(Map<String, List<String>> missing) async {
    final c = context.c;
    final ar = Strings.of(context).isArabic;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: c.card,
        title: Text(
          ar ? 'تنبيه — طلاب بلا علامة' : 'Heads up — students without a mark',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in missing.entries) ...[
                Text(
                  ar
                      ? '${e.key}: ${e.value.length} طالباً'
                      : '${e.key}: ${e.value.length} students',
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                ),
                Text(
                  e.value.take(8).join('، ') + (e.value.length > 8 ? '…' : ''),
                  style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(ar ? 'حسناً' : 'OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              const ReadOnlyPeriodBanner(),
              ClassSubjectPicker(onChanged: _choose),
              const SizedBox(height: 12),
              if (_future != null)
                FutureBuilder<_Sheet>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Column(
                        children: [
                          Skeleton(height: 56, radius: 16),
                          SizedBox(height: 10),
                          Skeleton(height: 220, radius: 18),
                        ],
                      );
                    }
                    if (snap.hasError) {
                      return ErrorView(
                        error: snap.error,
                        title: L(
                          'تعذّر تحميل ورقة العلامات',
                          'Could not load the mark sheet',
                        ).of(context),
                        onRetry: _reload,
                      );
                    }
                    return _body(snap.data!);
                  },
                ),
            ],
          ),
        ),
        if (_dirty && _future != null)
          FutureBuilder<_Sheet>(
            future: _future,
            builder: (context, snap) =>
                snap.hasData ? _saveBar(snap.data!) : const SizedBox.shrink(),
          ),
      ],
    );
  }

  Widget _saveBar(_Sheet sheet) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          TextButton(
            onPressed: _saving ? null : () => setState(_edits.clear),
            child: Text(L('تراجع', 'Discard').of(context)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PrimaryButton(
              label: Strings.of(context).isArabic
                  ? 'حفظ العلامات ($_dirtyCount)'
                  : 'Save marks ($_dirtyCount)',
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: context.watch<AppState>().periodWritable
                  ? () => _save(sheet)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(_Sheet sheet) {
    final c = context.c;
    final choice = _choice!;
    final tools = Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        ToolButton(
          icon: Icons.account_tree_rounded,
          label: L('خطة التقييم', 'Assessment plan').of(context),
          onTap: () async {
            final changed = await pushPage<bool>(
              context,
              AssessmentPlanScreen(
                course: choice.course!,
                program: choice.program,
              ),
            );
            if (changed == true && mounted) _reload();
          },
        ),
        if (sheet.components.isNotEmpty) ...[
          ToolButton(
            icon: Icons.leaderboard_rounded,
            label: L('علامات الفصل', 'Term results').of(context),
            tone: Tone.info,
            onTap: () => showAppSheet<void>(
              context,
              child: _TermSummarySheet(choice: choice),
            ),
          ),
          ToolButton(
            icon: Icons.download_rounded,
            label: L('ترحيل الواجبات', 'Import homework').of(context),
            tone: Tone.success,
            onTap: () async {
              final done = await showAppSheet<bool>(
                context,
                child: _ImportSheet(choice: choice, sheet: sheet),
              );
              if (done == true && mounted) _reload();
            },
          ),
          ToolButton(
            icon: Icons.calculate_rounded,
            label: L('طريقة الاحتساب', 'How it counts').of(context),
            tone: Tone.primary,
            onTap: () async {
              await pushPage<void>(
                context,
                GradeCalculationScreen(
                  group: choice.group,
                  course: choice.course!,
                ),
              );
              if (mounted) _reload();
            },
          ),
          ToolButton(
            icon: Icons.history_rounded,
            label: L('سجل التعديلات', 'Change log').of(context),
            tone: Tone.warm,
            onTap: () => showAppSheet<void>(
              context,
              child: _ChangeLogSheet(choice: choice),
            ),
          ),
        ],
      ],
    );

    if (sheet.components.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              children: [
                Icon(Icons.account_tree_rounded, size: 34, color: c.muted),
                const SizedBox(height: 10),
                Text(
                  L(
                    'لا خطة تقييم لهذه المادة بعد',
                    'This subject has no assessment plan yet',
                  ).of(context),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  L(
                    'أعمدة ورقة العلامات هي امتحانات الخطة. أنشئ الخطة أولاً ثم ارصد العلامات.',
                    'The sheet\'s columns are the plan\'s assessments. Build the plan, then enter marks.',
                  ).of(context),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: L('إعداد خطة التقييم', 'Set up the plan').of(context),
                  icon: Icons.add_rounded,
                  onPressed: () async {
                    final changed = await pushPage<bool>(
                      context,
                      AssessmentPlanScreen(
                        course: choice.course!,
                        program: choice.program,
                      ),
                    );
                    if (changed == true && mounted) _reload();
                  },
                ),
              ],
            ),
          ),
        ],
      );
    }

    final quarters = <String>{
      for (final comp in sheet.components)
        if ((comp.strOr('quarter') ?? '').isNotEmpty) comp.str('quarter'),
    }.toList();
    final visible = [
      for (final comp in sheet.components)
        if (!_hiddenQuarters.contains(comp.strOr('quarter') ?? '')) comp,
    ];
    final shownColumns = visible.isEmpty ? sheet.components : visible;
    final column =
        (shownColumns.any((c) => c.str('component_name') == _column)
            ? sheet.component(_column ?? '')
            : null) ??
        shownColumns.first;
    final name = column.str('component_name');
    final max = column.dbl('max_score');
    final stat = sheet.stats[name] ?? const <String, dynamic>{};
    final parent = sheet.parentOf(name);
    final writable = context.watch<AppState>().periodWritable;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tools,
        const SizedBox(height: 12),
        if (quarters.length > 1) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                L('الأرباع:', 'Quarters:').of(context),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
              for (final q in quarters)
                FilterChip(
                  label: Text(q),
                  selected: !_hiddenQuarters.contains(q),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _hiddenQuarters.remove(q);
                    } else if (quarters
                            .where((x) => !_hiddenQuarters.contains(x))
                            .length >
                        1) {
                      _hiddenQuarters.add(q);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        // الامتحانات: شريط أفقي، بحالة كل منها.
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final comp in shownColumns)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: _ColumnChip(
                    label: comp.str('component_name'),
                    state: sheet.stats[comp.str('component_name')],
                    edited: _edits.values.any(
                      (m) => m.containsKey(comp.str('component_name')),
                    ),
                    selected: comp.str('component_name') == name,
                    onTap: () =>
                        setState(() => _column = comp.str('component_name')),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          radius: 16,
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [column.strOr('quarter'), column.strOr('category')]
                          .whereType<String>()
                          .where((v) => v.isNotEmpty && v != name)
                          .join(' › '),
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Pill(
                          '${L('من', 'Out of').of(context)} ${fmtNum(max)}',
                          tone: Tone.info,
                        ),
                        _statePill(stat),
                        Pill(
                          '${stat.integer('marked')}/${sheet.rows.length} ${L('مرصود', 'marked').of(context)}',
                          tone: Tone.muted,
                        ),
                        if (stat.dblOr('average') != null)
                          Pill(
                            '${L('المعدل', 'Avg').of(context)} ${fmtNum(stat.dblOr('average'))}',
                            tone: Tone.muted,
                          ),
                        if (stat.dblOr('highest') != null)
                          Pill(
                            '${L('الأعلى', 'High').of(context)} ${fmtNum(stat.dblOr('highest'))} · '
                            '${L('الأدنى', 'Low').of(context)} ${fmtNum(stat.dblOr('lowest'))}',
                            tone: Tone.muted,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (writable)
                IconButton(
                  tooltip: L('إجراءات العمود', 'Column actions').of(context),
                  icon: Icon(Icons.more_vert_rounded, color: c.muted),
                  onPressed: () async {
                    final changed = await showAppSheet<bool>(
                      context,
                      child: _ColumnActions(
                        choice: choice,
                        sheet: sheet,
                        component: name,
                        stat: stat,
                        parent: parent,
                      ),
                    );
                    if (changed == true && mounted) _reload();
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (sheet.rows.isEmpty)
          EmptyState(
            icon: Icons.groups_rounded,
            title: L(
              'لا طلاب في هذه الشعبة',
              'No students in this section',
            ).of(context),
          ),
        for (final (i, r) in sheet.rows.indexed)
          _StudentMarkRow(
            key: ValueKey('${r.str('student')}|$name'),
            index: i + 1,
            name: r.str('student_name', r.str('student')),
            text: _text(sheet, r.str('student'), name),
            max: max,
            enabled: writable,
            problem: (raw) => _problem(raw, max),
            onChanged: (raw) => setState(() {
              final saved = sheet.saved(r.str('student'), name);
              final unchanged = saved == null
                  ? raw.trim().isEmpty
                  : parseNumber(raw) == saved;
              final byStudent = _edits.putIfAbsent(r.str('student'), () => {});
              if (unchanged) {
                byStudent.remove(name);
              } else {
                byStudent[name] = raw;
              }
            }),
          ),
      ],
    );
  }

  Widget _statePill(Map<String, dynamic> stat) {
    if (stat.flag('excluded')) {
      return Pill(
        L('مستبعد من المجموع', 'Excluded').of(context),
        tone: Tone.danger,
      );
    }
    final release = stat.strOr('release_on');
    if (release != null) {
      return Pill(
        '${L('يُنشر', 'Releases').of(context)} ${release.substring(0, release.length.clamp(0, 10))}',
        tone: Tone.info,
      );
    }
    return switch (stat.str('publish_state')) {
      'published' => Pill(
        L('منشور للأهالي', 'Published').of(context),
        tone: Tone.success,
      ),
      'partial' => Pill(
        L('منشور جزئياً', 'Partly published').of(context),
        tone: Tone.warm,
      ),
      _ => Pill(L('مسودة', 'Draft').of(context), tone: Tone.muted),
    };
  }
}

class _ColumnChip extends StatelessWidget {
  const _ColumnChip({
    required this.label,
    required this.state,
    required this.edited,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Map<String, dynamic>? state;
  final bool edited;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final st = state ?? const <String, dynamic>{};
    final dot = st.flag('excluded')
        ? c.danger
        : st.str('publish_state') == 'published'
        ? c.success
        : c.muted;
    return Material(
      color: selected ? c.primary : c.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? c.primary : c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : c.fg,
                ),
              ),
              if (edited) ...[
                const SizedBox(width: 5),
                Icon(
                  Icons.edit_rounded,
                  size: 13,
                  color: selected ? Colors.white : c.warm,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentMarkRow extends StatefulWidget {
  const _StudentMarkRow({
    super.key,
    required this.index,
    required this.name,
    required this.text,
    required this.max,
    required this.enabled,
    required this.problem,
    required this.onChanged,
  });

  final int index;
  final String name;
  final String text;
  final double max;
  final bool enabled;
  final String? Function(String raw) problem;
  final ValueChanged<String> onChanged;

  @override
  State<_StudentMarkRow> createState() => _StudentMarkRowState();
}

class _StudentMarkRowState extends State<_StudentMarkRow> {
  late final TextEditingController _ctl = TextEditingController(
    text: widget.text,
  );

  @override
  void didUpdateWidget(covariant _StudentMarkRow old) {
    super.didUpdateWidget(old);
    // بعد الحفظ أو «تراجع» تتغيّر القيمة من الخارج.
    if (widget.text != _ctl.text) _ctl.text = widget.text;
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final problem = widget.problem(_ctl.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        borderColor: problem != null ? c.danger : null,
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Num(
                '${widget.index}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                  if (problem != null)
                    Text(
                      problem,
                      style: TextStyle(fontSize: 11, color: c.danger),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 92,
              child: AppTextField(
                controller: _ctl,
                enabled: widget.enabled,
                number: true,
                dense: true,
                textAlign: TextAlign.center,
                hint: '—',
                suffix: '/${fmtNum(widget.max)}',
                onChanged: widget.onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// إجراءات عمود: نشر، موعد نشر، استبعاد، رفع/خفض، وطريقة جمع التصنيف.
class _ColumnActions extends StatelessWidget {
  const _ColumnActions({
    required this.choice,
    required this.sheet,
    required this.component,
    required this.stat,
    required this.parent,
  });

  final ClassChoice choice;
  final _Sheet sheet;
  final String component;
  final Map<String, dynamic> stat;
  final Map<String, dynamic>? parent;

  @override
  Widget build(BuildContext context) {
    final api = context.read<Api>();
    final published = stat.str('publish_state') == 'published';
    final excluded = stat.flag('excluded');
    final release = stat.strOr('release_on');

    Future<void> act(
      Future<Map<String, dynamic>> Function() op, {
      String? ok,
    }) async {
      final res = await runAction(context, op, success: ok);
      if (res != null && context.mounted) Navigator.of(context).pop(true);
    }

    Widget tile(
      IconData icon,
      String label,
      String sub,
      VoidCallback onTap, {
      Tone tone = Tone.primary,
    }) {
      final c = context.c;
      final (bg, fg) = c.tone(tone);
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: fg),
        ),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        subtitle: Text(sub, style: TextStyle(fontSize: 11.5, color: c.muted)),
        onTap: onTap,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: component),
        const SizedBox(height: 8),
        tile(
          published ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          published
              ? L('سحب النشر', 'Unpublish').of(context)
              : L(
                  'نشر العلامات للأهالي والطلبة',
                  'Publish to families',
                ).of(context),
          published
              ? L(
                  'تختفي العلامات من حسابات الأهالي',
                  'Marks disappear from family accounts',
                ).of(context)
              : L(
                  'تظهر علامات هذا الامتحان الآن',
                  'Marks become visible now',
                ).of(context),
          () => act(
            () => api.publishComponent(
              studentGroup: choice.group,
              course: choice.course!,
              componentName: component,
              academicTerm: sheet.academicTerm,
              published: !published,
            ),
          ),
          tone: published ? Tone.warm : Tone.success,
        ),
        tile(
          Icons.event_available_rounded,
          release == null
              ? L('جدولة النشر', 'Schedule release').of(context)
              : L(
                  'تغيير موعد النشر أو إلغاؤه',
                  'Change or cancel release',
                ).of(context),
          release == null
              ? L(
                  'تُنشر العلامات تلقائياً في تاريخ تختاره',
                  'Publish automatically on a date',
                ).of(context)
              : '${L('الموعد الحالي', 'Current').of(context)}: $release',
          () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              firstDate: now,
              lastDate: now.add(const Duration(days: 365)),
              initialDate: now.add(const Duration(days: 1)),
              helpText: L(
                'موعد النشر (اتركه لإلغاء الموعد)',
                'Release date',
              ).of(context),
            );
            if (!context.mounted) return;
            if (picked == null && release == null) return;
            final value = picked == null
                ? null
                : '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
            if (picked == null) {
              final cancel = await confirmAction(
                context,
                title: L(
                  'إلغاء موعد النشر؟',
                  'Cancel the scheduled release?',
                ).of(context),
                confirm: L('إلغاء الموعد', 'Cancel release').of(context),
              );
              if (!cancel || !context.mounted) return;
            }
            await act(
              () => api.scheduleRelease(
                studentGroup: choice.group,
                course: choice.course!,
                componentName: component,
                releaseOn: value,
                academicTerm: sheet.academicTerm,
              ),
            );
          },
          tone: Tone.info,
        ),
        tile(
          excluded ? Icons.add_circle_outline_rounded : Icons.block_rounded,
          excluded
              ? L('إعادته إلى المجموع', 'Count it again').of(context)
              : L('استبعاده من المجموع', 'Exclude from total').of(context),
          L(
            'العلامات تبقى محفوظة في الحالتين',
            'Marks are kept either way',
          ).of(context),
          () async {
            final ok = await confirmAction(
              context,
              title: excluded
                  ? L(
                      'إعادة الامتحان إلى المجموع؟',
                      'Count this assessment again?',
                    ).of(context)
                  : L(
                      'استبعاد الامتحان من المجموع؟',
                      'Exclude this assessment?',
                    ).of(context),
              confirm: L('تأكيد', 'Confirm').of(context),
              danger: !excluded,
            );
            if (!ok || !context.mounted) return;
            await act(
              () => api.excludeColumn(
                studentGroup: choice.group,
                course: choice.course!,
                componentName: component,
                excluded: !excluded,
                academicTerm: sheet.academicTerm,
              ),
            );
          },
          tone: excluded ? Tone.success : Tone.danger,
        ),
        tile(
          Icons.trending_up_rounded,
          L('رفع العلامات أو خفضها', 'Curve the column').of(context),
          L(
            'بعدد نقاط أو بنسبة، لكل طلاب الشعبة',
            'By points or a percentage, for the whole class',
          ).of(context),
          () async {
            final result = await showAppSheet<(double?, double?)>(
              context,
              child: const _CurveSheet(),
            );
            if (result == null || !context.mounted) return;
            await act(
              () => api.curveColumn(
                studentGroup: choice.group,
                course: choice.course!,
                componentName: component,
                points: result.$1,
                percent: result.$2,
                academicTerm: sheet.academicTerm,
              ),
            );
          },
          tone: Tone.warm,
        ),
        if (parent != null)
          tile(
            Icons.straighten_rounded,
            L('تعديل العلامة العظمى', 'Change the maximum').of(context),
            '${L('من', 'Out of').of(context)} ${fmtNum(sheet.component(component)?.dbl('max_score') ?? 0)} — '
            '${L('وزن البند ثابت', 'the category weight stays').of(context)}',
            () async {
              final value = await _askNumber(
                context,
                title:
                    '${L('العلامة العظمى لـ', 'Maximum for ').of(context)}«$component»',
                initial: sheet.component(component)?.dbl('max_score') ?? 0,
              );
              if (value == null || !context.mounted) return;
              await act(
                () => api.setAssessmentMax(
                  studentGroup: choice.group,
                  course: choice.course!,
                  componentName: component,
                  maxScore: value,
                ),
              );
            },
            tone: Tone.info,
          ),
        if (parent != null)
          tile(
            Icons.playlist_add_rounded,
            '${L('إضافة امتحان تحت', 'Add an assessment under').of(context)} «${parent!.str('component_name')}»',
            L(
              'لهذه الشعبة فقط — لا يظهر في شعب المادة الأخرى',
              'This section only — the other sections are unaffected',
            ).of(context),
            () async {
              final result = await _askNewAssessment(
                context,
                suggestion: _nextName(parent!.strs('children')),
                max: sheet.component(component)?.dbl('max_score') ?? 10,
              );
              if (result == null || !context.mounted) return;
              await act(
                () => api.addAssessment(
                  studentGroup: choice.group,
                  course: choice.course!,
                  parent: parent!.str('component_name'),
                  name: result.$1,
                  maxScore: result.$2,
                ),
              );
            },
            tone: Tone.success,
          ),
        if (parent != null && parent!.strs('children').length > 1)
          tile(
            Icons.functions_rounded,
            L('طريقة جمع التصنيف', 'How the category totals').of(context),
            '${parent!.str('component_name')} — ${_aggLabel(context, parent!.str('aggregation', 'sum'), parent!.integer('aggregation_n'))}',
            () async {
              final result = await showAppSheet<(String, int)>(
                context,
                child: _AggregationSheet(
                  category: parent!.str('component_name'),
                  mode: parent!.str('aggregation', 'sum'),
                  n: parent!.integer('aggregation_n'),
                  count: parent!.strs('children').length,
                ),
              );
              if (result == null || !context.mounted) return;
              await act(
                () => api.setAggregation(
                  studentGroup: choice.group,
                  course: choice.course!,
                  componentName: parent!.str('component_name'),
                  mode: result.$1,
                  n: result.$2,
                  program: sheet.program,
                ),
              );
            },
            tone: Tone.info,
          ),
      ],
    );
  }
}

String _aggLabel(BuildContext context, String mode, int n) => switch (mode) {
  'average' => L('متوسط النسب', 'Average of percentages').of(context),
  'best_n' => Strings.of(context).isArabic ? 'أفضل $n' : 'Best $n',
  'worst_drop' =>
    Strings.of(context).isArabic ? 'استبعاد أدنى $n' : 'Drop lowest $n',
  _ => L('جمع العلامات', 'Sum of marks').of(context),
};

class _CurveSheet extends StatefulWidget {
  const _CurveSheet();

  @override
  State<_CurveSheet> createState() => _CurveSheetState();
}

class _CurveSheetState extends State<_CurveSheet> {
  bool _percent = false;
  String _value = '';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = parseNumber(_value);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: L('رفع العلامات أو خفضها', 'Curve the column').of(context),
        ),
        const SizedBox(height: 10),
        Text(
          L(
            'قيمة موجبة ترفع، وسالبة تخفض. لا تتجاوز علامة العظمى ولا تنزل تحت الصفر.',
            'Positive raises, negative lowers. Marks stay between zero and the maximum.',
          ).of(context),
          style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          children: [
            ChoiceChip(
              label: Text(L('بالنقاط', 'Points').of(context)),
              selected: !_percent,
              onSelected: (_) => setState(() => _percent = false),
            ),
            ChoiceChip(
              label: Text(L('بالنسبة ٪', 'Percent %').of(context)),
              selected: _percent,
              onSelected: (_) => setState(() => _percent = true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AppTextField(
          number: true,
          hint: _percent ? '10' : '2',
          suffix: _percent ? '%' : null,
          onChanged: (x) => setState(() => _value = x),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: L('تطبيق', 'Apply').of(context),
          onPressed: (v == null || v == 0)
              ? null
              : () =>
                    Navigator.of(context).pop(_percent ? (null, v) : (v, null)),
        ),
      ],
    );
  }
}

class _AggregationSheet extends StatefulWidget {
  const _AggregationSheet({
    required this.category,
    required this.mode,
    required this.n,
    required this.count,
  });

  final String category;
  final String mode;
  final int n;
  final int count;

  @override
  State<_AggregationSheet> createState() => _AggregationSheetState();
}

class _AggregationSheetState extends State<_AggregationSheet> {
  late String _mode = widget.mode;
  late int _n = widget.n > 0 ? widget.n : 1;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final needsN = _mode == 'best_n' || _mode == 'worst_drop';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: widget.category),
        const SizedBox(height: 8),
        for (final m in const ['sum', 'average', 'best_n', 'worst_drop'])
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AppCard(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderColor: _mode == m ? c.primary : null,
              onTap: () => setState(() => _mode = m),
              child: Row(
                children: [
                  Icon(
                    _mode == m
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 20,
                    color: _mode == m ? c.primary : c.muted,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _aggLabel(context, m, _n),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        // مع امتحانين فقط لا خيار لـ N غير ١.
        if (needsN && widget.count > 2)
          Row(
            children: [
              Text(
                'N',
                style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
              ),
              Expanded(
                child: Slider(
                  value: _n.toDouble().clamp(
                    1,
                    (widget.count - 1).clamp(1, 20).toDouble(),
                  ),
                  min: 1,
                  max: (widget.count - 1).clamp(1, 20).toDouble(),
                  divisions: (widget.count - 2).clamp(1, 19),
                  label: '$_n',
                  onChanged: (v) => setState(() => _n = v.round()),
                ),
              ),
              Num(
                '$_n',
                style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
              ),
            ],
          ),
        const SizedBox(height: 10),
        PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          onPressed: () => Navigator.of(
            context,
          ).pop((_mode, needsN ? (widget.count > 2 ? _n : 1) : 0)),
        ),
      ],
    );
  }
}

/// علامات الفصل لكل طلاب الشعبة في المادة.
class _TermSummarySheet extends StatelessWidget {
  const _TermSummarySheet({required this.choice});

  final ClassChoice choice;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: context.read<Api>().classTermGrades(
          choice.group,
          choice.course!,
        ),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
            );
          }
          final data = snap.data ?? const {};
          final rows = data.objs('rows');
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title:
                    '${L('علامات الفصل', 'Term results').of(context)} — ${choice.course}',
              ),
              const SizedBox(height: 6),
              if (data.dblOr('class_average') != null)
                Text(
                  '${L('معدل الشعبة', 'Class average').of(context)}: ${fmtNum(data.dblOr('class_average'))}%',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.muted,
                  ),
                ),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                EmptyState(
                  icon: Icons.leaderboard_rounded,
                  title: L('لا علامات بعد', 'No marks yet').of(context),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in rows)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          r.str('student_name'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                        subtitle: Text(
                          '${r.str('label')} ${r.str('emoji')}',
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Num(
                              '${fmtNum(r.dblOr('final'))}%',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            if (r.strOr('grade') != null)
                              Text(
                                r.str('grade'),
                                style: TextStyle(fontSize: 11, color: c.muted),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// ترحيل علامات الواجبات المصحّحة إلى الورقة.
class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.choice, required this.sheet});

  final ClassChoice choice;
  final _Sheet sheet;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  late final Future<List<Map<String, dynamic>>> _future = context
      .read<Api>()
      .importableAssignments(widget.choice.group, widget.choice.course!);
  final Set<String> _picked = {};
  String? _component;
  bool _busy = false;

  Future<void> _run() async {
    if (_picked.isEmpty) return;
    setState(() => _busy = true);
    final api = context.read<Api>();
    final ok = await runAction(
      context,
      () => _picked.length == 1
          ? api.importAssignment(
              assignment: _picked.first,
              componentName: _component,
            )
          : api.importAssignmentsCombined(
              studentGroup: widget.choice.group,
              course: widget.choice.course!,
              assignments: _picked.toList(),
              componentName: _component,
            ),
      success: L('تم ترحيل العلامات', 'Marks imported').of(context),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
            );
          }
          final items = snap.data ?? const [];
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: L(
                  'ترحيل علامات الواجبات',
                  'Import homework marks',
                ).of(context),
              ),
              const SizedBox(height: 6),
              Text(
                L(
                  'اختر واجباً واحداً لينتقل كما هو، أو عدة واجبات لتُجمع في امتحان واحد بمتوسطها. غير المصحَّح لا يُحسب صفراً.',
                  'Pick one to carry it over as is, or several to combine into one averaged assessment. Ungraded work is not counted as zero.',
                ).of(context),
                style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                EmptyState(
                  icon: Icons.assignment_turned_in_rounded,
                  title: L(
                    'لا واجبات مصحّحة للترحيل',
                    'No graded homework to import',
                  ).of(context),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final a in items)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _picked.contains(a.str('id')),
                        onChanged: a.flag('ready') || a.integer('graded') > 0
                            ? (v) => setState(
                                () => v == true
                                    ? _picked.add(a.str('id'))
                                    : _picked.remove(a.str('id')),
                              )
                            : null,
                        title: Text(
                          a.str('title'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                        subtitle: Text(
                          '${a.integer('graded')}/${a.integer('total')} ${L('مصحّح', 'graded').of(context)} · ${L('من', 'out of').of(context)} ${fmtNum(a.dblOr('max'))}'
                          '${a.flag('imported') ? ' · ${L('رُحّل سابقاً', 'imported before').of(context)}' : ''}',
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (items.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  L(
                    'إلى أي امتحان في الخطة؟ (اختياري)',
                    'Into which plan assessment? (optional)',
                  ).of(context),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: c.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(L('تلقائي', 'Automatic').of(context)),
                      selected: _component == null,
                      onSelected: (_) => setState(() => _component = null),
                    ),
                    for (final comp in widget.sheet.components)
                      if (comp.str('component_type') == 'Homework' ||
                          comp.str('component_name').contains('واجب'))
                        ChoiceChip(
                          label: Text(comp.str('component_name')),
                          selected: _component == comp.str('component_name'),
                          onSelected: (_) => setState(
                            () => _component = comp.str('component_name'),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: Strings.of(context).isArabic
                      ? 'ترحيل (${_picked.length})'
                      : 'Import (${_picked.length})',
                  icon: Icons.download_rounded,
                  loading: _busy,
                  onPressed: _picked.isEmpty ? null : _run,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// كل علامة تغيّرت بعد رصدها: قبل، بعد، ومن غيّرها.
class _ChangeLogSheet extends StatelessWidget {
  const _ChangeLogSheet({required this.choice});

  final ClassChoice choice;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: context.read<Api>().markChangeLog(choice.group, choice.course!),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
            );
          }
          final data = snap.data ?? const {};
          final changes = data.objs('changes');
          final reopen = data.obj('reopen');
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: L('سجل تعديلات العلامات', 'Mark change log').of(context),
              ),
              const SizedBox(height: 8),
              if (reopen.isNotEmpty)
                AppCard(
                  color: c.tone(Tone.warm).$1,
                  borderColor: Colors.transparent,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${L('أُعيد فتح العلامات للتعديل', 'Marks were reopened').of(context)}: ${reopen.str('reason')} — ${reopen.str('by')}',
                    style: TextStyle(fontSize: 12, color: c.tone(Tone.warm).$2),
                  ),
                ),
              if (changes.isEmpty)
                EmptyState(
                  icon: Icons.history_rounded,
                  title: L(
                    'لا تعديلات مسجّلة',
                    'No changes recorded',
                  ).of(context),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final ch in changes)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${ch.str('studentName')} — ${ch.str('component')}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                        subtitle: Text(
                          '${ch.str('by')} · ${ch.str('at').substring(0, ch.str('at').length.clamp(0, 16))}',
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                        trailing: Num(
                          '${fmtNum(ch.dblOr('from'))} → ${fmtNum(ch.dblOr('to'))}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// «امتحان 3» → «امتحان 4»؛ وإلا يُضاف رقم.
String _nextName(List<String> siblings) {
  final last = siblings.isEmpty ? '' : siblings.last;
  final m = RegExp(r'^(.*?)(\d+)\s*$').firstMatch(last);
  final next = m != null
      ? '${m.group(1)}${int.parse(m.group(2)!) + 1}'
      : '${last.isEmpty ? 'امتحان' : last} ${siblings.length + 1}';
  return siblings.contains(next) ? '' : next;
}

Future<double?> _askNumber(
  BuildContext context, {
  required String title,
  required double initial,
}) async {
  final ctrl = TextEditingController(text: fmtNum(initial));
  final c = context.c;
  final s = Strings.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: c.card,
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: c.fg,
        ),
      ),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textDirection: TextDirection.ltr,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(s.isArabic ? 'حفظ' : 'Save'),
        ),
      ],
    ),
  );
  final value = parseNumber(ctrl.text);
  ctrl.dispose();
  if (ok != true || value == null || value <= 0) return null;
  return value;
}

Future<(String, double)?> _askNewAssessment(
  BuildContext context, {
  required String suggestion,
  required double max,
}) async {
  final name = TextEditingController(text: suggestion);
  final out = TextEditingController(text: fmtNum(max));
  final c = context.c;
  final s = Strings.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: c.card,
      title: Text(
        s.isArabic ? 'امتحان جديد' : 'New assessment',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: c.fg,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            autofocus: true,
            decoration: InputDecoration(
              labelText: s.isArabic ? 'اسم الامتحان' : 'Name',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: out,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s.isArabic ? 'العلامة العظمى' : 'Out of',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(s.isArabic ? 'إضافة' : 'Add'),
        ),
      ],
    ),
  );
  final n = name.text.trim();
  final m = parseNumber(out.text);
  name.dispose();
  out.dispose();
  if (ok != true || n.isEmpty || m == null || m <= 0) return null;
  return (n, m);
}
