import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/paged_list.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// التسجيل الدراسي: أي طالب سُجّل في أي صف وفصل.
class EnrollmentScreen extends StatelessWidget {
  const EnrollmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = context.read<Api>();
    return PagedList<EnrollmentRow>(
      emptyTitle: s.noEnrolments,
      errorTitle: s.cannotLoadEnrolments,
      fetch: (page, _) => api.listEnrollments(page: page),
      itemBuilder: (context, e) => _EnrollmentCard(row: e),
    );
  }
}

class _EnrollmentCard extends StatelessWidget {
  const _EnrollmentCard({required this.row});

  final EnrollmentRow row;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    // المسودة تعني تسجيلاً لم يُعتمد بعد — وهو ما تبحث عنه السكرتارية.
    final tone = row.isCancelled
        ? Tone.danger
        : (row.isDraft ? Tone.warm : Tone.success);

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      onTap: () =>
          showAppSheet<void>(context, child: _EnrollmentSheet(row: row)),
      child: Row(
        children: [
          Monogram(monogram(row.studentName), size: 40, fontSize: 12.5),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  row.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    row.program,
                    row.academicTerm,
                  ].where((v) => v != null && v.isNotEmpty).join(' · ').bidi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pill(row.status.isEmpty ? s.draft : row.status, tone: tone),
        ],
      ),
    );
  }
}

class _EnrollmentSheet extends StatefulWidget {
  const _EnrollmentSheet({required this.row});

  final EnrollmentRow row;

  @override
  State<_EnrollmentSheet> createState() => _EnrollmentSheetState();
}

class _EnrollmentSheetState extends State<_EnrollmentSheet> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .enrollmentDetail(widget.row.id);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final r = widget.row;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: r.studentName),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadEnrolment,
                  );
                }
                final d = snapshot.data ?? const <String, dynamic>{};
                final courses =
                    ((d['courses'] ?? d['subjects']) as List?)
                        ?.cast<Map<String, dynamic>>() ??
                    const [];
                return ListView(
                  shrinkWrap: true,
                  children: [
                    _Line(label: s.enrolmentNumber, value: r.id),
                    if (r.program != null)
                      _Line(label: s.grade, value: r.program!),
                    if (r.academicYear != null)
                      _Line(label: s.academicYear, value: r.academicYear!),
                    if (r.academicTerm != null)
                      _Line(label: s.term, value: r.academicTerm!),
                    if (r.enrolledOn != null)
                      _Line(label: s.enrolledOn, value: r.enrolledOn!),
                    _Line(
                      label: s.status,
                      value: r.status.isEmpty ? s.draft : r.status,
                    ),
                    if (courses.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        s.enrolledCourses,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 9),
                      for (final co in courses)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            radius: 13,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Text(
                              (co['course_name'] ?? co['course'] ?? '')
                                  as String,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
