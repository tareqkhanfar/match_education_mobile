import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../api/teacher_api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/record_attachments.dart';
import '../widgets/teacher_kit.dart';
import 'teacher/class_log_screen.dart';
import 'teacher/lesson_plan_form_screen.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// ما أعدّه المعلّم لحصة، وما جرى فيها.
///
/// على الويب يُفتح بالضغط على الحصة في الجدول، ولم يكن له مقابل في التطبيق —
/// فالطالب يرى أن عنده حصة أحياء الساعة التاسعة ولا يعرف عمّاذا كانت ولا ما
/// طُلب منه فيها. الخادم كان يرسل هذا منذ البداية.
class LessonPlanSheet extends StatefulWidget {
  const LessonPlanSheet({super.key, required this.slot});

  final ScheduleSlot slot;

  @override
  State<LessonPlanSheet> createState() => _LessonPlanSheetState();
}

class _LessonPlanSheetState extends State<LessonPlanSheet> {
  late Future<Map<String, dynamic>> _future = context.read<Api>().lessonPlan(
    widget.slot.id,
  );

  void _reload() => setState(() {
    _future = context.read<Api>().lessonPlan(widget.slot.id);
  });

  /// أزرار من يملك الحصة (`can_edit` من الخادم): التحضير، والتوثيق، والحذف.
  Widget _staffActions(Map<String, dynamic> d) {
    final hasPlan = d['plan'] != null;
    final date = (d['date'] as String?) ?? '';
    final happened =
        date.isNotEmpty && date.compareTo(isoDate(DateTime.now())) <= 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(
            label: hasPlan
                ? L('تعديل التحضير', 'Edit lesson plan').of(context)
                : L('حضّر هذه الحصة', 'Prepare this lesson').of(context),
            icon: Icons.edit_note_rounded,
            onPressed: () async {
              final saved = await pushPage<bool>(
                context,
                LessonPlanFormScreen(view: d),
              );
              if (saved == true && mounted) _reload();
            },
          ),
          if (happened) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => pushPage<bool>(
                context,
                ClassLogFormScreen(
                  studentGroup: d['student_group'] as String?,
                  course: d['course'] as String?,
                  date: date,
                ),
              ),
              icon: const Icon(Icons.fact_check_rounded, size: 18),
              label: Text(
                L('توثيق ما جرى في الحصة', 'Record what happened').of(context),
              ),
            ),
          ],
          if (hasPlan)
            TextButton.icon(
              onPressed: () async {
                final ok = await confirmAction(
                  context,
                  title: L(
                    'حذف تحضير هذه الحصة؟',
                    'Delete this lesson plan?',
                  ).of(context),
                  body: L(
                    'سيُحذف ما كُتب من أهداف ومحتوى وواجبات، ولن يعود الطلاب يرونه.',
                    'Its objectives, content and homework are removed for pupils too.',
                  ).of(context),
                  confirm: L('حذف', 'Delete').of(context),
                  danger: true,
                );
                if (!ok || !mounted) return;
                final api = context.read<Api>();
                final done = await runAction(
                  context,
                  () async {
                    await api.deleteLessonPlan(widget.slot.id);
                    return true;
                  },
                  success: L(
                    'تم حذف التحضير',
                    'Lesson plan deleted',
                  ).of(context),
                );
                if (done == true && mounted) _reload();
              },
              style: TextButton.styleFrom(foregroundColor: context.c.danger),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(L('حذف التحضير', 'Delete plan').of(context)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: widget.slot.subject),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              _when(),
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ),
        ),
        Flexible(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.fromLTRB(18, 6, 18, 30),
                  child: Column(
                    children: [
                      Skeleton(height: 74, radius: 16),
                      SizedBox(height: 11),
                      Skeleton(height: 120, radius: 16),
                    ],
                  ),
                );
              }
              if (snap.hasError) {
                final e = snap.error;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
                  child: EmptyState(
                    icon: Icons.error_outline_rounded,
                    title: s.cannotLoadPage,
                    subtitle: e is ApiError
                        ? e.displayIn(context.isArabic)
                        : s.checkServer,
                  ),
                );
              }

              final d = snap.data ?? const <String, dynamic>{};
              final plan = d['plan'] as Map<String, dynamic>?;
              final canEdit = d['can_edit'] == true;

              if (plan == null) {
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          14,
                          18,
                          canEdit ? 10 : 34,
                        ),
                        child: EmptyState(
                          icon: Icons.menu_book_rounded,
                          title: s.noLessonPlan,
                          subtitle: canEdit
                              ? L(
                                  'اكتب أهداف الحصة ومحتواها وواجبها؛ ولا تظهر للطلاب إلا إن نشرتها.',
                                  'Write the aims, content and homework; pupils see it only once published.',
                                ).of(context)
                              : s.noLessonPlanHint,
                        ),
                      ),
                      if (canEdit) _staffActions(d),
                    ],
                  ),
                );
              }

              final sections =
                  <(String, String?)>[
                        (s.lessonObjectives, plan['objectives'] as String?),
                        (s.lessonContent, plan['content'] as String?),
                        (s.lessonHomework, plan['homework'] as String?),
                        (s.lessonResources, plan['resources'] as String?),
                        if (canEdit)
                          (
                            L('ملاحظات خاصة بك', 'Private notes').of(context),
                            plan['notes'] as String?,
                          ),
                      ]
                      // النص المخزّن HTML من محرّر الويب: يُعرض نصّاً لا وسوماً.
                      .map((e) => (e.$1, stripHtml(e.$2 ?? '')))
                      .where((e) => e.$2.trim().isNotEmpty)
                      .toList();

              return ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                children: [
                  if ((plan['title'] as String?)?.trim().isNotEmpty ?? false)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        plan['title'] as String,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                          color: c.fg,
                        ),
                      ),
                    ),
                  // عنوان بلا تفاصيل حالةٌ واردة: المعلّم يعتمد التحضير
                  // بعنوانه قبل أن يملأ بقيته.
                  if (sections.isEmpty)
                    EmptyState(
                      icon: Icons.notes_rounded,
                      title: s.noLessonPlan,
                      subtitle: s.noLessonPlanHint,
                    )
                  else
                    for (final (label, body) in sections) ...[
                      _Section(label: label, body: body),
                      const SizedBox(height: 12),
                    ],
                  if (((plan['id'] as String?) ?? '').isNotEmpty) ...[
                    RecordAttachments(
                      doctype: 'MS Lesson Plan',
                      name: plan['id'] as String,
                      title: L('ملفات مرفقة', 'Attached files'),
                      emptyHint: L(
                        'ورقة عمل، عرض تقديمي، صور… تظهر للطلاب مع التحضير عند نشره.',
                        'Worksheets, slides, photos… shown to pupils once published.',
                      ),
                      hideWhenEmpty: true,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (canEdit) ...[
                    if (plan['is_published'] != true)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Pill(
                            L(
                              'مسودة — لا يراها الطلاب',
                              'Draft — pupils do not see it',
                            ).of(context),
                            tone: Tone.warm,
                          ),
                        ),
                      ),
                    _staffActions(d),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  String _when() {
    final from = widget.slot.fromTime;
    final to = widget.slot.toTime;
    final time = [
      from.length >= 5 ? from.substring(0, 5) : from,
      to.length >= 5 ? to.substring(0, 5) : to,
    ].where((v) => v.isNotEmpty).join(' – ');
    return [
      widget.slot.teacher,
      time,
    ].where((v) => v != null && v.isNotEmpty).join(' · ').bidi;
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.body});

  final String label;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            body.trim(),
            style: TextStyle(fontSize: 13.5, height: 1.75, color: c.fg),
          ),
        ],
      ),
    );
  }
}
