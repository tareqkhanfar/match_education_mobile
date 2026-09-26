import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension GradeRulesApi on Api {
  /// `{rules, modes: [{value, label}]}`.
  Future<Map<String, dynamic>> gradeRules(String group, String course) async =>
      asMap(
        await client.get<dynamic>('assessment_plan.get_rules', {
          'student_group': group,
          'course': course,
        }),
      );

  /// كيف تُحتسب علامة كل طالب: الأرباع، والتصنيفات وقاعدتها، والمحتسب والمستبعد.
  Future<Map<String, dynamic>> computedMarks(
    String group,
    String course,
  ) async => asMap(
    await client.get<dynamic>('assessment_plan.compute_marks', {
      'student_group': group,
      'course': course,
    }),
  );

  Future<Map<String, dynamic>> saveGradeRule(Map<String, dynamic> vars) async =>
      asMap(await client.post<dynamic>('assessment_plan.save_rule', vars));
}

const _modesEn = {
  'all': 'Count all',
  'best': 'Best N',
  'drop_lowest': 'Drop the lowest',
};

/// طريقة احتساب العلامات: قاعدة كل تصنيف («أعلى 3 من 4») والحساب الذي تنتجه
/// لكل طالب، مفصّلاً ليشرح المعلّم العلامة لوليّ الأمر من الشاشة مباشرة.
class GradeCalculationScreen extends StatefulWidget {
  const GradeCalculationScreen({
    super.key,
    required this.group,
    required this.course,
  });

  final String group;
  final String course;

  @override
  State<GradeCalculationScreen> createState() => _GradeCalculationScreenState();
}

class _GradeCalculationScreenState extends State<GradeCalculationScreen> {
  late Future<(Map<String, dynamic>, Map<String, dynamic>)> _future = _load();
  final Map<String, (String, int)> _draft = {};
  String? _open;
  bool _saving = false;

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final api = context.read<Api>();
    final rules = api.gradeRules(widget.group, widget.course);
    final computed = api.computedMarks(widget.group, widget.course);
    return (await rules, await computed);
  }

  String _modeLabel(BuildContext context, Map<String, dynamic> m) =>
      Strings.of(context).isArabic
      ? m.str('label')
      : (_modesEn[m.str('value')] ?? m.str('label'));

  Future<void> _apply(Map<String, dynamic> cat, String mode, int n) async {
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveGradeRule({
        'student_group': widget.group,
        'course': widget.course,
        'category': cat.str('category'),
        'quarter': cat.str('quarter'),
        'count_mode': mode,
        'count_n': n,
      }),
      success: L('تم ضبط الاحتساب', 'Rule applied').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) {
        _draft.remove('${cat.str('quarter')}|${cat.str('category')}');
        _future = _load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return TeacherPage(
      title: L('طريقة احتساب العلامات', 'How marks are counted').of(context),
      body: FutureBuilder<(Map<String, dynamic>, Map<String, dynamic>)>(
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
          final (rules, computed) = snap.data!;
          final modes = rules.objs('modes');
          final students = computed.objs('students');
          if (students.isEmpty) {
            return EmptyState(
              icon: Icons.calculate_outlined,
              title: L('لا علامات بعد', 'No marks yet').of(context),
            );
          }
          // كل تصنيف في الخطة بقاعدته الحالية (من الطالب الأول، فالقاعدة للشعبة).
          final categories = [
            for (final q in students.first.objs('quarters'))
              for (final cat in q.objs('categories'))
                {
                  ...cat,
                  'quarter': q.str('quarter'),
                  'assessments':
                      cat.objs('counted').length + cat.objs('dropped').length,
                },
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Text(
                L(
                  'أنت تحدد كيف تُحتسب امتحانات كل تصنيف — والعلامات تتغيّر فوراً للطلاب. الامتحان غير المرصود يُحتسب صفراً.',
                  'You decide how each category is counted; pupils see the result at once. An unmarked test counts as zero.',
                ).of(context),
                style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
              ),
              for (final q in {
                for (final cat in categories) cat.str('quarter'),
              }) ...[
                SectionLabel(q),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      for (final (i, cat)
                          in categories
                              .where((cat) => cat.str('quarter') == q)
                              .indexed) ...[
                        if (i > 0) Divider(height: 1, color: c.border),
                        _ruleRow(cat, modes, writable),
                      ],
                    ],
                  ),
                ),
              ],
              SectionLabel(
                L('العلامات المحتسبة', 'Computed marks').of(context),
              ),
              for (final s in students) _studentCard(s),
            ],
          );
        },
      ),
    );
  }

  Widget _ruleRow(
    Map<String, dynamic> cat,
    List<Map<String, dynamic>> modes,
    bool writable,
  ) {
    final c = context.c;
    final key = '${cat.str('quarter')}|${cat.str('category')}';
    final saved = (cat.str('rule', 'all'), cat.integer('ruleN'));
    final total = cat.integer('assessments');
    final (mode, n) =
        _draft[key] ??
        (saved.$1, saved.$2 == 0 ? (total > 1 ? total - 1 : 1) : saved.$2);
    final dirty = mode != saved.$1 || (mode == 'best' && n != saved.$2);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cat.str('category'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Text(
                      L(
                        '${fmtNum(cat.dblOr('weight'))} علامة · $total امتحان',
                        '${fmtNum(cat.dblOr('weight'))} marks · $total ${total == 1 ? 'test' : 'tests'}',
                      ).of(context),
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              DropdownButton<String>(
                value: modes.any((m) => m.str('value') == mode) ? mode : null,
                isDense: true,
                underline: const SizedBox.shrink(),
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium!.copyWith(fontSize: 12.5, color: c.fg),
                items: [
                  for (final m in modes)
                    DropdownMenuItem(
                      value: m.str('value'),
                      child: Text(_modeLabel(context, m)),
                    ),
                ],
                onChanged: !writable
                    ? null
                    : (v) => setState(() => _draft[key] = (v!, n)),
              ),
            ],
          ),
          if (mode == 'best' || (dirty && writable))
            Row(
              children: [
                if (mode == 'best') ...[
                  Text(
                    L('عدد المحتسب:', 'Count:').of(context),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('أقل', 'Fewer').of(context),
                    onPressed: !writable || n <= 1
                        ? null
                        : () => setState(() => _draft[key] = (mode, n - 1)),
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  Text(
                    L('$n من $total', '$n of $total').of(context),
                    style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('أكثر', 'More').of(context),
                    onPressed: !writable || n >= total
                        ? null
                        : () => setState(() => _draft[key] = (mode, n + 1)),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
                const Spacer(),
                if (dirty && writable)
                  FilledButton(
                    onPressed: _saving ? null : () => _apply(cat, mode, n),
                    child: Text(L('تطبيق', 'Apply').of(context)),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _studentCard(Map<String, dynamic> s) {
    final c = context.c;
    final open = _open == s.str('student');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => setState(() => _open = open ? null : s.str('student')),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.str('studentName'),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                ),
                Num(
                  '${fmtNum(s.dblOr('marks'))} / ${fmtNum(s.dblOr('totalMarks'))}',
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                ),
                Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: c.muted,
                ),
              ],
            ),
            Wrap(
              spacing: 10,
              children: [
                for (final q in s.objs('quarters'))
                  Text(
                    '${q.str('quarter')}: ${ltr('${fmtNum(q.dblOr('marks'))}/${fmtNum(q.dblOr('totalMarks'))}')}',
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
              ],
            ),
            if (open)
              for (final q in s.objs('quarters')) ...[
                const SizedBox(height: 10),
                Text(
                  L(
                    '${q.str('quarter')}: ${fmtNum(q.dblOr('marks'))} من ${fmtNum(q.dblOr('totalMarks'))} (${ltr('${fmtNum(q.dblOr('percent'))}%')})',
                    '${q.str('quarter')}: ${fmtNum(q.dblOr('marks'))} of ${fmtNum(q.dblOr('totalMarks'))} (${fmtNum(q.dblOr('percent'))}%)',
                  ).of(context),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                for (final cat in q.objs('categories'))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${cat.str('category')} · ${cat.str('ruleLabel')}${cat.str('rule') == 'best' ? ' ${cat.integer('ruleN')}' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            L(
                              '${ltr('${fmtNum(cat.dblOr('percent'))}%')} × ${fmtNum(cat.dblOr('weight'))} علامة = ${fmtNum(cat.dblOr('earned'))}',
                              '${fmtNum(cat.dblOr('percent'))}% × ${fmtNum(cat.dblOr('weight'))} marks = ${fmtNum(cat.dblOr('earned'))}',
                            ).of(context),
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              for (final a in cat.objs('counted'))
                                Pill(
                                  a.flag('missing')
                                      ? '${a.str('name')} — ${L('غير مرصود = 0', 'not marked = 0').of(context)}'
                                      : '${a.str('name')} ${ltr('${fmtNum(a.dblOr('score'))}/${fmtNum(a.dblOr('maxScore'))}')}',
                                  tone: a.flag('missing')
                                      ? Tone.danger
                                      : Tone.success,
                                ),
                              for (final a in cat.objs('dropped'))
                                Pill(
                                  '${a.str('name')} ${ltr('${fmtNum(a.dblOr('score'))}/${fmtNum(a.dblOr('maxScore'))}')} — ${L('مستبعد', 'dropped').of(context)}',
                                  tone: Tone.muted,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
          ],
        ),
      ),
    );
  }
}
