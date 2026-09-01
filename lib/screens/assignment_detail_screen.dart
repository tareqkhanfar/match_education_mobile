import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// صفحة الواجب للطالب ووليّ الأمر.
///
/// فتح هذه الصفحة يسجَّل على الخادم عبر `record_view`، وهو ما يتيح للمعلّم
/// التمييز بين «لم يطّلع» و«اطّلع ولم يُسلّم». الخادم يميّز الطالب من وليّ
/// الأمر بالدور ويحفظ أول فتح فقط.
class AssignmentDetailScreen extends StatefulWidget {
  const AssignmentDetailScreen({
    super.key,
    required this.assignment,
    this.onSubmit,
  });

  final AssignmentRow assignment;

  /// فتح ورقة التسليم — للطالب وحده.
  final VoidCallback? onSubmit;

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  late Future<_Detail> _future = _load();

  Future<_Detail> _load() async {
    final api = context.read<Api>();
    final student = context.read<AppState>().viewedStudent;

    // أولاً وقبل كل شيء: تسجيل الاطّلاع. فشلُه لا يمنع عرض الواجب.
    try {
      await api.recordAssignmentView(widget.assignment.id, student: student);
    } catch (_) {}

    final submission = await api.getSubmission(
      widget.assignment.id,
      student: student,
    );
    // الاستفسارات والحل إضافتان: فشل أيّهما لا يُفقد المستخدم الواجب نفسه.
    List<AssignmentQuestion> questions = const [];
    try {
      questions = (await api.assignmentQuestions(
        widget.assignment.id,
      )).questions;
    } catch (_) {}
    AssignmentSolution solution = AssignmentSolution();
    try {
      solution = await api.assignmentSolution(widget.assignment.id);
    } catch (_) {}

    return _Detail(
      submission: submission,
      questions: questions,
      solution: solution,
    );
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _ask() async {
    final text = await showAppSheet<String>(
      context,
      child: const _AskSheet(),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    final s = Strings.of(context);
    try {
      await context.read<Api>().askAssignmentQuestion(
        widget.assignment.id,
        text.trim(),
        student: context.read<AppState>().viewedStudent,
      );
      if (!mounted) return;
      _reload();
      showAppToast(context, s.questionSent);
    } on ApiError catch (e) {
      // الخادم يرفض سؤالاً ثانياً ما دام الأول بلا ردّ — نعرض رسالته كما هي.
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final a = widget.assignment;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        leading: IconButton(
          icon: Icon(Icons.arrow_forward_rounded, color: c.muted),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          s.assignmentsTitle,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ),
      body: FutureBuilder<_Detail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.errGeneric,
              onRetry: _reload,
            );
          }
          final d = snapshot.data!;
          final detail =
              (d.submission['assignment'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{};
          final mine = d.submission['submission'] == null
              ? null
              : MySubmission.fromJson(
                  (d.submission['submission'] as Map).cast<String, dynamic>(),
                );

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
            children: [
              Text(
                a.title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  if (a.subject.isNotEmpty)
                    Pill(a.subject, tone: Tone.info),
                  if (a.due.isNotEmpty) Pill(s.dueOn(a.due), tone: Tone.muted),
                  if (a.max != null)
                    Pill('${a.max!.round()} ${s.markUnit}', tone: Tone.muted),
                  _StatusPill(mine: mine),
                ],
              ),
              // النصوص القادمة من محرّر الخادم HTML — تُنقّى قبل العرض.
              _Html(label: s.requirements, html: detail['description'] as String?),
              _Html(label: s.objectives, html: detail['objectives'] as String?),
              _Files(
                label: s.attachedLinks,
                files: ((detail['files'] as List?) ?? const [])
                    .cast<Map<String, dynamic>>(),
              ),
              const SizedBox(height: 18),
              _SubmissionCard(
                mine: mine,
                max: a.max,
                onSubmit: widget.onSubmit,
              ),
              const SizedBox(height: 18),
              _SolutionCard(solution: d.solution),
              const SizedBox(height: 18),
              _Questions(questions: d.questions, onAsk: _ask),
            ],
          );
        },
      ),
    );
  }
}

class _Detail {
  _Detail({
    required this.submission,
    required this.questions,
    required this.solution,
  });

  final Map<String, dynamic> submission;
  final List<AssignmentQuestion> questions;
  final AssignmentSolution solution;
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.mine});

  final MySubmission? mine;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // لا تسليم أصلاً، أو صفٌّ أُنشئ بمجرّد الفتح — كلاهما «لم يُسلّم».
    final code = mine?.statusRaw ?? 'Pending';
    final label = serverLabel(
      context,
      submissionStatusLabels,
      code,
      mine?.serverLabel ?? '',
    );
    final tone = switch (code) {
      'Graded' || 'Returned' => Tone.success,
      'Submitted' => Tone.info,
      'Late' => Tone.warm,
      _ => Tone.danger,
    };
    return Pill(label.isEmpty ? s.notSubmitted : label, tone: tone);
  }
}

class _Html extends StatelessWidget {
  const _Html({required this.label, required this.html});

  final String label;
  final String? html;

  @override
  Widget build(BuildContext context) {
    final text = stripHtml(html ?? '').trim();
    if (text.isEmpty) return const SizedBox.shrink();
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: TextStyle(fontSize: 13.5, height: 1.8, color: c.fg),
          ),
        ],
      ),
    );
  }
}

class _Files extends StatelessWidget {
  const _Files({required this.label, required this.files});

  final String label;
  final List<Map<String, dynamic>> files;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    final c = context.c;
    final api = context.read<Api>();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 9),
          for (final f in files)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                radius: 13,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                onTap: () async {
                  final url = f['file_url'] as String?;
                  final uri = Uri.tryParse(api.client.fileUrl(url));
                  if (uri != null) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: Row(
                  children: [
                    Icon(
                      Icons.attach_file_rounded,
                      size: 17,
                      color: c.primary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        (f['file_name'] ?? f['label'] ?? f['file_url'] ?? '')
                            as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                    Icon(Icons.open_in_new_rounded, size: 15, color: c.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({
    required this.mine,
    required this.max,
    required this.onSubmit,
  });

  final MySubmission? mine;
  final double? max;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.mySubmission,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 11),
          if (mine == null || !mine!.didSubmit) ...[
            Text(
              mine?.seenNotDone == true ? s.seenNotHandedIn : s.notSubmitted,
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            if (onSubmit != null) ...[
              const SizedBox(height: 12),
              PrimaryButton(
                label: s.submitAssignment,
                icon: Icons.upload_rounded,
                onPressed: onSubmit!,
              ),
            ],
          ] else ...[
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 18, color: c.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mine!.isLate ? s.lateSubmission : s.submittedOne,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                ),
                if ((mine!.submittedOn ?? '').isNotEmpty)
                  Num(
                    mine!.submittedOn!.length >= 16
                        ? mine!.submittedOn!.substring(0, 16)
                        : mine!.submittedOn!,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // علامة صفر ليست «لم تُرصد»، و«لم تُرصد» ليست صفراً.
            if (mine!.isGraded)
              Row(
                children: [
                  Num(
                    '${mine!.score?.round() ?? 0}'
                    '${max != null ? '/${max!.round()}' : ''}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                ],
              )
            else
              Text(
                s.notGradedYet,
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
            if ((mine!.feedback ?? '').isNotEmpty) ...[
              const SizedBox(height: 11),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: c.secondary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${s.teacherRemark}: ${mine!.feedback}',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: c.muted,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SolutionCard extends StatelessWidget {
  const _SolutionCard({required this.solution});

  final AssignmentSolution solution;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, size: 18, color: c.warm),
              const SizedBox(width: 8),
              Text(
                s.solutionTitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // غير المنشور: رسالة صريحة، لا شاشة فارغة.
          if (!solution.published)
            Text(
              s.solutionNotPublished,
              style: TextStyle(fontSize: 12.5, height: 1.7, color: c.muted),
            )
          else ...[
            if (solution.plainBody.isNotEmpty)
              Text(
                solution.plainBody,
                style: TextStyle(fontSize: 13.5, height: 1.8, color: c.fg),
              ),
            _Files(label: s.files, files: solution.files),
          ],
        ],
      ),
    );
  }
}

class _Questions extends StatelessWidget {
  const _Questions({required this.questions, required this.onAsk});

  final List<AssignmentQuestion> questions;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.questionsTitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            ),
            GestureDetector(
              onTap: onAsk,
              behavior: HitTestBehavior.opaque,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 16, color: c.primary),
                  const SizedBox(width: 4),
                  Text(
                    s.askQuestion,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        if (questions.isEmpty)
          Text(
            s.noQuestions,
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
        for (final q in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              radius: 15,
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // سؤال زميل مُيّز صراحةً — قد يغني عن سؤال جديد.
                  if (!q.mine)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Pill(s.classmateQuestion, tone: Tone.muted),
                    ),
                  Text(
                    q.body,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.7,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 9),
                  if (q.answered)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.teacherAnswer,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            q.answer!,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.7,
                              color: c.fg,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      s.awaitingAnswer,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _AskSheet extends StatefulWidget {
  const _AskSheet();

  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: s.askQuestion),
        const SizedBox(height: 13),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            autofocus: true,
            style: TextStyle(fontSize: 13.5, height: 1.6, color: c.fg),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              hintText: s.yourQuestion,
              hintStyle: TextStyle(fontSize: 13.5, color: c.muted),
            ),
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: s.send,
          icon: Icons.send_rounded,
          onPressed: () => Navigator.of(context).pop(_text.text),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
