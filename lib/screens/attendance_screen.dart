import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'teacher/attendance_register.dart';
import '../widgets/bidi_text.dart';

/// Attendance means two different things depending on who is looking, exactly
/// as the prototype's `isStaff` / `isFamily` split has it:
///   • staff  — a register to mark, one row per student
///   • family — a personal record: rate, totals and a day-by-day log
class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AppState>().role;
    return isStaff(role) ? const AttendanceRegister() : const _FamilyRecord();
  }
}

class _FamilyRecord extends StatefulWidget {
  const _FamilyRecord();

  @override
  State<_FamilyRecord> createState() => _FamilyRecordState();
}

class _FamilyRecordState extends State<_FamilyRecord> {
  late Future<Map<String, dynamic>> _future;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<Map<String, dynamic>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().attendanceReport(student: app.viewedStudent);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 200, radius: 20),
              SizedBox(height: 13),
              Skeleton(height: 64, radius: 16),
              SizedBox(height: 10),
              Skeleton(height: 64, radius: 16),
            ],
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadAttendance,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data ?? const <String, dynamic>{};
        final summary = data['summary'] as Map<String, dynamic>? ?? const {};
        final rows = (data['rows'] as List?) ?? const [];

        num value(String key) => (summary[key] as num?) ?? 0;
        final rate = value('rate').toDouble();

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.termAttendanceRate,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                  const SizedBox(height: 8),
                  Num(
                    '${rate.round()}%',
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Meter(
                    value: rate / 100,
                    color: rate >= 90
                        ? c.success
                        : (rate >= 75 ? c.warm : c.danger),
                    height: 9,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          value: '${value('present').round()}',
                          label: s.daysPresent,
                          tone: Tone.success,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _Stat(
                          value: '${value('leave').round()}',
                          label: s.excused,
                          tone: Tone.warm,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _Stat(
                          value: '${value('absent').round()}',
                          label: s.absence,
                          tone: Tone.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            if (rows.isEmpty)
              EmptyState(
                icon: Icons.event_note_rounded,
                title: s.noAttendanceYet,
              )
            else
              for (final row in rows.cast<Map<String, dynamic>>()) ...[
                _LogRow(row: row),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.tone});

  final String value;
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Num(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.5, color: c.muted),
          ),
        ],
      ),
    );
  }
}

/// One day of the attendance log.
class _LogRow extends StatelessWidget {
  const _LogRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final present = (row['present'] as num?)?.toInt() ?? 0;
    final total = (row['total'] as num?)?.toInt() ?? 0;
    final rate = (row['rate'] as num?)?.toDouble() ?? 0;
    final absent = total - present;

    final (label, tone, icon) = absent <= 0
        ? (s.present, Tone.success, Icons.check_circle_rounded)
        : (rate >= 50
              ? (s.partial, Tone.warm, Icons.schedule_rounded)
              : (s.absence, Tone.danger, Icons.cancel_rounded));
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: fg),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  total > 0 ? s.presentOf(present, total) : s.todayRecord,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Num(
                  '${row['date'] ?? ''}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          Pill(label, tone: tone),
        ],
      ),
    );
  }
}
