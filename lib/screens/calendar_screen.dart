import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';
import '../api/accounts_api.dart';
import '../widgets/teacher_kit.dart';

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

  void _reload() => setState(() {
    _future = _load();
  });

  /// Add a holiday, or change / remove one (the office only).
  Future<void> _edit({Map<String, dynamic>? holiday}) async {
    final res = await showAppSheet<_HolidayEdit>(
      context,
      child: _HolidaySheet(holiday: holiday),
    );
    if (res == null || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(
      context,
      () => res.delete
          ? api.deleteHoliday(holiday!['id'] as String)
          : api.saveHoliday(
              date: res.date,
              description: res.description,
              holiday: holiday?['id'] as String?,
            ),
    );
    if (done != null && mounted) _reload();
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
          final canEdit = d.all['canEdit'] == true;

          final list = ListView(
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
                  _HolidayRow(
                    holiday: h,
                    onTap: canEdit && h['weeklyOff'] != true
                        ? () => _edit(holiday: h)
                        : null,
                  ),
                  const SizedBox(height: 9),
                ],
              if (canEdit) const SizedBox(height: 70),
            ],
          );
          if (!canEdit) return list;
          return Stack(
            children: [
              Positioned.fill(child: list),
              Positioned(
                bottom: 18,
                left: 18,
                child: FilledButton.icon(
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(L('إضافة عطلة', 'Add a holiday').of(context)),
                ),
              ),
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
  const _HolidayRow({required this.holiday, this.onTap});

  final Map<String, dynamic> holiday;
  final VoidCallback? onTap;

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
        onTap: onTap,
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

class _HolidayEdit {
  const _HolidayEdit({
    this.date = '',
    this.description = '',
    this.delete = false,
  });
  final String date;
  final String description;
  final bool delete;
}

class _HolidaySheet extends StatefulWidget {
  const _HolidaySheet({this.holiday});

  final Map<String, dynamic>? holiday;

  @override
  State<_HolidaySheet> createState() => _HolidaySheetState();
}

class _HolidaySheetState extends State<_HolidaySheet> {
  late final _desc = TextEditingController(
    text: (widget.holiday?['description'] as String?) ?? '',
  );
  late DateTime? _date = DateTime.tryParse(
    (widget.holiday?['date'] as String?) ?? '',
  );

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final editing = widget.holiday != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: editing
              ? L('تعديل العطلة', 'Edit holiday').of(context)
              : L('عطلة جديدة', 'New holiday').of(context),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: _date ?? now,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 2),
            );
            if (picked != null) setState(() => _date = picked);
          },
          icon: const Icon(Icons.event_rounded),
          label: Num(
            _date == null
                ? L('اختر التاريخ', 'Pick the date').of(context)
                : _iso(_date!),
          ),
        ),
        const SizedBox(height: 10),
        AppTextField(
          controller: _desc,
          hint: L(
            'سبب العطلة (مثال: عيد المولد النبوي)',
            'Reason (e.g. a public holiday)',
          ).of(context),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _date == null
              ? null
              : () => Navigator.of(context).pop(
                  _HolidayEdit(
                    date: _iso(_date!),
                    description: _desc.text.trim().isEmpty
                        ? 'عطلة'
                        : _desc.text.trim(),
                  ),
                ),
          child: Text(L('حفظ', 'Save').of(context)),
        ),
        if (editing) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.danger),
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: L('حذف العطلة؟', 'Delete the holiday?').of(context),
                confirm: L('حذف', 'Delete').of(context),
                danger: true,
              );
              if (ok && context.mounted) {
                Navigator.of(context).pop(const _HolidayEdit(delete: true));
              }
            },
            child: Text(L('حذف العطلة', 'Delete holiday').of(context)),
          ),
        ],
      ],
    );
  }
}
