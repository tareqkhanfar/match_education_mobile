import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show StudentRow;
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/server_file.dart';
import '../../widgets/teacher_kit.dart';
import '../finals_screen.dart';
import '../../widgets/class_picker.dart';
import '../../widgets/bidi_text.dart';

extension ResultsApi on Api {
  /// نتائج ربع لشعبة: `{courses, students: [{studentName, subjects, total,
  /// outOf, average}], classAverage}`.
  Future<Map<String, dynamic>> quarterResults(
    String group,
    String quarter, {
    String? course,
  }) async => asMap(
    await client.get<dynamic>('export.quarter_results', {
      'student_group': group,
      'quarter': quarter,
      'course': ?course,
    }),
  );
}

/// العلامات النهائية للطاقم: طلابه، ثم ملف علامات من يختار مع طباعة الكشف.
class StaffFinalsScreen extends StatefulWidget {
  const StaffFinalsScreen({super.key});

  @override
  State<StaffFinalsScreen> createState() => _StaffFinalsScreenState();
}

class _StaffFinalsScreenState extends State<StaffFinalsScreen> {
  String _search = '';
  Timer? _debounce;
  late Future<List<StudentRow>> _future = _load();

  Future<List<StudentRow>> _load() async =>
      (await context.read<Api>().listStudents(
        search: _search.isEmpty ? null : _search,
        pageSize: 50,
      )).items;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _open(StudentRow st) => pushPage<void>(
    context,
    TeacherPage(
      title: st.name,
      actions: [
        Builder(
          builder: (context) => IconButton(
            tooltip: L('طباعة كشف العلامات', 'Print report card').of(context),
            onPressed: () => downloadAndOpen(
              context,
              'export.export_report_card',
              {'student': st.id},
              fallbackName: 'report-card-${st.id}.pdf',
            ),
            icon: Icon(Icons.print_rounded, color: context.c.primary),
          ),
        ),
      ],
      body: FinalsScreen(student: st.id),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: AppTextField(
            dense: true,
            hint: L(
              'ابحث عن طالب لعرض علاماته النهائية',
              'Find a pupil to see their final marks',
            ).of(context),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                _search = v.trim();
                setState(() {
                  _future = _load();
                });
              });
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: FutureBuilder<List<StudentRow>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ErrorView(
                  error: snap.error,
                  title: L('تعذّر التحميل', 'Could not load').of(context),
                  onRetry: () => setState(() {
                    _future = _load();
                  }),
                );
              }
              final rows = snap.data ?? const [];
              if (rows.isEmpty) {
                return EmptyState(
                  icon: Icons.person_search_rounded,
                  title: L('لا طلاب مطابقون', 'No matching pupils').of(context),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                children: [
                  for (final st in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        onTap: () => _open(st),
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Avatar(
                              initials: st.initials,
                              image: st.image,
                              size: 40,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    st.name,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.fg,
                                    ),
                                  ),
                                  Text(
                                    st.classLabel.isEmpty
                                        ? st.id
                                        : st.classLabel,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: c.muted),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// شهادات الأرباع: نتائج كل ربع على حدة لشعبة، وطباعة شهادة الشهرين لكل طالب.
class QuarterResultsScreen extends StatefulWidget {
  const QuarterResultsScreen({super.key});

  @override
  State<QuarterResultsScreen> createState() => _QuarterResultsScreenState();
}

class _QuarterResultsScreenState extends State<QuarterResultsScreen> {
  late final Future<(List<Map<String, dynamic>>, Map<String, dynamic>)> _meta =
      _loadMeta();
  late String? _group = ClassFocus.of(context);
  String? _quarter;
  String? _course;
  String _search = '';
  Future<Map<String, dynamic>>? _results;

  Future<(List<Map<String, dynamic>>, Map<String, dynamic>)> _loadMeta() async {
    final api = context.read<Api>();
    final groups = api.teacherClasses();
    final quarters = api.quarters();
    return (await groups, await quarters);
  }

  void _load() {
    _results = _group != null && _quarter != null
        ? context.read<Api>().quarterResults(
            _group!,
            _quarter!,
            course: _course,
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<(List<Map<String, dynamic>>, Map<String, dynamic>)>(
      future: _meta,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
          );
        }
        final (groups, q) = snap.data!;
        final quarters = q.objs('quarters');
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            FieldLabel(L('الشعبة', 'Section').of(context)),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in groups)
                  ChoiceChip(
                    label: Text(g.str('student_group_name', g.str('name'))),
                    selected: _group == g.str('name'),
                    onSelected: (_) => setState(() {
                      _group = g.str('name');
                      _course = null;
                      _load();
                    }),
                  ),
              ],
            ),
            FieldLabel(L('الربع', 'Quarter').of(context)),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final x in quarters)
                  ChoiceChip(
                    label: Text(
                      '${x.str('name')} · ${fmtNum(x.dblOr('totalMarks'))}',
                    ),
                    selected: _quarter == x.str('name'),
                    onSelected: (_) => setState(() {
                      _quarter = x.str('name');
                      _load();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_results == null)
              EmptyState(
                icon: Icons.workspace_premium_rounded,
                title: L(
                  'اختر الشعبة والربع',
                  'Pick a section and a quarter',
                ).of(context),
                subtitle: L(
                  'نتائج كل ربع على حدة — لطباعة شهادة الشهرين قبل نهاية الفصل.',
                  'Each quarter on its own — to print the two-month certificate.',
                ).of(context),
              )
            else
              FutureBuilder<Map<String, dynamic>>(
                key: ValueKey('$_group|$_quarter|$_course'),
                future: _results,
                builder: (context, rs) {
                  if (rs.connectionState == ConnectionState.waiting) {
                    return const Skeleton(height: 160, radius: 18);
                  }
                  if (rs.hasError) {
                    return ErrorView(
                      error: rs.error,
                      title: L('تعذّر التحميل', 'Could not load').of(context),
                      onRetry: () => setState(_load),
                    );
                  }
                  final d = rs.data!;
                  final courses = d.strs('courses');
                  final students = d
                      .objs('students')
                      .where(
                        (s) =>
                            _search.isEmpty ||
                            s.str('studentName').contains(_search) ||
                            s.str('student').contains(_search),
                      )
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: Text(
                                L('كل المواد', 'All subjects').of(context),
                              ),
                              selected: _course == null,
                              onSelected: (_) => setState(() {
                                _course = null;
                                _load();
                              }),
                            ),
                            for (final co in courses) ...[
                              const SizedBox(width: 6),
                              ChoiceChip(
                                label: Text(co),
                                selected: _course == co,
                                onSelected: (_) => setState(() {
                                  _course = co;
                                  _load();
                                }),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppTextField(
                        dense: true,
                        hint: L(
                          'بحث باسم الطالب',
                          'Search by name',
                        ).of(context),
                        onChanged: (v) => setState(() => _search = v.trim()),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        L(
                          'معدل الشعبة ${fmtNum(d.dblOr('classAverage'))}',
                          'Class average ${fmtNum(d.dblOr('classAverage'))}',
                        ).of(context),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      const SizedBox(height: 8),
                      for (final st in students)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _QuarterCard(
                            row: st,
                            onPrint: () => downloadAndOpen(
                              context,
                              'export.export_quarter_report_card',
                              {
                                'student': st.str('student'),
                                'quarter': _quarter,
                                'student_group': _group,
                              },
                              fallbackName: 'quarter-${st.str('student')}.pdf',
                            ),
                          ),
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

class _QuarterCard extends StatelessWidget {
  const _QuarterCard({required this.row, required this.onPrint});

  final Map<String, dynamic> row;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final subjects = row.obj('subjects');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.str('studentName', row.str('student')),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              Num(
                '${fmtNum(row.dblOr('total'))} / ${fmtNum(row.dblOr('outOf'))}',
                style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
              ),
              IconButton(
                tooltip: L('طباعة الشهادة', 'Print certificate').of(context),
                onPressed: onPrint,
                icon: Icon(Icons.print_rounded, color: c.primary, size: 20),
              ),
            ],
          ),
          for (final e in subjects.entries)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8, top: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      e.key,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ),
                  Num(
                    // On the certificate's scale, as printed; the raw
                    // term marks only for an older server.
                    asMap(e.value)['passFail'] == true
                        ? asMap(e.value).str('verdict')
                        : asMap(e.value)['certificateMarks'] != null
                        ? '${fmtNum(asMap(e.value).dblOr('certificateMarks'))} / ${fmtNum(asMap(e.value).dblOr('certificateTotal'))}'
                        : '${fmtNum(asMap(e.value).dblOr('marks'))} / ${fmtNum(asMap(e.value).dblOr('totalMarks'))}',
                    style: TextStyle(fontSize: 12, color: c.fg),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
