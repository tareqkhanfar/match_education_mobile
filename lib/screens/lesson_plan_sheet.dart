import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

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
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .lessonPlan(widget.slot.id);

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

              if (plan == null) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 34),
                  child: EmptyState(
                    icon: Icons.menu_book_rounded,
                    title: s.noLessonPlan,
                    subtitle: s.noLessonPlanHint,
                  ),
                );
              }

              final sections = <(String, String?)>[
                (s.lessonObjectives, plan['objectives'] as String?),
                (s.lessonContent, plan['content'] as String?),
                (s.lessonHomework, plan['homework'] as String?),
                (s.lessonResources, plan['resources'] as String?),
              ].where((e) => (e.$2 ?? '').trim().isNotEmpty).toList();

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
                      _Section(label: label, body: body!),
                      const SizedBox(height: 12),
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
    ].where((v) => v != null && v.isNotEmpty).join(' · ');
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
