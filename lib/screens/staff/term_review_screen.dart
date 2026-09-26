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

/// اعتماد ونشر نتائج الفصل — وحدة التحكم التي على الويب في «الفصل».
///
/// لكل شعبة: ما ترحّل من موادها، وما اعتُمد ونُشر. المادة تُعتمد أو تُعاد
/// للمعلم بملاحظة، والمنشورة تُفتح لطعن بسبب مكتوب. الشعبة تُنشر حين تُعتمد
/// كل موادها (أو بتجاوز صريح)، وسحب النشر للمدير وحده وبسبب.
class TermReviewScreen extends StatefulWidget {
  const TermReviewScreen({super.key});

  @override
  State<TermReviewScreen> createState() => _TermReviewScreenState();
}

class _TermReviewScreenState extends State<TermReviewScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  String? _open;

  Future<Map<String, dynamic>> _load() => context.read<Api>().termOverview();

  void _reload() => setState(() {
    _future = _load();
  });

  Future<String?> _ask(L title, L hint) => showDialog<String>(
    context: context,
    builder: (_) => _ReasonDialog(title: title, hint: hint),
  );

  Future<void> _run(Future<Map<String, dynamic>> Function() op) async {
    final res = await runAction(context, op);
    if (res != null && mounted) _reload();
  }

  Future<void> _approve(Map<String, dynamic> sub) =>
      _run(() => context.read<Api>().reviewTerm(sub.str('id'), 'approve'));

  Future<void> _return(Map<String, dynamic> sub) async {
    final notes = await _ask(
      L('إعادة للمعلم', 'Return to the teacher'),
      L('ما الذي يجب تصحيحه؟', 'What needs correcting?'),
    );
    if (notes == null || !mounted) return;
    await _run(
      () =>
          context.read<Api>().reviewTerm(sub.str('id'), 'return', notes: notes),
    );
  }

  Future<void> _reopen(String group, Map<String, dynamic> sub) async {
    final reason = await _ask(
      L('فتح المادة لطعن', 'Reopen for an appeal'),
      L(
        'السبب (مثال: طعن الطالب على علامة الامتحان)',
        'Reason (e.g. a pupil appealed the exam mark)',
      ),
    );
    if (reason == null || !mounted) return;
    await _run(
      () =>
          context.read<Api>().reopenForAppeal(group, sub.str('course'), reason),
    );
  }

  Future<void> _publish(Map<String, dynamic> row) async {
    final ready = row.flag('ready');
    final ok = await confirmAction(
      context,
      title: L('نشر نتائج الشعبة؟', 'Publish this section?').of(context),
      body: ready
          ? L(
              'يظهر المعدل والنتائج للطلاب وأولياء الأمور.',
              'Averages and results become visible to pupils and parents.',
            ).of(context)
          : L(
              'بعض المواد لم تُعتمد بعد. النشر الآن يتجاوز الاعتماد.',
              'Some subjects are not approved yet. Publishing now overrides that.',
            ).of(context),
      confirm: L('نشر', 'Publish').of(context),
      danger: !ready,
    );
    if (!ok || !mounted) return;
    await _run(
      () => context.read<Api>().publishTerm(
        row.str('student_group'),
        force: !ready,
      ),
    );
  }

  Future<void> _unpublish(Map<String, dynamic> row) async {
    final reason = await _ask(
      L('سحب النشر', 'Withdraw publication'),
      L('سبب السحب (خطأ يجب تصحيحه…)', 'Why (an error to correct…)'),
    );
    if (reason == null || !mounted) return;
    await _run(
      () => context.read<Api>().unpublishTerm(row.str('student_group'), reason),
    );
  }

  Tone _tone(String status) => switch (status) {
    'Published' => Tone.success,
    'Approved' => Tone.info,
    'Returned' => Tone.danger,
    'Submitted' => Tone.warm,
    _ => Tone.muted,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = context.watch<AppState>().role == Role.admin;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => const Skeleton(height: 84, radius: 16),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: _reload,
          );
        }
        final rows = snap.data!.objs('rows');
        if (rows.isEmpty) {
          return EmptyState(
            icon: Icons.fact_check_outlined,
            title: L(
              'لا شعب في هذا الفصل',
              'No sections this term',
            ).of(context),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final row = rows[i];
              final group = row.str('student_group');
              final open = _open == group;
              final published = row.flag('is_published');
              return AppCard(
                radius: 16,
                padding: const EdgeInsets.all(13),
                onTap: () => setState(() => _open = open ? null : group),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            row.str('name'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                        Pill(
                          published
                              ? L('منشورة', 'Published').of(context)
                              : row.flag('ready')
                              ? L('جاهزة للنشر', 'Ready').of(context)
                              : L('قيد المراجعة', 'In review').of(context),
                          tone: published
                              ? Tone.success
                              : (row.flag('ready') ? Tone.info : Tone.warm),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Num(
                      [
                        '${L('مرحّلة', 'Submitted').of(context)} ${row.integer('submitted')}/${row.integer('expected')}',
                        '${L('معتمدة', 'Approved').of(context)} ${row.integer('approved')}',
                        '${L('منشورة', 'Published').of(context)} ${row.integer('published')}',
                        if (row.integer('returned') > 0)
                          '${L('معادة', 'Returned').of(context)} ${row.integer('returned')}',
                      ].join(' · '),
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                    if (open) ...[
                      const SizedBox(height: 10),
                      for (final sub in row.objs('subjects'))
                        _subject(context, group, sub),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!published && row.integer('submitted') > 0)
                            FilledButton.icon(
                              onPressed: () => _publish(row),
                              icon: const Icon(
                                Icons.campaign_rounded,
                                size: 18,
                              ),
                              label: Text(
                                L('نشر النتائج', 'Publish').of(context),
                              ),
                            ),
                          if (admin && row.integer('published') > 0)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.danger,
                              ),
                              onPressed: () => _unpublish(row),
                              icon: const Icon(Icons.undo_rounded, size: 18),
                              label: Text(
                                L('سحب النشر', 'Withdraw').of(context),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _subject(
    BuildContext context,
    String group,
    Map<String, dynamic> sub,
  ) {
    final c = context.c;
    final status = sub.str('status');
    final changed = sub.integer('changed_count');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sub.str('course'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              Pill(sub.str('status_label', status), tone: _tone(status)),
            ],
          ),
          if (sub.str('instructor').isNotEmpty)
            Text(
              sub.str('instructor'),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
          if (sub.str('reopen_reason').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${L('فُتحت لطعن', 'Reopened for an appeal').of(context)}: ${sub.str('reopen_reason')}'
                '${changed > 0 ? ' · ${L('علامات عُدّلت', 'marks changed').of(context)}: $changed' : ''}',
                style: TextStyle(fontSize: 11, color: c.warm),
              ),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (status == 'Submitted' || status == 'Returned')
                _mini(
                  context,
                  L('اعتماد', 'Approve'),
                  Icons.check_rounded,
                  () => _approve(sub),
                ),
              if (status == 'Submitted' || status == 'Approved')
                _mini(
                  context,
                  L('إعادة للمعلم', 'Return'),
                  Icons.reply_rounded,
                  () => _return(sub),
                ),
              if (status == 'Published' || status == 'Approved')
                _mini(
                  context,
                  L('فتح لطعن', 'Reopen for appeal'),
                  Icons.lock_open_rounded,
                  () => _reopen(group, sub),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(BuildContext context, L label, IconData icon, VoidCallback on) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        onPressed: on,
        icon: Icon(icon, size: 16),
        label: Text(label.of(context), style: const TextStyle(fontSize: 12)),
      );
}

/// A short required reason. Owns its controller, so the field is not torn
/// down while the dialog is still animating closed.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.hint});

  final L title;
  final L hint;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title.of(context)),
      content: TextField(
        controller: _ctrl,
        maxLines: 3,
        autofocus: true,
        decoration: InputDecoration(hintText: widget.hint.of(context)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(Strings.of(context).cancel),
        ),
        FilledButton(
          onPressed: () {
            if (_ctrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(_ctrl.text.trim());
          },
          child: Text(L('متابعة', 'Continue').of(context)),
        ),
      ],
    );
  }
}
