import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/class_picker.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/teacher_kit.dart';
import 'marks_screen.dart';
import '../../widgets/bidi_text.dart';

extension TermApi on Api {
  /// `{rows: [{student_group, course, status, status_label, students,
  /// entered, complete, review_notes}], academic_term}`.
  Future<Map<String, dynamic>> mySubmissions() async =>
      asMap(await client.get<dynamic>('gradeflow.my_submissions'));

  Future<Map<String, dynamic>> submitTerm(String group, String course) async =>
      asMap(
        await client.post<dynamic>('gradeflow.submit_term', {
          'student_group': group,
          'course': course,
        }),
      );

  /// علامات شعبة في مادة: `{components, rows: [{student_name, marks, final,
  /// grade, label}], stats}`.
  Future<Map<String, dynamic>> subjectOverview(
    String group,
    String course,
  ) async => asMap(
    await client.get<dynamic>('gradebook.subject_overview', {
      'student_group': group,
      'course': course,
    }),
  );
}

(Tone, IconData) _state(String status) => switch (status) {
  'Submitted' => (Tone.info, Icons.send_rounded),
  'Returned' => (Tone.warm, Icons.undo_rounded),
  'Approved' => (Tone.primary, Icons.verified_rounded),
  'Published' => (Tone.success, Icons.done_all_rounded),
  _ => (Tone.muted, Icons.edit_note_rounded),
};

const _statusEn = {
  'Draft': 'Being entered',
  'Submitted': 'Handed in',
  'Returned': 'Returned to you',
  'Approved': 'Approved',
  'Published': 'Published',
};

/// ترحيل علامات الفصل: ما تدين به كل شعبة ومادة، ثم تسليمها للإدارة.
///
/// بعد الترحيل لا تُعدّل العلامات إلا إن أعادتها الإدارة، فالزر لا يعمل قبل
/// اكتمال الإدخال، ويسأل قبل الإرسال.
class TeacherTermScreen extends StatefulWidget {
  const TeacherTermScreen({super.key});

  @override
  State<TeacherTermScreen> createState() => _TeacherTermScreenState();
}

class _TeacherTermScreenState extends State<TeacherTermScreen> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() => context.read<Api>().mySubmissions();

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _submit(Map<String, dynamic> r) async {
    final ok = await confirmAction(
      context,
      title: L(
        'ترحيل علامات ${r.str('course')}؟',
        'Hand in the ${r.str('course')} marks?',
      ).of(context),
      body: L(
        'بعد الترحيل لن تتمكن من تعديل العلامات إلا إذا أعادتها الإدارة إليك.',
        'After this you cannot change the marks unless the office returns them.',
      ).of(context),
      confirm: L('ترحيل للإدارة', 'Hand in').of(context),
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.submitTerm(r.str('student_group'), r.str('course')),
    );
    if (res != null && mounted) _reload();
  }

  Future<void> _enterMarks(Map<String, dynamic> r) async {
    preselectClass(r.str('student_group'), r.str('course'));
    await pushPage<void>(
      context,
      TeacherPage(
        title: L('رصد العلامات', 'Enter marks').of(context),
        body: const TeacherMarksScreen(),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = Strings.of(context).isArabic;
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
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: pad,
              children: const [
                Skeleton(height: 80, radius: 18),
                SizedBox(height: 12),
                Skeleton(height: 120, radius: 18),
              ],
            );
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
              onRetry: _reload,
            );
          }
          final d = snap.data!;
          final rows = d.objs('rows');
          final returned = rows
              .where((r) => r.str('status') == 'Returned')
              .toList();
          final pending = rows.where((r) => r.str('status') == 'Draft').length;
          final done = rows
              .where(
                (r) => const {
                  'Submitted',
                  'Approved',
                  'Published',
                }.contains(r.str('status')),
              )
              .length;
          return ListView(
            padding: pad,
            children: [
              const ReadOnlyPeriodBanner(),
              StatRow(
                tiles: [
                  StatTile(
                    value: '$pending',
                    label: L('قيد الإدخال', 'Being entered').of(context),
                    tone: Tone.warm,
                  ),
                  StatTile(
                    value: '${returned.length}',
                    label: L('مُعادة', 'Returned').of(context),
                    tone: Tone.info,
                  ),
                  StatTile(
                    value: '$done',
                    label: L('مُرحّلة', 'Handed in').of(context),
                    tone: Tone.success,
                  ),
                ],
              ),
              if (returned.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppCard(
                  color: c.tone(Tone.warm).$1,
                  borderColor: Colors.transparent,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        L(
                          'أعادت الإدارة ${returned.length} مادة للتعديل',
                          'The office returned ${returned.length} for changes',
                        ).of(context),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: c.tone(Tone.warm).$2,
                        ),
                      ),
                      for (final r in returned)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '• ${r.str('student_group')} — ${r.str('course')}'
                            '${r.str('review_notes').isEmpty ? '' : ': ${r.str('review_notes')}'}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.tone(Tone.warm).$2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              SectionLabel(
                L('شُعبي وموادي', 'My sections and subjects').of(context),
                trailing: Text(
                  d.str('academic_term'),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ),
              if (rows.isEmpty)
                EmptyState(
                  icon: Icons.outbox_rounded,
                  title: L(
                    'لا توجد مواد مسندة إليك',
                    'No subjects are assigned to you',
                  ).of(context),
                  subtitle: L(
                    'تواصل مع الإدارة لإسناد الشُعب والمواد.',
                    'Ask the office to assign your sections and subjects.',
                  ).of(context),
                ),
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Row(
                    row: r,
                    statusLabel: ar
                        ? r.str('status_label', r.str('status'))
                        : (_statusEn[r.str('status')] ?? r.str('status')),
                    onEnter: () => _enterMarks(r),
                    onSubmit:
                        writable &&
                            const {
                              'Draft',
                              'Returned',
                            }.contains(r.str('status'))
                        ? (r.flag('complete') ? () => _submit(r) : null)
                        : null,
                    locked: !const {
                      'Draft',
                      'Returned',
                    }.contains(r.str('status')),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.row,
    required this.statusLabel,
    required this.onEnter,
    required this.onSubmit,
    required this.locked,
  });

  final Map<String, dynamic> row;
  final String statusLabel;
  final VoidCallback onEnter;
  final VoidCallback? onSubmit;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (tone, icon) = _state(row.str('status'));
    final students = row.integer('students');
    final entered = row.integer('entered');
    final progress = students == 0 ? 0.0 : entered / students;
    return AppCard(
      padding: const EdgeInsets.all(14),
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
                      row.str('course'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Text(
                      row.str('student_group'),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              Icon(icon, size: 16, color: c.tone(tone).$2),
              const SizedBox(width: 4),
              Pill(statusLabel, tone: tone),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                L('العلامات المُدخلة', 'Marks entered').of(context),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
              const Spacer(),
              Num(
                '$entered/$students',
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Meter(
            value: progress.clamp(0, 1),
            color: row.flag('complete')
                ? c.success
                : (progress > 0 ? c.primary : c.danger),
            height: 6,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEnter,
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: Text(L('إدخال العلامات', 'Enter marks').of(context)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: locked
                    ? Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.lock_rounded, size: 16, color: c.muted),
                            const SizedBox(width: 4),
                            Text(
                              L('مُقفل', 'Locked').of(context),
                              style: TextStyle(color: c.muted),
                            ),
                          ],
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: onSubmit,
                        icon: const Icon(Icons.send_rounded, size: 17),
                        label: Text(L('ترحيل', 'Hand in').of(context)),
                      ),
              ),
            ],
          ),
          if (!locked && onSubmit == null && !row.flag('complete'))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                L(
                  'أكمل إدخال علامات جميع الطلاب أولاً.',
                  'Enter every pupil’s marks first.',
                ).of(context),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// علامات طلابي: كل مادة وشعبة بعلامات كل طالب مكوّناً مكوّناً.
class MarksRecordScreen extends StatefulWidget {
  const MarksRecordScreen({super.key});

  @override
  State<MarksRecordScreen> createState() => _MarksRecordScreenState();
}

class _MarksRecordScreenState extends State<MarksRecordScreen> {
  ClassChoice? _choice;
  Future<Map<String, dynamic>>? _future;

  void _pick(ClassChoice? choice) {
    setState(() {
      _choice = choice;
      final course = choice?.course;
      _future = choice == null || course == null
          ? null
          : context.read<Api>().subjectOverview(choice.group, course);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        ClassSubjectPicker(onChanged: _pick),
        const SizedBox(height: 12),
        if (_future == null)
          EmptyState(
            icon: Icons.leaderboard_rounded,
            title: L(
              'اختر الشعبة والمادة',
              'Pick a section and subject',
            ).of(context),
          )
        else
          FutureBuilder<Map<String, dynamic>>(
            key: ValueKey('${_choice?.group}|${_choice?.course}'),
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Skeleton(height: 160, radius: 18);
              }
              if (snap.hasError) {
                return ErrorView(
                  error: snap.error,
                  title: L('تعذّر التحميل', 'Could not load').of(context),
                  onRetry: () => _pick(_choice),
                );
              }
              final d = snap.data!;
              final stats = d.obj('stats');
              final components = d.objs('components');
              final rows = d.objs('rows');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatRow(
                    tiles: [
                      StatTile(
                        value: '${fmtNum(stats.dblOr('average'))}%',
                        label: L('المتوسط', 'Average').of(context),
                      ),
                      StatTile(
                        value: '${stats.integer('passing')}',
                        label: L('ناجحون', 'Passing').of(context),
                        tone: Tone.success,
                      ),
                      StatTile(
                        value: '${stats.integer('at_risk')}',
                        label: L('معرّضون للرسوب', 'At risk').of(context),
                        tone: Tone.danger,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    L(
                      'الأعلى ${fmtNum(stats.dblOr('highest'))}% · الأدنى ${fmtNum(stats.dblOr('lowest'))}% · بلا علامات ${stats.integer('unmarked')}',
                      'Highest ${fmtNum(stats.dblOr('highest'))}% · lowest ${fmtNum(stats.dblOr('lowest'))}% · unmarked ${stats.integer('unmarked')}',
                    ).of(context),
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                  const SizedBox(height: 10),
                  if (rows.isEmpty)
                    EmptyState(
                      icon: Icons.groups_rounded,
                      title: L('لا طلاب', 'No pupils').of(context),
                    ),
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PupilMarks(row: r, components: components),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _PupilMarks extends StatelessWidget {
  const _PupilMarks({required this.row, required this.components});

  final Map<String, dynamic> row;
  final List<Map<String, dynamic>> components;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final marks = row.obj('marks');
    final pct = row.dblOr('final') ?? row.dblOr('percentage');
    return AppCard(
      padding: EdgeInsets.zero,
      // ExpansionTile يرسم على أقرب Material، وAppCard صندوق ملوّن.
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            title: Text(
              row.str('student_name', row.str('student')),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
            subtitle: Text(
              '${row.str('label')} ${row.str('emoji')}'.trim(),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
            trailing: Pill(
              pct == null ? '—' : '${fmtNum(pct)}%',
              tone: pct == null
                  ? Tone.muted
                  : pct >= 50
                  ? Tone.success
                  : Tone.danger,
            ),
            children: [
              for (final comp in components)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          comp.str('name'),
                          style: TextStyle(fontSize: 12.5, color: c.fg),
                        ),
                      ),
                      if (marks[comp.str('name')] != null &&
                          !marks.obj(comp.str('name')).flag('published'))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: Pill(
                            L('غير منشورة', 'Unpublished').of(context),
                            tone: Tone.warm,
                          ),
                        ),
                      Num(
                        marks[comp.str('name')] == null
                            ? '— / ${fmtNum(comp.dblOr('max'))}'
                            : '${fmtNum(marks.obj(comp.str('name')).dblOr('score'))} / ${fmtNum(comp.dblOr('max'))}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
