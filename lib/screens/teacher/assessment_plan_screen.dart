import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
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

  Future<void> _load() async {
    final api = context.read<Api>();
    // بلا الصف: الخطة تُحفظ للمادة وحدها (كما في الويب)، وطلبها مع الصف
    // يعيد خطة فارغة فيبدو كأن ما حُفظ ضاع.
    final plan = await api.assessmentPlan(widget.course);
    _quarters = plan.objs('quarters');
    _canEdit = plan.containsKey('canEdit') ? plan.flag('canEdit') : true;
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
      final total = q.dbl('totalMarks');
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
      () =>
          api.saveAssessmentPlan(course: widget.course, categories: categories),
      success: L('تم حفظ خطة التقييم', 'Assessment plan saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok != null) Navigator.of(context).pop(true);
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
    final total = q.dbl('totalMarks');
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
