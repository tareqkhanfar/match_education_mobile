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
import '../../widgets/bidi_text.dart';

/// أنواع التصنيف كما في الويب.
const planTypes = <String, L>{
  'Exam': L('امتحان', 'Exam'),
  'Quiz': L('اختبار قصير', 'Quiz'),
  'Activity': L('نشاط', 'Activity'),
  'Homework': L('واجب', 'Homework'),
  'Participation': L('مشاركة', 'Participation'),
  'Project': L('مشروع', 'Project'),
};

int _seq = 0;

class _Child {
  _Child({this.name = '', this.maxScore = ''}) : id = ++_seq;
  final int id;
  String name;
  String maxScore;
}

class _Cat {
  _Cat({
    required this.quarter,
    this.name = '',
    this.type = 'Exam',
    this.weight = '',
    List<_Child>? children,
  }) : id = ++_seq,
       children = children ?? [];
  final int id;
  String quarter;
  String name;
  String type;
  String weight;
  final List<_Child> children;
}

/// خطة التقييم لمادة: أرباع الفصل، في كل ربع تصنيفات بأوزانها، وفي كل
/// تصنيف امتحاناته بعلامتها العظمى. أعمدة ورقة العلامات هي هذه الامتحانات.
///
/// تُعدَّل محلياً وتُرسل مرة واحدة — خطة نصف محفوظة لا تجمع أوزانها أسوأ
/// من لا خطة. الخادم يتحقق بصرامة (مجموع كل ربع = علاماته، أسماء لا تتكرر)
/// ويعيد كل المشكلات، فتُعرض كما هي.
class AssessmentPlanScreen extends StatefulWidget {
  const AssessmentPlanScreen({super.key, required this.course, this.program});

  final String course;
  final String? program;

  @override
  State<AssessmentPlanScreen> createState() => _AssessmentPlanScreenState();
}

class _AssessmentPlanScreenState extends State<AssessmentPlanScreen> {
  late Future<void> _future = _load();
  List<Map<String, dynamic>> _quarters = const [];
  final List<_Cat> _draft = [];
  bool _canEdit = true;
  bool _saving = false;
  bool _dirty = false;

  // What the subject is marked out of during the term (100/150/200) and on
  // the certificate. A quarter is a share of the term: 40/60 on a 100 term
  // becomes 80/120 for a subject out of 200.
  double _termTotal = 100;
  double _baseTotal = 100;
  double _certMax = 100;
  Map<String, double> _share = const {};

  // Bumped when the weights are rewritten from code (a new scale), so their
  // fields — seeded once from `initialValue` — show the new numbers.
  int _scaleVersion = 0;

  double _quarterTotal(String quarter) =>
      ((_share[quarter] ?? 0) * _termTotal * 100).roundToDouble() / 100;

  Future<void> _load() async {
    final api = context.read<Api>();
    // بلا الصف: الخطة تُحفظ للمادة وحدها (كما في الويب)، وطلبها مع الصف
    // يعيد خطة فارغة فيبدو كأن ما حُفظ ضاع.
    final plan = await api.assessmentPlan(widget.course);
    _quarters = plan.objs('quarters');
    _canEdit = plan.containsKey('canEdit') ? plan.flag('canEdit') : true;
    final sum = _quarters.fold<double>(0, (a, q) => a + q.dbl('totalMarks'));
    _termTotal = plan.dblOr('termTotal') ?? sum;
    if (_termTotal <= 0) _termTotal = sum;
    _baseTotal = plan.dblOr('termBaseTotal') ?? _termTotal;
    _certMax = plan.dblOr('certificateMax') ?? 100;
    _share = {
      for (final q in _quarters)
        q.str('name'): _termTotal > 0 ? q.dbl('totalMarks') / _termTotal : 0,
    };
    _draft.clear();
    for (final q in _quarters) {
      for (final cat in q.objs('categories')) {
        _draft.add(_fromServer(cat, q.str('name')));
      }
    }
    final first = _quarters.firstOrNull?.str('name') ?? '';
    for (final cat in plan.objs('unassigned')) {
      _draft.add(_fromServer(cat, first));
    }
    _dirty = false;
    // زر الحفظ في أسفل الصفحة خارج `FutureBuilder`: يُعاد بناؤه هنا وإلا
    // بقي معطّلاً كما بُني قبل وصول الخطة.
    if (mounted) setState(() {});
  }

  _Cat _fromServer(Map<String, dynamic> c, String quarter) => _Cat(
    quarter: c.str('quarter', quarter),
    name: c.str('name'),
    type: planTypes.containsKey(c.str('type')) ? c.str('type') : 'Exam',
    weight: fmtNum(c.dblOr('weight')).replaceAll('—', ''),
    children: [
      for (final ch in c.objs('children'))
        _Child(
          name: ch.str('name'),
          maxScore: fmtNum(ch.dblOr('maxScore')).replaceAll('—', ''),
        ),
    ],
  );

  double _used(String quarter) => _draft
      .where((c) => c.quarter == quarter)
      .fold(0, (sum, c) => sum + (parseNumber(c.weight) ?? 0));

  void _touch(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  Future<void> _save() async {
    final s = Strings.of(context);
    // نفس فحص الويب قبل الإرسال: يُري المعلّم الربع الناقص قبل رحلة للخادم.
    for (final q in _quarters) {
      final name = q.str('name');
      if (!_draft.any((c) => c.quarter == name)) continue;
      final total = _quarterTotal(name);
      final used = _used(name);
      if ((used - total).abs() > 0.01) {
        showAppToast(
          context,
          s.isArabic
              ? '$name: مجموع العلامات ${fmtNum(used)} — يجب أن يكون ${fmtNum(total)}'
              : '$name: categories add up to ${fmtNum(used)} — must be ${fmtNum(total)}',
        );
        return;
      }
    }
    final categories = [
      for (final c in _draft)
        {
          'quarter': c.quarter,
          'name': c.name.trim(),
          'type': c.type,
          'weight': parseNumber(c.weight) ?? 0,
          'children': [
            for (final ch in c.children)
              if (ch.name.trim().isNotEmpty)
                {
                  'name': ch.name.trim(),
                  'maxScore': parseNumber(ch.maxScore) ?? 0,
                },
          ],
        },
    ];
    setState(() => _saving = true);
    final api = context.read<Api>();
    final ok = await runAction(
      context,
      () => api.saveAssessmentPlan(
        course: widget.course,
        categories: categories,
        termTotal: _termTotal,
        // كما تظهر هنا: علامة المادة في كل ربع (قد تختلف عن وزن الربع).
        quarterTotals: {
          for (final q in _quarters) q.str('name'): _quarterTotal(q.str('name')),
        },
        certificateMax: _certMax,
      ),
      success: L('تم حفظ خطة التقييم', 'Assessment plan saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok != null) Navigator.of(context).pop(true);
  }

  /// A new «out of»: every weight follows, so each quarter still adds up.
  void _setTermTotal(double next) {
    if (next <= 0 || next == _termTotal) return;
    final factor = next / _termTotal;
    _touch(() {
      for (final cat in _draft) {
        final w = parseNumber(cat.weight);
        if (w != null) {
          cat.weight = fmtNum(
            (w * factor * 100).roundToDouble() / 100,
          ).replaceAll('—', '');
        }
      }
      _termTotal = next;
      _scaleVersion++;
    });
  }

  /// A template, fitted to this term by the server, becomes the draft to
  /// review and save — the subject's own plan, not a live link to it.
  Future<void> _fromTemplate() async {
    final api = context.read<Api>();
    final List<Map<String, dynamic>> templates;
    try {
      templates = (await api.planTemplates()).objs('templates');
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
      return;
    }
    if (!mounted) return;
    if (templates.isEmpty) {
      showAppToast(
        context,
        L(
          'لا توجد نماذج خطط بعد — تنشئها الإدارة من الويب.',
          'No plan templates yet — the office creates them on the web.',
        ).of(context),
      );
      return;
    }
    final picked = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: L('نموذج خطة', 'Plan template').of(context)),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final t in templates)
                  ListTile(
                    title: Text(t.str('name')),
                    subtitle: Text(
                      [
                        '${L('من', 'out of').of(context)} ${fmtNum(t.dblOr('termTotal'))}',
                        '${L('الشهادة', 'certificate').of(context)} ${fmtNum(t.dblOr('certificateMax'))}',
                        '${t.integer('categories')} ${L('تصنيف', 'categories').of(context)}',
                      ].join(' · ').bidi,
                    ),
                    onTap: () => Navigator.of(context).pop(t.str('id')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    if (_draft.isNotEmpty) {
      final ok = await confirmAction(
        context,
        title: L(
          'استبدال الخطة الحالية؟',
          'Replace the current plan?',
        ).of(context),
        body: L(
          'تحلّ تصنيفات النموذج محل ما في الشاشة، ولا يُحفظ شيء حتى تضغط «حفظ الخطة».',
          'The template replaces what is on screen; nothing is saved until you press Save.',
        ).of(context),
        confirm: L('استبدال', 'Replace').of(context),
      );
      if (!ok || !mounted) return;
    }
    final Map<String, dynamic> t;
    try {
      t = await api.planTemplate(picked);
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
      return;
    }
    if (!mounted) return;
    final applied = t.obj('applied');
    final problems = applied.strs('problems');
    if (problems.isNotEmpty) {
      showAppToast(context, problems.join('\n'));
      return;
    }
    _touch(() {
      _termTotal = applied.dblOr('termTotal') ?? _termTotal;
      _certMax = applied.dblOr('certificateMax') ?? _certMax;
      _draft
        ..clear()
        ..addAll([
          for (final cat in applied.objs('categories'))
            _fromServer(cat, cat.str('quarter')),
        ]);
    });
    final notes = applied.strs('notes');
    showAppToast(
      context,
      notes.isEmpty
          ? L(
              'طُبّق النموذج — راجعه ثم احفظ.',
              'Template applied — review and save.',
            ).of(context)
          : notes.join('\n'),
    );
  }

  Widget _scaleCard() {
    final c = context.c;
    final termChoices = <double>{_baseTotal, 100, 150, 200, _termTotal}.toList()
      ..sort();
    final certChoices = <double>{100, 150, 200, _certMax}.toList()..sort();
    Widget chips(
      List<double> values,
      double current,
      void Function(double) on,
    ) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(fmtNum(v)),
            selected: (v - current).abs() < 0.001,
            onSelected: _canEdit ? (_) => on(v) : null,
          ),
      ],
    );
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  L('علامة المادة', "The subject's marks").of(context),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              if (_canEdit)
                TextButton.icon(
                  onPressed: _fromTemplate,
                  icon: const Icon(Icons.content_copy_rounded, size: 17),
                  label: Text(L('من نموذج', 'From a template').of(context)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            L('خلال الفصل من', 'During the term, out of').of(context),
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 5),
          chips(termChoices, _termTotal, _setTermTotal),
          const SizedBox(height: 10),
          Text(
            L('على الشهادة من', 'On the certificate, out of').of(context),
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 5),
          chips(certChoices, _certMax, (v) => _touch(() => _certMax = v)),
          const SizedBox(height: 6),
          Text(
            L(
              'المادة من 200 تزن ضعف المادة من 100 في المعدل العام. العلامة على الشهادة تُقرَّب لأقرب علامة صحيحة.',
              'A subject out of 200 weighs double in the overall. Certificate marks are rounded to a whole mark.',
            ).of(context),
            style: TextStyle(fontSize: 11, height: 1.5, color: c.muted),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    return confirmAction(
      context,
      title: L('تجاهل التعديلات؟', 'Discard changes?').of(context),
      body: L(
        'لم تُحفظ الخطة بعد.',
        'The plan has not been saved.',
      ).of(context),
      confirm: L('تجاهل', 'Discard').of(context),
      danger: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmLeave();
        if (leave && context.mounted) {
          setState(() => _dirty = false);
          Navigator.of(context).pop();
        }
      },
      child: TeacherPage(
        title:
            '${L('خطة التقييم', 'Assessment plan').of(context)} — ${widget.course}',
        bottom: _canEdit
            ? Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                child: PrimaryButton(
                  label: L('حفظ الخطة', 'Save plan').of(context),
                  icon: Icons.save_rounded,
                  loading: _saving,
                  onPressed: _draft.isEmpty ? null : _save,
                ),
              )
            : null,
        body: FutureBuilder<void>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ErrorView(
                error: snap.error,
                title: L(
                  'تعذّر تحميل الخطة',
                  'Could not load the plan',
                ).of(context),
                onRetry: () => setState(() {
                  _future = _load();
                }),
              );
            }
            if (_quarters.isEmpty) {
              return EmptyState(
                icon: Icons.event_note_rounded,
                title: L(
                  'لم تُقسَّم أرباع الفصل بعد',
                  'The term has no quarters yet',
                ).of(context),
                subtitle: L(
                  'تقسيم الفصل إلى أرباع من عمل الإدارة، وبعده تُبنى الخطة.',
                  'The office divides the term into quarters first; plans are built on them.',
                ).of(context),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  L(
                    'في كل ربع تصنيفات مجموع أوزانها علامات الربع، وفي كل تصنيف امتحاناته. أسماء الامتحانات لا تتكرر في الخطة لأن العلامات تُحفظ بالاسم.',
                    'Each quarter holds categories whose weights add up to its marks; each category holds its assessments. Assessment names must be unique — marks are stored by name.',
                  ).of(context),
                  style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
                ),
                const SizedBox(height: 10),
                _scaleCard(),
                for (final q in _quarters) ..._quarter(q),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _quarter(Map<String, dynamic> q) {
    final c = context.c;
    final name = q.str('name');
    final total = _quarterTotal(name);
    final used = _used(name);
    final balanced = (used - total).abs() < 0.01;
    final cats = _draft.where((x) => x.quarter == name).toList();
    return [
      SectionLabel(
        name,
        trailing: Pill(
          '${fmtNum(used)} / ${fmtNum(total)}',
          tone: cats.isEmpty
              ? Tone.muted
              : (balanced ? Tone.success : Tone.warm),
        ),
      ),
      for (final cat in cats) _category(cat),
      if (_canEdit)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _touch(() => _draft.add(_Cat(quarter: name))),
            icon: Icon(Icons.add_rounded, size: 18, color: c.primary),
            label: Text(
              L('إضافة تصنيف', 'Add category').of(context),
              style: TextStyle(fontWeight: FontWeight.w800, color: c.primary),
            ),
          ),
        ),
    ];
  }

  Widget _category(_Cat cat) {
    final c = context.c;
    return Padding(
      key: ValueKey('cat-${cat.id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        radius: 16,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: AppTextField(
                    initialValue: cat.name,
                    enabled: _canEdit,
                    dense: true,
                    hint: L('اسم التصنيف', 'Category name').of(context),
                    onChanged: (v) => _touch(() => cat.name = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: AppTextField(
                    key: ValueKey('w-${cat.id}-$_scaleVersion'),
                    initialValue: cat.weight,
                    enabled: _canEdit,
                    dense: true,
                    number: true,
                    textAlign: TextAlign.center,
                    hint: L('العلامة', 'Marks').of(context),
                    onChanged: (v) => _touch(() => cat.weight = v),
                  ),
                ),
                if (_canEdit)
                  IconButton(
                    tooltip: L('حذف التصنيف', 'Delete category').of(context),
                    icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                    onPressed: () => _touch(() => _draft.remove(cat)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in planTypes.entries)
                  ChoiceChip(
                    label: Text(
                      t.value.of(context),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: cat.type == t.key,
                    onSelected: _canEdit
                        ? (_) => _touch(() => cat.type = t.key)
                        : null,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (final ch in cat.children)
              Padding(
                key: ValueKey('ch-${ch.id}'),
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.subdirectory_arrow_left_rounded,
                      size: 16,
                      color: c.muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 5,
                      child: AppTextField(
                        initialValue: ch.name,
                        enabled: _canEdit,
                        dense: true,
                        hint: L('اسم الامتحان', 'Assessment name').of(context),
                        onChanged: (v) => _touch(() => ch.name = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        initialValue: ch.maxScore,
                        enabled: _canEdit,
                        dense: true,
                        number: true,
                        textAlign: TextAlign.center,
                        hint: L('من', 'Out of').of(context),
                        onChanged: (v) => _touch(() => ch.maxScore = v),
                      ),
                    ),
                    if (_canEdit)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: c.muted,
                        ),
                        onPressed: () => _touch(() => cat.children.remove(ch)),
                      ),
                  ],
                ),
              ),
            if (_canEdit)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _touch(() => cat.children.add(_Child())),
                  icon: Icon(Icons.add_rounded, size: 17, color: c.primary),
                  label: Text(
                    L('إضافة امتحان', 'Add assessment').of(context),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
