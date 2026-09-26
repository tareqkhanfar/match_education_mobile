import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show stripHtml;
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/server_file.dart';
import '../../widgets/teacher_kit.dart';
import 'assignment_form_screen.dart';
import '../../widgets/class_picker.dart';
import '../../widgets/bidi_text.dart';

/// واجبات المعلّم: ما وضعه هو، مع تقدّم التسليم في كل منها.
class TeacherAssignmentsScreen extends StatefulWidget {
  const TeacherAssignmentsScreen({super.key});

  @override
  State<TeacherAssignmentsScreen> createState() =>
      _TeacherAssignmentsScreenState();
}

class _TeacherAssignmentsScreenState extends State<TeacherAssignmentsScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  late String? _group = ClassFocus.of(context);

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<Api>().teacherAssignments();

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _create() async {
    final created = await pushPage<bool>(
      context,
      AssignmentFormScreen(initialGroup: _group),
    );
    if (created == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          final header = <Widget>[
            const ReadOnlyPeriodBanner(),
            PrimaryButton(
              label: L('واجب جديد', 'New homework').of(context),
              icon: Icons.add_rounded,
              onPressed: writable ? _create : null,
            ),
            const SizedBox(height: 12),
          ];
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                ...header,
                const Skeleton(height: 120, radius: 18),
                const SizedBox(height: 10),
                const Skeleton(height: 120, radius: 18),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                ...header,
                ErrorView(
                  error: snap.error,
                  title: L(
                    'تعذّر تحميل الواجبات',
                    'Could not load homework',
                  ).of(context),
                  onRetry: _reload,
                ),
              ],
            );
          }
          final all = snap.data ?? const [];
          final groups = {
            for (final a in all) a.str('student_group'),
            ?_group,
          }.where((g) => g.isNotEmpty).toList()..sort();
          final shown = _group == null
              ? all
              : all.where((a) => a.str('student_group') == _group).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              ...header,
              if (groups.length > 1)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(
                            L('كل الشعب', 'All sections').of(context),
                          ),
                          selected: _group == null,
                          onSelected: (_) => setState(() => _group = null),
                        ),
                      ),
                      for (final g in groups)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            label: Text(g),
                            selected: _group == g,
                            onSelected: (_) => setState(() => _group = g),
                          ),
                        ),
                    ],
                  ),
                ),
              if (shown.isEmpty)
                EmptyState(
                  icon: Icons.assignment_rounded,
                  title: L('لا واجبات بعد', 'No homework yet').of(context),
                  subtitle: L(
                    'الواجبات التي تضعها لشعبك تظهر هنا مع تقدّم التسليم.',
                    'Homework you set appears here with its progress.',
                  ).of(context),
                ),
              for (final a in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _AssignmentCard(
                    data: a,
                    onTap: () async {
                      await pushPage<void>(
                        context,
                        AssignmentGradingScreen(
                          assignmentId: a.str('id'),
                          title: a.str('title'),
                        ),
                      );
                      if (mounted) _reload();
                    },
                  ),
                ),
              if (shown.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    L(
                      'اضغط على الواجب لرصد العلامات والرد على الاستفسارات.',
                      'Tap homework to mark it and answer questions.',
                    ).of(context),
                    textAlign: TextAlign.center,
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

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({required this.data, required this.onTap});

  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = data.integer('total');
    final submitted = data.integer('submitted');
    final status = data.str('status_raw');
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.str('title'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${data.str('subject')} · ${data.str('student_group')}',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              Pill(
                data.str('status', status),
                tone: status == 'Open'
                    ? Tone.info
                    : status == 'Closed'
                    ? Tone.muted
                    : Tone.warm,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.event_rounded, size: 15, color: c.muted),
              const SizedBox(width: 5),
              Num(
                data.str('due'),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
              const Spacer(),
              Text(
                L('التسليم', 'Handed in').of(context),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
              const SizedBox(width: 6),
              Num(
                '$submitted/$total',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Meter(value: total == 0 ? 0 : submitted / total, color: c.success),
        ],
      ),
    );
  }
}

/// ورقة تصحيح الواجب: صفّ لكل طالب وُضع له، سلّم أم لا — «لم يُسلّم» أهم
/// الحالات هنا، ولا سجلّ لها يُعرض منه.
class AssignmentGradingScreen extends StatefulWidget {
  const AssignmentGradingScreen({
    super.key,
    required this.assignmentId,
    required this.title,
  });

  final String assignmentId;
  final String title;

  @override
  State<AssignmentGradingScreen> createState() =>
      _AssignmentGradingScreenState();
}

class _AssignmentGradingScreenState extends State<AssignmentGradingScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  String? _group;
  int _tab = 0; // 0 marks, 1 questions
  final Map<String, Map<String, String>> _draft = {};
  String? _expanded;
  bool _saving = false;

  Future<Map<String, dynamic>> _load() => context.read<Api>().gradingSheet(
    widget.assignmentId,
    studentGroup: _group,
  );

  void _reload() => setState(() {
    _future = _load();
  });

  String? _problem(String raw, double max) {
    if (raw.trim().isEmpty) return null;
    final v = parseNumber(raw);
    final ar = Strings.of(context).isArabic;
    if (v == null) return ar ? 'ليست رقماً' : 'Not a number';
    if (v < 0) return ar ? 'سالبة' : 'Negative';
    if (v > max) return ar ? 'أكبر من ${fmtNum(max)}' : 'Over ${fmtNum(max)}';
    return null;
  }

  Future<void> _save(double max) async {
    final rows = <String, Map<String, dynamic>>{};
    for (final e in _draft.entries) {
      final score = e.value['score'];
      if (score != null && _problem(score, max) != null) {
        showAppToast(context, '${_problem(score, max)}');
        return;
      }
      final row = <String, dynamic>{};
      if (score != null && score.trim().isNotEmpty) {
        row['score'] = parseNumber(score);
      }
      if (e.value.containsKey('teacher_note')) {
        row['teacher_note'] = e.value['teacher_note'];
      }
      if (row.isNotEmpty) rows[e.key] = row;
    }
    if (rows.isEmpty) {
      showAppToast(
        context,
        L('لا تغييرات لحفظها', 'Nothing to save').of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveGrades(widget.assignmentId, rows),
      success: L('تم حفظ التصحيح', 'Marks saved').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) {
        _draft.clear();
        _future = _load();
      }
    });
  }

  Future<void> _menu(Map<String, dynamic> info) async {
    final api = context.read<Api>();
    final published = info.flag('solution_published');
    final choice = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: info.str('title')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.edit_rounded, color: context.c.primary),
            title: Text(L('تعديل الواجب', 'Edit homework').of(context)),
            onTap: () => Navigator.of(context).pop('edit'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              published
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: context.c.primary,
            ),
            title: Text(
              published
                  ? L('إخفاء الحل عن الطلاب', 'Hide the answer').of(context)
                  : L(
                      'إظهار الحل للطلاب',
                      'Show the answer to pupils',
                    ).of(context),
            ),
            onTap: () => Navigator.of(context).pop('solution'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.move_down_rounded, color: context.c.primary),
            title: Text(
              L(
                'ترحيل العلامات إلى خطة التقييم',
                'Transfer marks to the plan',
              ).of(context),
            ),
            subtitle: Text(
              L(
                'إلى امتحان في ورقة العلامات',
                'Into an assessment on the mark sheet',
              ).of(context),
            ),
            onTap: () => Navigator.of(context).pop('transfer'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'edit':
        final saved = await pushPage<bool>(
          context,
          AssignmentFormScreen(assignmentId: widget.assignmentId),
        );
        if (saved == true && mounted) _reload();
      case 'solution':
        final res = await runAction(
          context,
          () => api.publishSolution(widget.assignmentId, published: !published),
          success: published
              ? L('تم إخفاء الحل', 'Answer hidden').of(context)
              : L(
                  'أصبح الحل ظاهراً للطلاب',
                  'Answer visible to pupils',
                ).of(context),
        );
        if (res != null && mounted) _reload();
      case 'transfer':
        await showAppSheet<void>(
          context,
          child: _TransferSheet(
            assignment: widget.assignmentId,
            studentGroup: info.str('student_group'),
            course: info.str('course'),
            maxScore: info.dbl('maximum_score', 100),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        final data = snap.data ?? const <String, dynamic>{};
        final info = data.obj('assignment');
        final max = info.dbl('maximum_score', 100);
        final writable = context.watch<AppState>().periodWritable;
        return TeacherPage(
          title: info.str('title', widget.title),
          actions: [
            if (snap.hasData && writable)
              IconButton(
                icon: Icon(Icons.more_vert_rounded, color: context.c.muted),
                onPressed: () => _menu(info),
              ),
          ],
          bottom: _tab == 0 && _draft.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(_draft.clear),
                        child: Text(L('تراجع', 'Discard').of(context)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PrimaryButton(
                          label: Strings.of(context).isArabic
                              ? 'حفظ (${_draft.length})'
                              : 'Save (${_draft.length})',
                          icon: Icons.save_rounded,
                          loading: _saving,
                          onPressed: writable ? () => _save(max) : null,
                        ),
                      ),
                    ],
                  ),
                )
              : null,
          body: () {
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ErrorView(
                error: snap.error,
                title: L(
                  'تعذّر تحميل التسليمات',
                  'Could not load submissions',
                ).of(context),
                onRetry: _reload,
              );
            }
            return _body(data, info, max);
          }(),
        );
      },
    );
  }

  Widget _body(
    Map<String, dynamic> data,
    Map<String, dynamic> info,
    double max,
  ) {
    final c = context.c;
    final summary = data.obj('summary');
    final groups = data.objs('groups');
    final students = data.objs('students');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              '${L('من', 'Out of').of(context)} ${fmtNum(max)}',
              tone: Tone.info,
            ),
            Pill(
              '${L('سلّم', 'Handed in').of(context)} ${summary.integer('submitted')}/${summary.integer('total')}',
              tone: Tone.success,
            ),
            Pill(
              '${L('صُحّح', 'Marked').of(context)} ${summary.integer('graded')}',
              tone: Tone.primary,
            ),
            if (summary.integer('missing') > 0)
              Pill(
                '${L('لم يسلّم', 'Missing').of(context)} ${summary.integer('missing')}',
                tone: Tone.danger,
              ),
            if (summary.integer('late') > 0)
              Pill(
                '${L('متأخر', 'Late').of(context)} ${summary.integer('late')}',
                tone: Tone.warm,
              ),
            if (info.flag('solution_published'))
              Pill(
                L('الحل ظاهر', 'Answer shown').of(context),
                tone: Tone.success,
              ),
            if (info.flag('is_draft'))
              Pill(L('مسودة', 'Draft').of(context), tone: Tone.muted),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final (i, label) in [
              (0, L('العلامات', 'Marks')),
              (1, L('الاستفسارات', 'Questions')),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(label.of(context)),
                  selected: _tab == i,
                  onSelected: (_) => setState(() => _tab = i),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_tab == 1)
          _QuestionsTab(assignment: widget.assignmentId)
        else ...[
          if (groups.length > 1)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(L('كل الشعب', 'All sections').of(context)),
                  selected: _group == null,
                  onSelected: (_) => setState(() {
                    _group = null;
                    _future = _load();
                  }),
                ),
                for (final g in groups)
                  ChoiceChip(
                    label: Text(g.str('name', g.str('id'))),
                    selected: _group == g.str('id'),
                    onSelected: (_) => setState(() {
                      _group = g.str('id');
                      _future = _load();
                    }),
                  ),
              ],
            ),
          if (students.isEmpty)
            EmptyState(
              icon: Icons.groups_rounded,
              title: L('لا طلاب', 'No students').of(context),
            ),
          for (final r in students) _studentRow(r, max),
          if (students.isNotEmpty)
            Text(
              L(
                'الملاحظة يراها الطالب مع علامته.',
                'The note is shown to the pupil with the mark.',
              ).of(context),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
        ],
      ],
    );
  }

  Widget _studentRow(Map<String, dynamic> r, double max) {
    final c = context.c;
    final id = r.str('student');
    final draft = _draft[id] ?? const <String, String>{};
    final score =
        draft['score'] ??
        (r.dblOr('score') == null ? '' : fmtNum(r.dblOr('score')));
    final note = draft['teacher_note'] ?? r.str('teacher_note');
    final status = r.str('status');
    final problem = _problem(score, max);
    final open = _expanded == id;
    final tone = status.contains('مُصحّح') || status.contains('صحح')
        ? Tone.success
        : status.contains('متأخر')
        ? Tone.warm
        : status.contains('سُلّم') || status.contains('سلم')
        ? Tone.info
        : Tone.danger;
    return Padding(
      key: ValueKey('asg-$id'),
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: 15,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        borderColor: problem != null ? c.danger : null,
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
                        r.str('name'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          Pill(
                            status.isEmpty
                                ? L('لم يسلّم', 'Missing').of(context)
                                : status,
                            tone: tone,
                          ),
                          if (r.strOr('viewed_on') != null)
                            Pill(
                              L('اطّلع الطالب', 'Pupil viewed').of(context),
                              tone: Tone.muted,
                            ),
                          if (r.strOr('guardian_viewed_on') != null)
                            Pill(
                              L(
                                'اطّلع وليّ الأمر',
                                'Guardian viewed',
                              ).of(context),
                              tone: Tone.muted,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 92,
                  child: AppTextField(
                    key: ValueKey('score-$id-${r.dblOr('score')}'),
                    initialValue: score,
                    number: true,
                    dense: true,
                    textAlign: TextAlign.center,
                    hint: '—',
                    suffix: '/${fmtNum(max)}',
                    onChanged: (v) => setState(
                      () => _draft.putIfAbsent(id, () => {})['score'] = v,
                    ),
                  ),
                ),
              ],
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  problem,
                  style: TextStyle(fontSize: 11.5, color: c.danger),
                ),
              ),
            const SizedBox(height: 8),
            AppTextField(
              key: ValueKey('note-$id-${r.str('teacher_note')}'),
              initialValue: note,
              dense: true,
              hint: L(
                'ملاحظة يراها الطالب',
                'A note the pupil sees',
              ).of(context),
              onChanged: (v) => setState(
                () => _draft.putIfAbsent(id, () => {})['teacher_note'] = v,
              ),
            ),
            if (r.strOr('submission') != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(() => _expanded = open ? null : id),
                  icon: Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    L('ما سلّمه الطالب', 'What was handed in').of(context),
                  ),
                ),
              ),
            if (open) ...[
              if (r.strOr('submitted_on') != null)
                Text(
                  '${L('سُلّم في', 'Handed in').of(context)} ${r.str('submitted_on').substring(0, r.str('submitted_on').length.clamp(0, 16))}${r.flag('is_late') ? ' · ${L('متأخر', 'late').of(context)}' : ''}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              if (stripHtml(r.str('content')).isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    stripHtml(r.str('content')),
                    style: TextStyle(fontSize: 12.5, height: 1.6, color: c.fg),
                  ),
                ),
              ],
              for (final f in r.objs('files'))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.attach_file_rounded, color: c.primary),
                  title: Text(
                    f.str('file_name', f.str('file_url').split('/').last),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  onTap: () => openServerFile(
                    context,
                    f.str('file_url'),
                    name: f.strOr('file_name'),
                  ),
                ),
              if (r.strOr('feedback') != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${L('ملاحظة سابقة', 'Earlier feedback').of(context)}: ${r.str('feedback')}',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// استفسارات الطلاب عن الواجب والرد عليها.
class _QuestionsTab extends StatefulWidget {
  const _QuestionsTab({required this.assignment});

  final String assignment;

  @override
  State<_QuestionsTab> createState() => _QuestionsTabState();
}

class _QuestionsTabState extends State<_QuestionsTab> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .assignmentQuestionsFor(widget.assignment);

  Future<void> _reply(Map<String, dynamic> q) async {
    final result = await showAppSheet<(String, bool)>(
      context,
      child: _ReplySheet(question: q.str('body')),
    );
    if (result == null || !mounted) return;
    final api = context.read<Api>();
    final ok = await runAction(
      context,
      () => api.answerAssignmentQuestion(
        question: q.str('id'),
        answer: result.$1,
        public: result.$2,
      ),
      success: L('تم إرسال الرد', 'Reply sent').of(context),
    );
    if (ok != null && mounted) {
      setState(() {
        _future = context.read<Api>().assignmentQuestionsFor(widget.assignment);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
          );
        }
        final questions = (snap.data ?? const {}).objs('questions');
        if (questions.isEmpty) {
          return EmptyState(
            icon: Icons.question_answer_rounded,
            title: L('لا استفسارات', 'No questions').of(context),
          );
        }
        return Column(
          children: [
            for (final q in questions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  radius: 15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.str('student_name', L('طالب', 'A pupil').of(context)),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        q.str('body'),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.6,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (q.strOr('answer') != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: c.tone(Tone.success).$1,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            q.str('answer'),
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.6,
                              color: c.fg,
                            ),
                          ),
                        )
                      else
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _reply(q),
                            icon: const Icon(Icons.reply_rounded, size: 18),
                            label: Text(L('رد', 'Reply').of(context)),
                          ),
                        ),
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

class _ReplySheet extends StatefulWidget {
  const _ReplySheet({required this.question});

  final String question;

  @override
  State<_ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends State<_ReplySheet> {
  final _text = TextEditingController();
  bool _public = true;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('الرد على الاستفسار', 'Reply').of(context)),
        const SizedBox(height: 8),
        Text(
          widget.question,
          style: TextStyle(fontSize: 13, color: c.muted, height: 1.6),
        ),
        const SizedBox(height: 10),
        AppTextField(
          controller: _text,
          lines: 4,
          hint: L('نص الرد', 'Your answer').of(context),
        ),
        SwitchRow(
          title: L(
            'يراه كل طلاب الشعبة',
            'Visible to the whole section',
          ).of(context),
          subtitle: L(
            'وإلا يصل للسائل وحده',
            'Otherwise only the asker sees it',
          ).of(context),
          value: _public,
          onChanged: (v) => setState(() => _public = v),
        ),
        const SizedBox(height: 8),
        PrimaryButton(
          label: L('إرسال', 'Send').of(context),
          icon: Icons.send_rounded,
          onPressed: () {
            if (_text.text.trim().isEmpty) {
              showAppToast(
                context,
                L('اكتب نص الرد', 'Write your answer').of(context),
              );
              return;
            }
            Navigator.of(context).pop((_text.text.trim(), _public));
          },
        ),
      ],
    );
  }
}

/// ترحيل علامات الواجب إلى امتحان في خطة التقييم.
class _TransferSheet extends StatefulWidget {
  const _TransferSheet({
    required this.assignment,
    required this.studentGroup,
    required this.course,
    required this.maxScore,
  });

  final String assignment;
  final String studentGroup;
  final String course;
  final double maxScore;

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .planComponents(widget.studentGroup, widget.course);
  String? _picked;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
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
          final components = (snap.data ?? const {}).objs('components');
          final target = components
              .where((x) => x.str('component_name') == _picked)
              .firstOrNull;
          final converting =
              target != null &&
              (target.dbl('max_score') - widget.maxScore).abs() > 0.001;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: L(
                  'ترحيل العلامات إلى الخطة',
                  'Transfer marks',
                ).of(context),
              ),
              const SizedBox(height: 6),
              if (components.isEmpty)
                EmptyState(
                  icon: Icons.account_tree_rounded,
                  title: L(
                    'لا خطة تقييم لهذه المادة',
                    'This subject has no plan',
                  ).of(context),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final comp in components)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _picked == comp.str('component_name')
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: _picked == comp.str('component_name')
                              ? c.primary
                              : c.muted,
                        ),
                        title: Text(
                          comp.str('component_name'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                        subtitle: Text(
                          [
                            comp.strOr('quarter'),
                            comp.strOr('category'),
                            '${L('من', 'out of').of(context)} ${fmtNum(comp.dblOr('max_score'))}',
                          ].whereType<String>().join(' · ').bidi,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                        onTap: () => setState(
                          () => _picked = comp.str('component_name'),
                        ),
                      ),
                  ],
                ),
              ),
              if (converting)
                Text(
                  Strings.of(context).isArabic
                      ? 'ستُحوَّل العلامات من ${fmtNum(widget.maxScore)} إلى ${fmtNum(target.dblOr('max_score'))}.'
                      : 'Marks will be rescaled from ${fmtNum(widget.maxScore)} to ${fmtNum(target.dblOr('max_score'))}.',
                  style: TextStyle(fontSize: 12, color: c.warm),
                ),
              if (components.isNotEmpty) ...[
                const SizedBox(height: 10),
                PrimaryButton(
                  label: L('ترحيل', 'Transfer').of(context),
                  icon: Icons.move_down_rounded,
                  loading: _busy,
                  onPressed: _picked == null
                      ? null
                      : () async {
                          setState(() => _busy = true);
                          final api = context.read<Api>();
                          final res = await runAction(
                            context,
                            () => api.transferAssignmentMarks(
                              assignment: widget.assignment,
                              componentName: _picked!,
                            ),
                            success: L(
                              'تم ترحيل العلامات',
                              'Marks transferred',
                            ).of(context),
                          );
                          if (!context.mounted) return;
                          setState(() => _busy = false);
                          if (res != null) Navigator.of(context).pop();
                        },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
