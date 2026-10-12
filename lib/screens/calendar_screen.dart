import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/agenda_api.dart';
import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import 'agenda_event_sheet.dart';

/// التقويم الدراسي والأجندة.
///
/// كل يوم قد يحمل أحداثاً من نوع — عطلة، امتحانات، نشاط، رحلة، اجتماع —
/// والنوع يقول ما يفعله الحدث: العطلة تُغلق اليوم للحضور والحصص والامتحانات،
/// والرحلة تُعلّق حصص الشعبة، وفترة الامتحانات تظهر في جدولتها. المكتب
/// يعدّل، وغيره يرى ما يخصّه. أنواع الأجندة وأثرها تُدار من الويب.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// أول يوم في شبكة الشهر: الأحد الذي يسبق أول الشهر (أسبوع المدرسة يبدأ الأحد).
DateTime _gridStart(DateTime month) {
  final first = DateTime(month.year, month.month);
  return DateTime(first.year, first.month, first.day - first.weekday % 7);
}

class _CalendarScreenState extends State<CalendarScreen> {
  AgendaOptions? _options;
  Object? _optionsError;

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  List<AgendaEvent>? _monthEvents;
  Object? _monthError;
  bool _monthLoading = false;
  int _monthToken = 0;

  List<AgendaEvent>? _upcoming;
  Object? _upcomingError;

  /// أنواع أخفاها المستخدم من الدليل.
  final Set<String> _hidden = {};
  bool _showWeekly = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Api get _api => context.read<Api>();

  Future<void> _loadAll() =>
      Future.wait([_loadOptions(), _loadMonth(), _loadUpcoming()]);

  Future<void> _loadOptions() async {
    try {
      final o = await _api.agendaOptions();
      if (mounted) {
        setState(() {
          _options = o;
          _optionsError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _optionsError = e);
    }
  }

  Future<void> _loadMonth() async {
    final token = ++_monthToken;
    final start = _gridStart(_month);
    final end = DateTime(start.year, start.month, start.day + 41);
    setState(() {
      _monthLoading = true;
      _monthError = null;
    });
    try {
      final events = await _api.agendaEvents(
        from: isoDate(start),
        to: isoDate(end),
      );
      if (!mounted || token != _monthToken) return;
      setState(() {
        _monthEvents = events;
        _monthLoading = false;
      });
    } catch (e) {
      if (!mounted || token != _monthToken) return;
      setState(() {
        _monthError = e;
        _monthLoading = false;
      });
    }
  }

  /// الأشهر القادمة، لقائمة «القادم» — مستقلة عن الشهر المعروض.
  Future<void> _loadUpcoming() async {
    final today = _dayOf(DateTime.now());
    try {
      final events = await _api.agendaEvents(
        from: isoDate(today),
        to: isoDate(DateTime(today.year, today.month, today.day + 120)),
      );
      if (mounted) {
        setState(() {
          _upcoming = events;
          _upcomingError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _upcomingError = e);
    }
  }

  void _moveMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _loadMonth();
  }

  void _thisMonth() {
    final now = DateTime.now();
    setState(() => _month = DateTime(now.year, now.month));
    _loadMonth();
  }

  bool _visible(AgendaEvent ev) =>
      !_hidden.contains(ev.type) && (_showWeekly || !ev.isWeekly);

  // --- opening things --------------------------------------------------------

  Future<void> _edit({AgendaEvent? event, DateTime? date}) async {
    final o = _options;
    if (o == null) return;
    final res = await showAppSheet<AgendaSheetResult>(
      context,
      child: AgendaEventSheet(options: o, event: event, date: date),
    );
    if (res == null || !mounted) return;
    showAppToast(context, switch (res) {
      AgendaSheetResult.deleted => L('حُذف الحدث', 'Event deleted').of(context),
      AgendaSheetResult.saved when event == null => L(
        'أُضيف الحدث إلى الأجندة',
        'Added to the agenda',
      ).of(context),
      AgendaSheetResult.saved => L(
        'تم تحديث الحدث',
        'Event updated',
      ).of(context),
    });
    _loadMonth();
    _loadUpcoming();
  }

  void _open(AgendaEvent ev) {
    if ((_options?.canEdit ?? false) && ev.isEvent) {
      _edit(event: ev);
    } else {
      showAppSheet<void>(
        context,
        child: AgendaDetailsSheet(event: ev, options: _options),
      );
    }
  }

  /// يوم فارغ يفتح للمكتب حدثاً جديداً مباشرة؛ ويوم فيه أحداث يعرضها كاملة
  /// (الأسماء في الشبكة مقصوصة على الهاتف)، ومنها يُضاف حدث آخر.
  Future<void> _openDay(DateTime day, List<AgendaEvent> events) async {
    final canEdit = _options?.canEdit ?? false;
    if (events.isEmpty) {
      if (canEdit) await _edit(date: day);
      return;
    }
    final picked = await showAppSheet<Object>(
      context,
      child: _DaySheet(day: day, events: events, canEdit: canEdit),
    );
    if (!mounted || picked == null) return;
    if (picked is AgendaEvent) {
      _open(picked);
    } else {
      await _edit(date: day);
    }
  }

  // --- build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = _options;
    if (o == null) {
      if (_optionsError != null) {
        return ErrorView(
          error: _optionsError,
          title: s.cannotLoadCalendar,
          onRetry: () {
            setState(() => _optionsError = null);
            _loadAll();
          },
        );
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
        children: const [
          Skeleton(height: 64, radius: 16),
          SizedBox(height: 12),
          Skeleton(height: 380, radius: 20),
          SizedBox(height: 12),
          Skeleton(height: 68, radius: 16),
        ],
      );
    }

    final c = context.c;
    final today = _dayOf(DateTime.now());
    final todayKey = isoDate(today);

    // ما يقع في كل يوم من أيام الشبكة. العطل الأسبوعية تُظلّل اليوم ولا
    // تأخذ مكان حدث.
    final byDay = <String, List<AgendaEvent>>{};
    final weekly = <String, AgendaEvent>{};
    for (final ev in (_monthEvents ?? const <AgendaEvent>[]).where(_visible)) {
      for (final d in ev.days) {
        final key = isoDate(d);
        if (ev.isWeekly) {
          weekly[key] = ev;
        } else {
          (byDay[key] ??= []).add(ev);
        }
      }
    }

    final upcoming = (_upcoming ?? const <AgendaEvent>[])
        .where((e) => !e.isWeekly && _visible(e))
        .where((e) => !(e.end ?? today).isBefore(today))
        .take(30)
        .toList();
    final todays = upcoming
        .where((e) => !(e.start ?? today).isAfter(today))
        .toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 26),
        children: [
          if (o.canEdit) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    L(
                      'اضغط على يوم لإضافة حدث، وعلى الحدث لتعديله',
                      'Tap a day to add an event, an event to edit it',
                    ).of(context),
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ),
                const SizedBox(width: 8),
                ToolButton(
                  icon: Icons.add_rounded,
                  label: L('حدث جديد', 'New event').of(context),
                  onTap: () => _edit(date: today),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (todays.isNotEmpty) ...[
            _TodayBanner(events: todays, onOpen: _open),
            const SizedBox(height: 12),
          ],
          _Stats(
            upcoming: _upcoming ?? const [],
            month: _monthEvents ?? const [],
            monthStart: _month,
          ),
          const SizedBox(height: 12),
          // الأنواع دليلُ ألوان ومرشّح معاً.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in o.types.where((t) => t.isActive))
                _LegendChip(
                  label: t.label,
                  color: t.color,
                  off: _hidden.contains(t.key),
                  onTap: () => setState(() {
                    if (!_hidden.remove(t.key)) _hidden.add(t.key);
                  }),
                ),
              _LegendChip(
                label: L('العطل الأسبوعية', 'Weekly days off').of(context),
                color: 'gray',
                off: !_showWeekly,
                onTap: () => setState(() => _showWeekly = !_showWeekly),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MonthHeader(
                  month: _month,
                  isCurrent:
                      _month.year == today.year && _month.month == today.month,
                  onPrev: () => _moveMonth(-1),
                  onNext: () => _moveMonth(1),
                  onToday: _thisMonth,
                ),
                SizedBox(
                  height: 2,
                  child: _monthLoading
                      ? LinearProgressIndicator(
                          minHeight: 2,
                          color: c.primary,
                          backgroundColor: c.primarySoft,
                        )
                      : null,
                ),
                const SizedBox(height: 6),
                if (_monthError != null)
                  ErrorView(
                    error: _monthError,
                    title: s.cannotLoadCalendar,
                    onRetry: _loadMonth,
                  )
                else
                  _MonthGrid(
                    month: _month,
                    todayKey: todayKey,
                    byDay: byDay,
                    weekly: weekly,
                    onDay: _openDay,
                    onEvent: _open,
                  ),
              ],
            ),
          ),
          SectionLabel(L('القادم', 'Coming up').of(context)),
          if (_upcomingError != null && _upcoming == null)
            ErrorView(
              error: _upcomingError,
              title: s.cannotLoadCalendar,
              onRetry: _loadUpcoming,
            )
          else if (_upcoming == null)
            const Skeleton(height: 68, radius: 16)
          else if (upcoming.isEmpty)
            EmptyState(
              icon: Icons.event_available_rounded,
              title: L('لا أحداث قادمة', 'Nothing coming up').of(context),
              subtitle: o.canEdit
                  ? L(
                      'أضف عطلة أو امتحانات أو نشاطاً من زر «حدث جديد».',
                      'Add a holiday, exams or an activity with «New event».',
                    ).of(context)
                  : L(
                      'لا شيء على الأجندة بعد.',
                      'Nothing on the agenda yet.',
                    ).of(context),
            )
          else
            ..._grouped(context, upcoming, today),
        ],
      ),
    );
  }

  /// القادم مجمّعاً بالشهر.
  List<Widget> _grouped(
    BuildContext context,
    List<AgendaEvent> events,
    DateTime today,
  ) {
    final c = context.c;
    final out = <Widget>[];
    String? last;
    for (final ev in events) {
      final start = ev.start ?? today;
      final label = agendaMonth(context, start.isBefore(today) ? today : start);
      if (label != last) {
        out.add(
          Padding(
            padding: EdgeInsets.only(top: last == null ? 0 : 8, bottom: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: c.muted,
              ),
            ),
          ),
        );
        last = label;
      }
      out
        ..add(_EventRow(event: ev, onTap: () => _open(ev)))
        ..add(const SizedBox(height: 9));
    }
    return out;
  }
}

// --- the month ---------------------------------------------------------------------

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.isCurrent,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final DateTime month;
  final bool isCurrent;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        IconButton(
          tooltip: L('الشهر السابق', 'Previous month').of(context),
          onPressed: onPrev,
          // الأيقونة تنعكس وحدها في العربية (matchTextDirection).
          icon: Icon(Icons.chevron_left_rounded, color: c.muted),
        ),
        Expanded(
          child: Text(
            agendaMonth(context, month),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        if (!isCurrent)
          TextButton(
            onPressed: onToday,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              L('اليوم', 'Today').of(context),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        IconButton(
          tooltip: L('الشهر التالي', 'Next month').of(context),
          onPressed: onNext,
          icon: Icon(Icons.chevron_right_rounded, color: c.muted),
        ),
      ],
    );
  }
}

const _weekAr = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];
const _weekEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/// الشهر شبكةً: ستة أسابيع دائماً حتى لا يتغيّر ارتفاعها بين شهر وآخر.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.todayKey,
    required this.byDay,
    required this.weekly,
    required this.onDay,
    required this.onEvent,
  });

  final DateTime month;
  final String todayKey;
  final Map<String, List<AgendaEvent>> byDay;
  final Map<String, AgendaEvent> weekly;
  final void Function(DateTime day, List<AgendaEvent> events) onDay;
  final ValueChanged<AgendaEvent> onEvent;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final names = Strings.of(context).isArabic ? _weekAr : _weekEn;
    final start = _gridStart(month);
    return Column(
      children: [
        Row(
          children: [
            for (final n in names)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    n,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: c.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var w = 0; w < 6; w++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final d = DateTime(
                        start.year,
                        start.month,
                        start.day + w * 7 + i,
                      );
                      final key = isoDate(d);
                      final events = byDay[key] ?? const <AgendaEvent>[];
                      final off = weekly[key];
                      return _DayCell(
                        key: ValueKey('agenda-day-$key'),
                        date: d,
                        events: events,
                        weeklyOff: off != null,
                        muted: d.month != month.month,
                        today: key == todayKey,
                        onTap: () => onDay(d, [...events, ?off]),
                        onEvent: onEvent,
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.date,
    required this.events,
    required this.weeklyOff,
    required this.muted,
    required this.today,
    required this.onTap,
    required this.onEvent,
  });

  final DateTime date;
  final List<AgendaEvent> events;
  final bool weeklyOff;
  final bool muted;
  final bool today;
  final VoidCallback onTap;
  final ValueChanged<AgendaEvent> onEvent;

  static const _height = 70.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final closed = events.any((e) => e.closesSchool);
    // ثلاثة أحداث تتسع؛ أكثر منها: اثنان و«+N».
    final shown = events.length <= 3 ? events : events.take(2).toList();
    final more = events.length - shown.length;
    final bg = closed ? c.dangerSoft : (weeklyOff ? c.secondary : c.card);
    return Padding(
      padding: const EdgeInsets.all(1.5),
      child: Opacity(
        opacity: muted ? 0.4 : 1,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(
              color: today ? c.primary : c.border,
              width: today ? 1.6 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: _height,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2.5, 3, 2.5, 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 15,
                      child: Text(
                        '${date.day}',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: today ? FontWeight.w900 : FontWeight.w700,
                          color: today ? c.primary : c.fg,
                        ),
                      ),
                    ),
                    for (final ev in shown) ...[
                      const SizedBox(height: 2),
                      _CellChip(event: ev, onTap: () => onEvent(ev)),
                    ],
                    if (more > 0) ...[
                      const SizedBox(height: 2),
                      SizedBox(
                        height: 13,
                        child: Text(
                          ltr('+$more'),
                          style: TextStyle(
                            fontSize: 9.5,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: c.muted,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CellChip extends StatelessWidget {
  const _CellChip({required this.event, required this.onTap});

  final AgendaEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = agendaTone(context, event.color);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: event.tentative ? 0.65 : 1,
        child: Container(
          height: 13,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          alignment: AlignmentDirectional.centerStart,
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            event.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 8.5,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: t.fg,
            ),
          ),
        ),
      ),
    );
  }
}

// --- pieces ------------------------------------------------------------------------

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.label,
    required this.color,
    required this.off,
    required this.onTap,
  });

  final String label;
  final String color;
  final bool off;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = agendaTone(context, color);
    return Tooltip(
      message: off
          ? L('إظهار', 'Show').of(context)
          : L('إخفاء', 'Hide').of(context),
      child: Material(
        color: off ? Colors.transparent : t.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: off ? c.border : Colors.transparent),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Opacity(
            opacity: off ? 0.5 : 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: t.dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: off ? c.muted : t.fg,
                      decoration: off ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({
    required this.upcoming,
    required this.month,
    required this.monthStart,
  });

  final List<AgendaEvent> upcoming;
  final List<AgendaEvent> month;
  final DateTime monthStart;

  @override
  Widget build(BuildContext context) {
    final today = _dayOf(DateTime.now());
    final in30 = DateTime(today.year, today.month, today.day + 30);
    final in7 = DateTime(today.year, today.month, today.day + 7);
    final closed = <String>{};
    for (final ev in upcoming) {
      if (!ev.closesSchool || ev.isWeekly) continue;
      for (final d in ev.days) {
        if (!d.isBefore(today) && !d.isAfter(in30)) closed.add(isoDate(d));
      }
    }
    final monthEnd = DateTime(monthStart.year, monthStart.month + 1, 0);
    final inMonth = month.where(
      (e) =>
          e.isEvent &&
          !(e.end ?? monthStart).isBefore(monthStart) &&
          !(e.start ?? monthEnd).isAfter(monthEnd),
    );
    final soon = upcoming.where(
      (e) =>
          e.isEvent &&
          !(e.end ?? today).isBefore(today) &&
          !(e.start ?? in7).isAfter(in7),
    );
    return StatRow(
      tiles: [
        StatTile(
          value: '${closed.length}',
          // تُعدّ خلال الثلاثين يوماً القادمة.
          label: L('أيام عطلة قادمة', 'Days off ahead').of(context),
          tone: Tone.warm,
        ),
        StatTile(
          value: '${inMonth.length}',
          label: L('أحداث هذا الشهر', 'Events this month').of(context),
          tone: Tone.primary,
        ),
        StatTile(
          value: '${soon.length}',
          label: L('خلال 7 أيام', 'In 7 days').of(context),
          tone: Tone.info,
        ),
      ],
    );
  }
}

class _TodayBanner extends StatelessWidget {
  const _TodayBanner({required this.events, required this.onOpen});

  final List<AgendaEvent> events;
  final ValueChanged<AgendaEvent> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final closed = events.where((e) => e.closesSchool).toList();
    final (bg, fg) = closed.isNotEmpty
        ? (c.successSoft, c.success)
        : (c.infoSoft, c.info);
    final first = closed.isNotEmpty ? closed.first : events.first;
    final text = closed.isNotEmpty
        ? L(
            'اليوم عطلة: ${first.title}',
            'Today is a holiday: ${first.title}',
          ).of(context)
        : '${L('اليوم', 'Today').of(context)}: ${events.map((e) => e.title).join('، ')}';
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onOpen(first),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                closed.isNotEmpty
                    ? Icons.celebration_rounded
                    : Icons.today_rounded,
                size: 22,
                color: fg,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// حدث في قائمة: لونه، وعنوانه، ومتى وأين، ونوعه ولمن.
class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.onTap});

  final AgendaEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ev = event;
    final t = agendaTone(context, ev.color);
    final title = ev.isWeekly
        ? L('عطلة أسبوعية', 'Weekly day off').of(context)
        : ev.title;
    return AppCard(
      radius: 14,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 5),
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: t.dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ev.tentative
                      ? '$title (${statusLabel(ev.status).of(context)})'
                      : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  agendaSpan(context, ev),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
                if (ev.location.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.place_outlined, size: 13, color: c.muted),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          ev.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TypeBadge(label: ev.typeLabel, color: ev.color),
              const SizedBox(height: 4),
              Text(
                audienceLabel(ev.audience, ev.audienceLabel).of(context),
                style: TextStyle(fontSize: 10.5, color: c.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// يوم واحد كاملاً: أحداثه بأسمائها، وللمكتب زر إضافة حدث فيه. تعيد الحدث
/// المختار، أو `true` لإضافة حدث.
class _DaySheet extends StatelessWidget {
  const _DaySheet({
    required this.day,
    required this.events,
    required this.canEdit,
  });

  final DateTime day;
  final List<AgendaEvent> events;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: agendaDate(context, day)),
          const SizedBox(height: 12),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: events.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) => _EventRow(
                event: events[i],
                onTap: () => Navigator.of(context).pop(events[i]),
              ),
            ),
          ),
          if (canEdit) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              label: L(
                'إضافة حدث في هذا اليوم',
                'Add an event on this day',
              ).of(context),
              icon: Icons.add_rounded,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ],
      ),
    );
  }
}
