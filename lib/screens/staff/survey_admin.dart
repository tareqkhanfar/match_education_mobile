import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

const _audiences = {
  'All': L('الجميع', 'Everyone'),
  'Students': L('الطلاب', 'Pupils'),
  'Parents': L('أولياء الأمور', 'Parents'),
  'Teachers': L('المعلمون', 'Teachers'),
};
const _statuses = {
  'Draft': L('مسودة', 'Draft'),
  'Open': L('مفتوح', 'Open'),
  'Closed': L('مغلق', 'Closed'),
};
const _types = {
  'Rating': L('تقييم بالنجوم', 'Star rating'),
  'Single Choice': L('اختيار واحد', 'Single choice'),
  'Multiple Choice': L('اختيار متعدد', 'Multiple choice'),
  'YesNo': L('نعم / لا', 'Yes / no'),
  'Text': L('إجابة نصية', 'Text'),
};

/// What the office may do with a survey: pops 'results', 'edit', 'open',
/// 'close' or 'delete'.
Future<void> surveyOfficeActions(
  BuildContext context,
  SurveyRow survey, {
  required VoidCallback onChanged,
}) async {
  final action = await showAppSheet<String>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: survey.title),
        ListTile(
          leading: const Icon(Icons.bar_chart_rounded),
          title: Text(
            '${L('النتائج', 'Results').of(context)} (${survey.responses})',
          ),
          onTap: () => Navigator.of(context).pop('results'),
        ),
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: Text(L('تعديل', 'Edit').of(context)),
          onTap: () => Navigator.of(context).pop('edit'),
        ),
        if (survey.status != 'Open')
          ListTile(
            leading: const Icon(Icons.play_circle_outline_rounded),
            title: Text(L('فتح الاستبيان', 'Open the survey').of(context)),
            onTap: () => Navigator.of(context).pop('open'),
          )
        else
          ListTile(
            leading: const Icon(Icons.stop_circle_outlined),
            title: Text(L('إغلاق الاستبيان', 'Close the survey').of(context)),
            onTap: () => Navigator.of(context).pop('close'),
          ),
        ListTile(
          leading: Icon(Icons.delete_outline_rounded, color: context.c.danger),
          title: Text(
            L('حذف', 'Delete').of(context),
            style: TextStyle(color: context.c.danger),
          ),
          onTap: () => Navigator.of(context).pop('delete'),
        ),
      ],
    ),
  );
  if (action == null || !context.mounted) return;
  final api = context.read<Api>();
  switch (action) {
    case 'results':
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SurveyResultsScreen(survey: survey),
        ),
      );
    case 'edit':
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => SurveyFormScreen(row: survey)),
      );
      if (saved == true) onChanged();
    case 'open' || 'close':
      final res = await runAction(
        context,
        () => api.saveSurvey({
          'id': survey.id,
          'status': action == 'open' ? 'Open' : 'Closed',
        }),
      );
      if (res != null) onChanged();
    case 'delete':
      final ok = await confirmAction(
        context,
        title: L('حذف الاستبيان؟', 'Delete the survey?').of(context),
        body: L(
          'إن وصلته إجابات فالأنسب إغلاقه بدل حذفه.',
          'If it has answers, close it instead.',
        ).of(context),
        confirm: L('حذف', 'Delete').of(context),
        danger: true,
      );
      if (!ok || !context.mounted) return;
      final res = await runAction(context, () => api.deleteSurvey(survey.id));
      if (res != null) onChanged();
  }
}

class _Q {
  _Q({
    this.text = '',
    this.type = 'Rating',
    this.required = true,
    this.options = '',
    this.scaleMax = 5,
  });
  String text;
  String type;
  bool required;
  String options;
  int scaleMax;
}

/// A new survey, or one edited. Once anyone has answered, the questions are
/// fixed (the server refuses to change them); the rest may still change.
class SurveyFormScreen extends StatefulWidget {
  const SurveyFormScreen({super.key, this.row});

  final SurveyRow? row;

  @override
  State<SurveyFormScreen> createState() => _SurveyFormScreenState();
}

class _SurveyFormScreenState extends State<SurveyFormScreen> {
  late final _title = TextEditingController(text: widget.row?.title ?? '');
  late final _intro = TextEditingController(text: widget.row?.intro ?? '');
  late final _opens = TextEditingController(text: widget.row?.opensOn ?? '');
  late final _closes = TextEditingController(text: widget.row?.closesOn ?? '');
  late String _audience = (widget.row?.audience ?? '').isNotEmpty
      ? widget.row!.audience
      : 'All';
  late String _status = (widget.row?.status ?? '').isNotEmpty
      ? widget.row!.status
      : 'Draft';
  late bool _anonymous = widget.row?.anonymous ?? true;
  final List<_Q> _questions = [];
  late final bool _locked = (widget.row?.responses ?? 0) > 0;
  late Future<void> _ready = _load();
  bool _saving = false;
  int _version = 0;

  Future<void> _load() async {
    if (widget.row == null) {
      _questions.add(_Q());
      return;
    }
    final d = await context.read<Api>().surveyForEdit(widget.row!.id);
    _questions
      ..clear()
      ..addAll([
        for (final q in d.objs('questions'))
          _Q(
            text: q.str('question_text'),
            type: _types.containsKey(q.str('question_type'))
                ? q.str('question_type')
                : 'Rating',
            required: q.flag('required'),
            options: q.strs('options').join('\n'),
            scaleMax: q.integer('scale_max', 5),
          ),
      ]);
  }

  @override
  void dispose() {
    for (final x in [_title, _intro, _opens, _closes]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      showAppToast(
        context,
        L('العنوان مطلوب', 'A title is required').of(context),
      );
      return;
    }
    final payload = {
      if (widget.row != null) 'id': widget.row!.id,
      'title': _title.text.trim(),
      'intro': _intro.text.trim(),
      'audience': _audience,
      'status': _status,
      'anonymous': _anonymous ? 1 : 0,
      'opens_on': _opens.text.trim().isEmpty ? null : _opens.text.trim(),
      'closes_on': _closes.text.trim().isEmpty ? null : _closes.text.trim(),
      if (!_locked)
        'questions': [
          for (final q in _questions)
            if (q.text.trim().isNotEmpty)
              {
                'question_text': q.text.trim(),
                'question_type': q.type,
                'required': q.required ? 1 : 0,
                'options': q.options
                    .split(RegExp(r'[\n,،]'))
                    .map((o) => o.trim())
                    .where((o) => o.isNotEmpty)
                    .toList(),
                'scale_max': q.scaleMax,
              },
        ],
    };
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveSurvey(payload),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  Widget _chips(
    Map<String, L> options,
    String value,
    void Function(String) on,
  ) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final e in options.entries)
        ChoiceChip(
          label: Text(e.value.of(context)),
          selected: value == e.key,
          onSelected: (_) => setState(() => on(e.key)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.row == null
          ? L('استبيان جديد', 'New survey').of(context)
          : L('تعديل الاستبيان', 'Edit survey').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: FutureBuilder<void>(
        future: _ready,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: Strings.of(context).errGeneric,
              onRetry: () => setState(() {
                _ready = _load();
              }),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
            children: [
              FieldLabel(L('العنوان', 'Title').of(context)),
              AppTextField(controller: _title),
              FieldLabel(L('مقدمة', 'Introduction').of(context)),
              AppTextField(controller: _intro, lines: 3),
              FieldLabel(L('لمن', 'For').of(context)),
              _chips(_audiences, _audience, (v) => _audience = v),
              FieldLabel(L('الحالة', 'Status').of(context)),
              _chips(_statuses, _status, (v) => _status = v),
              FieldLabel(L('يفتح في', 'Opens on').of(context)),
              AppTextField(controller: _opens, hint: 'YYYY-MM-DD'),
              FieldLabel(L('يغلق في', 'Closes on').of(context)),
              AppTextField(controller: _closes, hint: 'YYYY-MM-DD'),
              const SizedBox(height: 8),
              SwitchRow(
                title: L('بلا أسماء', 'Anonymous').of(context),
                subtitle: L(
                  'لا يُسجَّل من أجاب.',
                  'Who answered is not recorded.',
                ).of(context),
                value: _anonymous,
                onChanged: (v) => setState(() => _anonymous = v),
              ),
              SectionLabel(L('الأسئلة', 'Questions').of(context)),
              if (_locked)
                Text(
                  L(
                    'وصلت إجابات — لا يمكن تعديل الأسئلة الآن.',
                    'Answers have arrived — the questions are fixed.',
                  ).of(context),
                  style: TextStyle(fontSize: 12, color: c.warm),
                ),
              for (var i = 0; i < _questions.length; i++) _question(i),
              if (!_locked)
                TextButton.icon(
                  onPressed: () => setState(() => _questions.add(_Q())),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(L('إضافة سؤال', 'Add a question').of(context)),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _question(int i) {
    final q = _questions[i];
    final choice = q.type == 'Single Choice' || q.type == 'Multiple Choice';
    return Padding(
      key: ValueKey('q-$i-$_version'),
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    initialValue: q.text,
                    enabled: !_locked,
                    hint: '${L('السؤال', 'Question').of(context)} ${i + 1}',
                    onChanged: (v) => q.text = v,
                  ),
                ),
                if (!_locked && _questions.length > 1)
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: context.c.muted),
                    onPressed: () => setState(() {
                      _questions.removeAt(i);
                      _version++;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            IgnorePointer(
              ignoring: _locked,
              child: _chips(_types, q.type, (v) => q.type = v),
            ),
            if (choice) ...[
              const SizedBox(height: 6),
              AppTextField(
                initialValue: q.options,
                enabled: !_locked,
                lines: 3,
                hint: L(
                  'الخيارات — كل خيار في سطر',
                  'Options — one per line',
                ).of(context),
                onChanged: (v) => q.options = v,
              ),
            ],
            Row(
              children: [
                Checkbox(
                  value: q.required,
                  onChanged: _locked
                      ? null
                      : (v) => setState(() => q.required = v ?? true),
                ),
                Text(L('إجباري', 'Required').of(context)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Results, question by question: stars with their spread, choices with
/// their share, and the written answers.
class SurveyResultsScreen extends StatelessWidget {
  const SurveyResultsScreen({super.key, required this.survey});

  final SurveyRow survey;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: survey.title,
      body: FutureBuilder<Map<String, dynamic>>(
        future: context.read<Api>().surveyResults(survey.id),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: Strings.of(context).errGeneric,
            );
          }
          final d = snap.data!;
          final total = d.obj('summary').integer('responses');
          final qs = d.objs('questions');
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 26),
            children: [
              AppCard(
                radius: 16,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.how_to_vote_rounded, color: c.primary),
                    const SizedBox(width: 10),
                    Text(
                      L('عدد الإجابات', 'Responses').of(context),
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                    const Spacer(),
                    Num(
                      '$total',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
              ),
              if (total == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: EmptyState(
                    icon: Icons.inbox_rounded,
                    title: L('لا إجابات بعد', 'No answers yet').of(context),
                  ),
                ),
              for (final q in qs) ...[
                const SizedBox(height: 12),
                AppCard(
                  radius: 16,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.str('question'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${q.str('type_label')} · ${L('أجاب', 'answered').of(context)} ${q.integer('answered')}',
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                      const SizedBox(height: 10),
                      if (q.str('type') == 'Rating') ...[
                        // Plain text, not Num: «4.25 من 5» is an Arabic
                        // phrase and must run right to left.
                        Text(
                          L(
                            '${fmtNum(q.dblOr('average'))} من ${q.integer('scale_max', 5)}',
                            '${fmtNum(q.dblOr('average'))} / ${q.integer('scale_max', 5)}',
                          ).of(context),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final b in q.objs('distribution'))
                          _bar(
                            context,
                            '${b.integer('value')}',
                            star: true,
                            b.integer('count'),
                            q.integer('answered'),
                          ),
                      ] else if (q.str('type') == 'Text') ...[
                        for (final a in q.strs('responses'))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '• $a',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.5,
                                color: c.fg,
                              ),
                            ),
                          ),
                      ] else
                        for (final o in q.objs('options'))
                          _bar(
                            context,
                            o.str('option'),
                            o.integer('count'),
                            q.integer('answered'),
                            percent: o.dblOr('percent'),
                          ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    String label,
    int count,
    int total, {
    double? percent,
    bool star = false,
  }) {
    final c = context.c;
    final share = percent != null
        ? percent / 100
        : (total == 0 ? 0.0 : count / total);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Row(
              children: [
                if (star) ...[
                  Icon(Icons.star_rounded, size: 14, color: c.warm),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.fg),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Meter(value: share.clamp(0, 1).toDouble(), color: c.primary),
          ),
          const SizedBox(width: 8),
          Num('$count', style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }
}
