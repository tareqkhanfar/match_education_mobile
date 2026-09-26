import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// Moving a grade up at the end of the year, as on the web: choose the grade
/// and the year it is leaving, read who may move up and what stands in the
/// way of the rest, then (principal) enrol the chosen pupils in the next
/// grade for the new year. Nothing is written until «ترفيع».
class PromotionScreen extends StatefulWidget {
  const PromotionScreen({super.key});

  @override
  State<PromotionScreen> createState() => _PromotionScreenState();
}

class _PromotionScreenState extends State<PromotionScreen> {
  late Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .promotionOptions();
  String? _program;
  String? _year;
  String? _term;
  Future<Map<String, dynamic>>? _preview;
  final Set<String> _picked = {};
  bool _busy = false;

  void _load() {
    if (_program == null) return;
    setState(() {
      _picked.clear();
      _preview = context
          .read<Api>()
          .promotionPreview(
            program: _program!,
            academicYear: _year,
            academicTerm: _term,
          )
          .then((p) {
            _picked.addAll([
              for (final st in p.objs('students'))
                if (st.flag('eligible')) st.str('student'),
            ]);
            return p;
          });
    });
  }

  Future<void> _promote(
    Map<String, dynamic> opts,
    Map<String, dynamic> p,
  ) async {
    final years = opts.strs('years');
    final res = await showAppSheet<(String, String?)>(
      context,
      child: _TargetSheet(
        years: years,
        terms: opts.objs('terms'),
        nextProgram: p.str('next_program'),
        count: _picked.length,
      ),
    );
    if (res == null || !mounted) return;
    final blockedPicked = [
      for (final st in p.objs('students'))
        if (!st.flag('eligible') && _picked.contains(st.str('student'))) st,
    ];
    String? reason;
    if (blockedPicked.isNotEmpty) {
      reason = await showDialog<String>(
        context: context,
        builder: (_) => const _ReasonDialog(),
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = true);
    final done = await runAction(
      context,
      () => context.read<Api>().promote({
        'program': _program,
        'new_program': p.str('next_program'),
        'students': _picked.toList(),
        'academic_year': p.str('academic_year'),
        'academic_term': p.str('academic_term'),
        'new_academic_year': res.$1,
        'new_academic_term': ?res.$2,
        if (reason != null) 'override': 1,
        'override_reason': ?reason,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (done != null) _load();
  }

  Future<void> _repeat(Map<String, dynamic> st) async {
    final ok = await confirmAction(
      context,
      title: L(
        'يعيد ${st.str('student_name')} الصف؟',
        '${st.str('student_name')} repeats the year?',
      ).of(context),
      body: L(
        'يُسجَّل أنه يبقى في صفه نفسه العام القادم.',
        'Records that the pupil stays in the same grade.',
      ).of(context),
      confirm: L('تسجيل', 'Record').of(context),
    );
    if (!ok || !mounted) return;
    final done = await runAction(
      context,
      () => context.read<Api>().markRepeated(
        st.str('student'),
        st.str('student_group'),
      ),
    );
    if (done != null && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = context.watch<AppState>().role == Role.admin;
    return FutureBuilder<Map<String, dynamic>>(
      future: _options,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: () => setState(() {
              _options = context.read<Api>().promotionOptions();
            }),
          );
        }
        final o = snap.data!;
        _year ??= o['default_year'] as String?;
        _term ??= o['default_term'] as String?;
        final programs = o.objs('programs');
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
          children: [
            Text(
              L('الصف الذي يُرفَّع', 'Grade moving up').of(context),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final pr in programs)
                  ChoiceChip(
                    label: Text(pr.str('name')),
                    selected: _program == pr.str('id'),
                    onSelected: (_) {
                      _program = pr.str('id');
                      _load();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              L(
                'العام والفصل المنتهيان',
                'The year and term ending',
              ).of(context),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final y in o.strs('years'))
                  ChoiceChip(
                    label: Num(y),
                    selected: _year == y,
                    onSelected: (_) {
                      _year = y;
                      _term = null;
                      _load();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in o.objs('terms'))
                  if (t.str('academic_year') == _year)
                    ChoiceChip(
                      label: Text(t.str('name').bidi),
                      selected: _term == t.str('id'),
                      onSelected: (_) {
                        _term = t.str('id');
                        _load();
                      },
                    ),
              ],
            ),
            const SizedBox(height: 14),
            if (_preview == null)
              EmptyState(
                icon: Icons.trending_up_rounded,
                title: L(
                  'اختر الصف لمعاينة الترفيع',
                  'Choose a grade to preview',
                ).of(context),
              )
            else
              FutureBuilder<Map<String, dynamic>>(
                future: _preview,
                builder: (context, ps) {
                  if (ps.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (ps.hasError) {
                    return ErrorView(
                      error: ps.error,
                      title: Strings.of(context).errGeneric,
                      onRetry: _load,
                    );
                  }
                  final p = ps.data!;
                  final students = p.objs('students');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        radius: 14,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.flag('next_program_missing')
                                  ? L(
                                      'لا صف تالياً لهذا الصف — حدّده في إعدادات الصفوف.',
                                      'No next grade is set for this one.',
                                    ).of(context)
                                  : '${L('إلى', 'Into').of(context)} ${p.str('next_program')}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              L(
                                '${p.integer('eligible_count')} مؤهّل · ${p.integer('blocked_count')} عليه ملاحظات',
                                '${p.integer('eligible_count')} eligible · ${p.integer('blocked_count')} held',
                              ).of(context),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                            if (!p.flag('marks_ready'))
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${L('مواد لم تُعتمد علاماتها', 'Subjects not approved').of(context)}: ${p.strs('pending_courses').join('، ')}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.warm,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final st in students)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: AppCard(
                            radius: 13,
                            padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Checkbox(
                                  value: _picked.contains(st.str('student')),
                                  onChanged: admin
                                      ? (v) => setState(
                                          () => v == true
                                              ? _picked.add(st.str('student'))
                                              : _picked.remove(
                                                  st.str('student'),
                                                ),
                                        )
                                      : null,
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      top: 10,
                                      bottom: 6,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          st.str('student_name'),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: c.fg,
                                          ),
                                        ),
                                        Text(
                                          st.str('class_name'),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: c.muted,
                                          ),
                                        ),
                                        for (final b in st.objs('blockers'))
                                          Text(
                                            '• ${b.str('label')}${b.str('detail').isEmpty ? '' : ' — ${b.str('detail')}'}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: c.danger,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (admin && !st.flag('eligible'))
                                  TextButton(
                                    onPressed: () => _repeat(st),
                                    child: Text(
                                      L('يعيد الصف', 'Repeats').of(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (admin && !p.flag('next_program_missing')) ...[
                        const SizedBox(height: 8),
                        PrimaryButton(
                          label:
                              '${L('ترفيع المحددين', 'Promote the chosen').of(context)} (${_picked.length})',
                          icon: Icons.trending_up_rounded,
                          loading: _busy,
                          onPressed: _busy || _picked.isEmpty
                              ? null
                              : () => _promote(o, p),
                        ),
                      ],
                      if (!admin)
                        Text(
                          L(
                            'الترفيع نفسه يقوم به مدير المدرسة.',
                            'The principal carries out the promotion.',
                          ).of(context),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _TargetSheet extends StatefulWidget {
  const _TargetSheet({
    required this.years,
    required this.terms,
    required this.nextProgram,
    required this.count,
  });

  final List<String> years;
  final List<Map<String, dynamic>> terms;
  final String nextProgram;
  final int count;

  @override
  State<_TargetSheet> createState() => _TargetSheetState();
}

class _TargetSheetState extends State<_TargetSheet> {
  late String? _year = widget.years.firstOrNull;
  String? _term;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: L(
            'ترفيع ${widget.count} إلى ${widget.nextProgram}',
            'Promote ${widget.count} into ${widget.nextProgram}',
          ).of(context),
        ),
        FieldLabel(L('العام الجديد', 'New year').of(context)),
        Wrap(
          spacing: 6,
          children: [
            for (final y in widget.years)
              ChoiceChip(
                label: Num(y),
                selected: _year == y,
                onSelected: (_) => setState(() {
                  _year = y;
                  _term = null;
                }),
              ),
          ],
        ),
        FieldLabel(L('الفصل (اختياري)', 'Term (optional)').of(context)),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in widget.terms)
              if (t.str('academic_year') == _year)
                ChoiceChip(
                  label: Text(t.str('name').bidi),
                  selected: _term == t.str('id'),
                  onSelected: (_) => setState(() => _term = t.str('id')),
                ),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _year == null
              ? null
              : () => Navigator.of(context).pop((_year!, _term)),
          child: Text(L('ترفيع', 'Promote').of(context)),
        ),
      ],
    );
  }
}

/// Promoting a pupil the checks held back needs a reason on record.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog();

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        L('ترفيع رغم الملاحظات', 'Promote despite the checks').of(context),
      ),
      content: TextField(
        controller: _c,
        maxLines: 3,
        autofocus: true,
        decoration: InputDecoration(
          hintText: L(
            'سبب الاستثناء (يُحفظ في السجل)',
            'Why (kept on record)',
          ).of(context),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(Strings.of(context).cancel),
        ),
        FilledButton(
          onPressed: () {
            if (_c.text.trim().isNotEmpty) {
              Navigator.of(context).pop(_c.text.trim());
            }
          },
          child: Text(L('متابعة', 'Continue').of(context)),
        ),
      ],
    );
  }
}
