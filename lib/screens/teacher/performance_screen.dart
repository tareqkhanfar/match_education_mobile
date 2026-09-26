import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension AppraisalApi on Api {
  /// ملف أداء المعلّم: `{summary, teaching, observations}`.
  Future<Map<String, dynamic>> performanceFile() async =>
      asMap(await client.get<dynamic>('appraisal.performance_file'));

  Future<Map<String, dynamic>> observation(String id) async => asMap(
    await client.get<dynamic>('appraisal.get_observation', {'observation': id}),
  );

  /// «اطّلعت على التقييم» مع ردّ اختياري.
  Future<Map<String, dynamic>> acknowledgeObservation(
    String id, {
    String? response,
  }) async => asMap(
    await client.post<dynamic>('appraisal.acknowledge', {
      'observation': id,
      'response': ?response,
    }),
  );
}

Tone _tone(double? p) => p == null
    ? Tone.muted
    : p >= 85
    ? Tone.success
    : p >= 70
    ? Tone.primary
    : p >= 50
    ? Tone.warm
    : Tone.danger;

/// ملف أدائي: الزيارات الصفية وملاحظات الإدارة، ونشاطي من سجلات النظام.
class PerformanceFileScreen extends StatefulWidget {
  const PerformanceFileScreen({super.key});

  @override
  State<PerformanceFileScreen> createState() => _PerformanceFileScreenState();
}

class _PerformanceFileScreenState extends State<PerformanceFileScreen> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() => context.read<Api>().performanceFile();

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future.then((_) {}, onError: (_) {});
      },
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
              onRetry: _reload,
            );
          }
          final d = snap.data!;
          final sum = d.obj('summary');
          final teach = d.obj('teaching');
          final obs = d.objs('observations');
          final trend = sum.strOr('trend');
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              StatRow(
                tiles: [
                  StatTile(
                    value: '${sum.integer('observations')}',
                    label: L('الزيارات', 'Visits').of(context),
                  ),
                  StatTile(
                    value: sum.dblOr('average_percent') == null
                        ? '—'
                        : '${fmtNum(sum.dblOr('average_percent'))}%',
                    label: L('متوسط التقييم', 'Average').of(context),
                    tone: _tone(sum.dblOr('average_percent')),
                  ),
                  StatTile(
                    value: '${teach.integer('students')}',
                    label: L('طلابي', 'My pupils').of(context),
                    tone: Tone.info,
                  ),
                ],
              ),
              if (sum.integer('awaiting_response') > 0) ...[
                const SizedBox(height: 12),
                AppCard(
                  color: c.primarySoft,
                  borderColor: Colors.transparent,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.mark_chat_unread_rounded, color: c.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          L(
                            'لديك ${sum.integer('awaiting_response')} تقييم بانتظار اطّلاعك — افتحه وسجّل ملاحظتك.',
                            '${sum.integer('awaiting_response')} visit report(s) await you — open and respond.',
                          ).of(context),
                          style: TextStyle(fontSize: 12.5, color: c.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SectionLabel(
                L('الزيارات الصفية', 'Classroom visits').of(context),
              ),
              if (obs.isEmpty)
                EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: L('لا توجد زيارات بعد', 'No visits yet').of(context),
                  subtitle: L(
                    'ستظهر هنا ملاحظات الإدارة بعد أول زيارة صفية.',
                    'The office’s notes appear here after the first visit.',
                  ).of(context),
                ),
              for (final o in obs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    onTap: () async {
                      await pushPage<void>(
                        context,
                        ObservationScreen(id: o.str('id')),
                      );
                      if (mounted) _reload();
                    },
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                o.str('type_label'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            if (o.str('status') == 'Shared')
                              Pill(
                                L('جديد', 'New').of(context),
                                tone: Tone.info,
                              ),
                            const SizedBox(width: 6),
                            Num(
                              '${fmtNum(o.dblOr('percent'))}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          [
                            if (o.str('date').isNotEmpty) ltr(o.str('date')),
                            o.str('course'),
                            o.str('student_group'),
                            o.str('rating'),
                          ].where((x) => x.isNotEmpty).join(' · ').bidi,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                        const SizedBox(height: 8),
                        Meter(
                          value: (o.dbl('percent') / 100).clamp(0, 1),
                          color: c.tone(_tone(o.dblOr('percent'))).$2,
                          height: 6,
                        ),
                      ],
                    ),
                  ),
                ),
              SectionLabel(L('نشاطي التدريسي', 'My teaching').of(context)),
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (final (key, label) in [
                      ('classes', L('الشُعب', 'Sections')),
                      ('subjects', L('المواد', 'Subjects')),
                      ('students', L('الطلاب', 'Pupils')),
                      ('assignments', L('الواجبات المُنشأة', 'Homework set')),
                      (
                        'marks_entered',
                        L('العلامات المُدخلة', 'Marks entered'),
                      ),
                      (
                        'terms_submitted',
                        L('الفصول المُرحّلة', 'Terms handed in'),
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                label.of(context),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: c.muted,
                                ),
                              ),
                            ),
                            Num(
                              '${teach.integer(key)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (trend != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          switch (trend) {
                            'up' => L(
                              'أداؤك في تحسّن مقارنة بالزيارة السابقة',
                              'Better than the previous visit',
                            ),
                            'down' => L(
                              'انخفاض طفيف مقارنة بالزيارة السابقة',
                              'Slightly below the previous visit',
                            ),
                            _ => L('أداء مستقر', 'Steady'),
                          }.of(context),
                          style: TextStyle(
                            fontSize: 12,
                            color: trend == 'up' ? c.success : c.warm,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// تقرير زيارة: المعايير، نقاط القوة وجوانب التحسين، وردّ المعلّم.
class ObservationScreen extends StatefulWidget {
  const ObservationScreen({super.key, required this.id});

  final String id;

  @override
  State<ObservationScreen> createState() => _ObservationScreenState();
}

class _ObservationScreenState extends State<ObservationScreen> {
  late Future<Map<String, dynamic>> _future = context.read<Api>().observation(
    widget.id,
  );
  final _response = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _response.dispose();
    super.dispose();
  }

  Future<void> _acknowledge() async {
    setState(() => _saving = true);
    final api = context.read<Api>();
    final text = _response.text.trim();
    final res = await runAction(
      context,
      () => api.acknowledgeObservation(
        widget.id,
        response: text.isEmpty ? null : text,
      ),
      success: L('تم تسجيل اطّلاعك.', 'Marked as read.').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) _future = api.observation(widget.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: L('تقرير الزيارة', 'Visit report').of(context),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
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
          final d = snap.data!;
          final open = d.str('status') == 'Shared';
          if (open && _response.text.isEmpty) {
            _response.text = d.str('teacher_response');
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.tone(_tone(d.dblOr('percent'))).$1,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Num(
                        '${fmtNum(d.dblOr('percent'))}%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: c.tone(_tone(d.dblOr('percent'))).$2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.str('type_label'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            d.str('rating'),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            [
                              if (d.str('date').isNotEmpty) ltr(d.str('date')),
                              d.str('course'),
                              d.str('student_group'),
                            ].where((x) => x.isNotEmpty).join(' · ').bidi,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    Pill(
                      d.str('status_label', d.str('status')),
                      tone: d.str('status') == 'Acknowledged'
                          ? Tone.success
                          : Tone.info,
                    ),
                  ],
                ),
              ),
              SectionLabel(L('المعايير', 'Criteria').of(context)),
              for (final cr in d.objs('criteria'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cr.str('criterion'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            Num(
                              '${fmtNum(cr.dblOr('score'))} / ${fmtNum(cr.dblOr('max_score'))}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Meter(
                          value: cr.dbl('max_score') == 0
                              ? 0
                              : (cr.dbl('score') / cr.dbl('max_score')).clamp(
                                  0,
                                  1,
                                ),
                          color: c.primary,
                          height: 5,
                        ),
                        if (cr.str('comment').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              cr.str('comment'),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              for (final (key, label, tone) in [
                ('strengths', L('نقاط القوة', 'Strengths'), Tone.success),
                ('improvements', L('جوانب التحسين', 'To improve'), Tone.warm),
                ('action_plan', L('خطة العمل', 'Action plan'), Tone.info),
              ])
                if (d.str(key).isNotEmpty) ...[
                  SectionLabel(label.of(context)),
                  AppCard(
                    color: c.tone(tone).$1,
                    borderColor: Colors.transparent,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      d.str(key),
                      style: TextStyle(fontSize: 13, height: 1.6, color: c.fg),
                    ),
                  ),
                ],
              if (open) ...[
                FieldLabel(
                  L(
                    'ردّك على التقييم (اختياري)',
                    'Your reply (optional)',
                  ).of(context),
                ),
                AppTextField(controller: _response, lines: 3),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: L('اطّلعت على التقييم', 'I have read it').of(context),
                  icon: Icons.done_all_rounded,
                  loading: _saving,
                  onPressed: _saving ? null : _acknowledge,
                ),
              ] else if (d.str('teacher_response').isNotEmpty) ...[
                SectionLabel(L('ردّي', 'My reply').of(context)),
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    d.str('teacher_response'),
                    style: TextStyle(fontSize: 13, height: 1.6, color: c.fg),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
