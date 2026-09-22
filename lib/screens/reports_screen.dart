import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// Reports: KPI tiles, a monthly attendance bar chart and per-subject
/// performance bars — the prototype's `isReports` branch.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<_ReportsData> _future;
  bool _loaded = false;

  // التحميل يقرأ `Strings.of(context)`، وهي تسجّل اعتماداً على
  // `Localizations` فلا تجوز قبل اكتمال `initState`. و`didChangeDependencies`
  // تعمل بعدها وقبل أول `build`، فهي موضع التحميل الأول.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _future = _load();
  }

  Future<_ReportsData> _load() async {
    final api = context.read<Api>();
    // نلتقط النصوص قبل الانتظار: context بعد await غير آمن.
    final strings = Strings.of(context);
    // Each panel comes from its own endpoint; one failing should not blank the
    // whole screen, so they are gathered independently.
    final overview = await api.reportsOverview();
    Map<String, dynamic> attendance = const {};
    Map<String, dynamic> academic = const {};
    try {
      attendance = await api.attendanceSummary();
    } catch (_) {
      /* panel omitted below */
    }
    try {
      academic = await api.academicReport();
    } catch (_) {
      /* panel omitted below */
    }
    return _ReportsData(
      overview: overview,
      attendance: attendance,
      academic: academic,
      s: strings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<_ReportsData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Row(
                children: [
                  Expanded(child: Skeleton(height: 92, radius: 19)),
                  SizedBox(width: 11),
                  Expanded(child: Skeleton(height: 92, radius: 19)),
                ],
              ),
              SizedBox(height: 13),
              Skeleton(height: 200, radius: 20),
              SizedBox(height: 13),
              Skeleton(height: 180, radius: 20),
            ],
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadReports,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data!;
        final kpis = data.kpis;
        final trend = data.attendanceTrend;
        final performance = data.performance;

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            if (kpis.isNotEmpty)
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 11,
                crossAxisSpacing: 11,
                childAspectRatio: 1.75,
                children: [
                  for (final kpi in kpis)
                    AppCard(
                      radius: 19,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            kpi.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.c.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Num(
                            kpi.$2,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: context.c.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            if (trend.isNotEmpty) ...[
              const SizedBox(height: 13),
              _BarChartCard(title: s.attendanceByMonth, bars: trend),
            ],
            if (performance.isNotEmpty) ...[
              const SizedBox(height: 13),
              _PerformanceCard(rows: performance),
            ],
            if (kpis.isEmpty && trend.isEmpty && performance.isEmpty)
              EmptyState(icon: Icons.analytics_rounded, title: s.notEnoughData),
          ],
        );
      },
    );
  }
}

/// Vertical bars, scaled against the largest value present.
class _BarChartCard extends StatelessWidget {
  const _BarChartCard({required this.title, required this.bars});

  final String title;
  final List<(String, double)> bars;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final maxValue = bars
        .map((b) => b.$2)
        .fold<double>(0, (a, b) => a > b ? a : b);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final bar in bars)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Num(
                            '${bar.$2.round()}%',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: c.muted,
                            ),
                          ),
                          const SizedBox(height: 7),
                          // Scale to the tallest bar, leaving headroom so a
                          // full-height bar still reads as a bar.
                          Container(
                            height: maxValue <= 0
                                ? 4
                                : (bar.$2 / maxValue * 84).clamp(4, 84),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            bar.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({required this.rows});

  final List<(String, double)> rows;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.performanceBySubject,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 11),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        rows[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                    Num(
                      '${rows[i].$2.round()}%',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Meter(value: rows[i].$2 / 100, color: c.accent),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportsData {
  _ReportsData({
    required this.overview,
    required this.attendance,
    required this.academic,
    required this.s,
  });

  /// نصوص الواجهة: تسميات المؤشّرات تُبنى هنا.
  final Strings s;

  final Map<String, dynamic> overview;
  final Map<String, dynamic> attendance;
  final Map<String, dynamic> academic;

  List<(String, String)> get kpis {
    final kpi = (overview['kpi'] ?? overview) as Map<String, dynamic>;
    num? value(String key) => kpi[key] as num?;
    return [
      if (value('students') != null)
        (s.studentCount, '${value('students')!.round()}'),
      if (value('teachers') != null)
        (s.teachers, '${value('teachers')!.round()}'),
      if (value('classes') != null)
        (s.sectionsTab, '${value('classes')!.round()}'),
      if (value('attendance_today') != null)
        (s.attendanceToday, '${value('attendance_today')!.round()}%'),
    ];
  }

  /// Month-by-month attendance, from either the reports or dashboard shape.
  List<(String, double)> get attendanceTrend {
    final raw =
        (attendance['trend'] ??
                attendance['rows'] ??
                attendance['months'] ??
                overview['attendance_trend'])
            as List?;
    if (raw == null) return const [];
    return raw.cast<Map<String, dynamic>>().map((row) {
      final label =
          (row['month'] ?? row['label'] ?? row['date']) as String? ?? '';
      final rate = (row['rate'] ?? row['present'] ?? row['value']) as num? ?? 0;
      return (label, rate.toDouble());
    }).toList();
  }

  List<(String, double)> get performance {
    final raw =
        (academic['performance'] ??
                academic['courses'] ??
                academic['subjects'] ??
                overview['performance'])
            as List?;
    if (raw == null) return const [];
    return raw.cast<Map<String, dynamic>>().map((row) {
      final label =
          (row['subject'] ?? row['course'] ?? row['label']) as String? ?? '';
      final value =
          (row['average'] ?? row['percentage'] ?? row['value']) as num? ?? 0;
      return (label, value.toDouble());
    }).toList();
  }
}
