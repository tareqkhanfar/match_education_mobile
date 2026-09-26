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
import '../api/accounts_api.dart';
import '../widgets/teacher_kit.dart';
import 'staff/enrollment_form.dart';

/// التسجيل الدراسي: أي طالب سُجّل في أي صف وفصل.
class EnrollmentScreen extends StatefulWidget {
  const EnrollmentScreen({super.key});

  @override
  State<EnrollmentScreen> createState() => _EnrollmentScreenState();
}

class _EnrollmentScreenState extends State<EnrollmentScreen> {
  final _listKey = GlobalKey<PagedListState<EnrollmentRow>>();

  void _reload() => _listKey.currentState?.reload();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = context.read<Api>();
    return Stack(
      children: [
        Positioned.fill(
          child: PagedList<EnrollmentRow>(
            key: _listKey,
            emptyTitle: s.noEnrolments,
            errorTitle: s.cannotLoadEnrolments,
            fetch: (page, _) => api.listEnrollments(page: page),
            itemBuilder: (context, e) =>
                _EnrollmentCard(row: e, onChanged: _reload),
          ),
        ),
        Positioned(
          bottom: 18,
          left: 18,
          child: FilledButton.icon(
            onPressed: () async {
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const EnrollmentFormScreen()),
              );
              if (saved == true) _reload();
            },
            icon: const Icon(Icons.add_rounded),
            label: Text(L('تسجيل جديد', 'New enrolment').of(context)),
          ),
        ),
      ],
    );
  }
}

class _EnrollmentCard extends StatelessWidget {
  const _EnrollmentCard({required this.row, required this.onChanged});

  final EnrollmentRow row;
  final VoidCallback onChanged;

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
      onTap: () async {
        final changed = await showAppSheet<bool>(
          context,
          child: _EnrollmentSheet(row: row),
        );
        if (changed == true) onChanged();
      },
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
  Future<void> _act(Future<Map<String, dynamic>> Function() op) async {
    final res = await runAction(context, op);
    if (res != null && mounted) Navigator.of(context).pop(true);
  }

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
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (r.isDraft)
                          FilledButton.icon(
                            onPressed: () => _act(
                              () => context.read<Api>().submitEnrollment(r.id),
                            ),
                            icon: const Icon(Icons.verified_rounded, size: 18),
                            label: Text(
                              L('اعتماد التسجيل', 'Confirm').of(context),
                            ),
                          ),
                        if (!r.isCancelled)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.danger,
                            ),
                            onPressed: () async {
                              final ok = await confirmAction(
                                context,
                                title: r.isDraft
                                    ? L(
                                        'حذف المسودة؟',
                                        'Delete the draft?',
                                      ).of(context)
                                    : L(
                                        'إلغاء التسجيل؟',
                                        'Cancel the enrolment?',
                                      ).of(context),
                                body: L(
                                  'لا يُلغى تسجيل عليه فواتير — تُلغى الفواتير أولاً.',
                                  'An enrolment with invoices cannot be cancelled until they are.',
                                ).of(context),
                                confirm: L('متابعة', 'Continue').of(context),
                                danger: true,
                              );
                              if (ok) {
                                await _act(
                                  () => context.read<Api>().cancelEnrollment(
                                    r.id,
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: Text(
                              r.isDraft
                                  ? L('حذف المسودة', 'Delete draft').of(context)
                                  : L('إلغاء التسجيل', 'Cancel').of(context),
                            ),
                          ),
                      ],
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
