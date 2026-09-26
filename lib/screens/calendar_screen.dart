import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// التقويم الدراسي: العطل القادمة أولاً، ثم عطل العام كاملاً.
///
/// عطل نهاية الأسبوع تُميَّز عن العطل الرسمية، فقائمة فيها 108 سبت وجمعة
/// بلا تمييز لا تفيد أحداً.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late Future<_CalendarData> _future = _load();
  bool _showWeekly = false;

  Future<_CalendarData> _load() async {
    final api = context.read<Api>();
    final upcoming = await api.upcomingHolidays();
    Map<String, dynamic> all = const {};
    try {
      all = await api.holidays();
    } catch (_) {}
    return _CalendarData(upcoming: upcoming, all: all);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<_CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, _) => const Skeleton(height: 68, radius: 16),
            );
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.cannotLoadCalendar,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final d = snapshot.data!;
          final upcoming = d.upcomingList;
          final rest = _showWeekly ? d.allHolidays : d.officialHolidays;

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              if (d.todayIsHoliday)
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: c.successSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.celebration_rounded,
                        size: 22,
                        color: c.success,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          d.todayReason.isEmpty
                              ? s.todayIsHoliday
                              : s.todayHoliday(
                                  codeLabel(context, d.todayReason),
                                ),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (d.todayIsHoliday) const SizedBox(height: 14),
              if (upcoming.isNotEmpty) ...[
                Text(
                  s.upcomingHolidays,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 10),
                for (final h in upcoming.take(6)) ...[
                  _UpcomingCard(holiday: h),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.yearHolidays,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ),
                  // عطل نهاية الأسبوع تُخفى افتراضياً لأنها تغرق القائمة.
                  GestureDetector(
                    onTap: () => setState(() => _showWeekly = !_showWeekly),
                    child: Text(
                      _showWeekly ? s.hideWeekends : s.showAll,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (rest.isEmpty)
                EmptyState(icon: Icons.event_rounded, title: s.noHolidays)
              else
                for (final h in rest) ...[
                  _HolidayRow(holiday: h),
                  const SizedBox(height: 9),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.holiday});

  final Map<String, dynamic> holiday;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final inDays = (holiday['inDays'] as num?)?.toInt() ?? 0;
    final isToday = holiday['isToday'] == true;
    final tone = isToday ? Tone.success : (inDays <= 7 ? Tone.warm : Tone.info);
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.event_rounded, size: 18, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  holiday['reason'] == null
                      ? s.holiday
                      : codeLabel(context, holiday['reason'] as String),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Num(
                  '${holiday['date'] ?? ''}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          Pill(
            isToday ? s.today : (inDays == 1 ? s.tomorrow : s.inDays(inDays)),
            tone: tone,
          ),
        ],
      ),
    );
  }
}

class _HolidayRow extends StatelessWidget {
  const _HolidayRow({required this.holiday});

  final Map<String, dynamic> holiday;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final past = holiday['past'] == true;
    final weekly = holiday['weeklyOff'] == true;
    return Opacity(
      // العطل المنقضية تبقى مرئية لكن أقل بروزاً.
      opacity: past ? 0.55 : 1,
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            Icon(
              weekly ? Icons.weekend_rounded : Icons.flag_rounded,
              size: 16,
              color: weekly ? c.muted : c.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                (holiday['description'] ?? s.holiday) as String,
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
              '${holiday['date'] ?? ''}',
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarData {
  _CalendarData({required this.upcoming, required this.all});

  final Map<String, dynamic> upcoming;
  final Map<String, dynamic> all;

  bool get todayIsHoliday => upcoming['todayIsHoliday'] == true;
  String get todayReason => (upcoming['todayReason'] as String?) ?? '';

  List<Map<String, dynamic>> get upcomingList =>
      ((upcoming['holidays'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get allHolidays =>
      (((all['holidays'] ?? all['list']) as List?) ?? const [])
          .cast<Map<String, dynamic>>();

  /// العطل الرسمية دون السبت والجمعة.
  List<Map<String, dynamic>> get officialHolidays =>
      allHolidays.where((h) => h['weeklyOff'] != true).toList();
}
