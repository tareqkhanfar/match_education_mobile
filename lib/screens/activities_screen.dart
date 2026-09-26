import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/class_picker.dart';
import '../widgets/kit.dart';
import '../widgets/paged_list.dart';
import '../widgets/teacher_kit.dart';
import 'staff/activity_form_screen.dart';
import '../widgets/bidi_text.dart';

extension ActivitiesApi on Api {
  /// `{items, total}`؛ لكل نشاط عدد المسجّلين والانتظار والمقاعد، و
  /// `my_enrolments` تسجيلات المستخدم (أو أبنائه) فيه.
  Future<List<Map<String, dynamic>>> activities({
    String? type,
    String? search,
  }) async => asMap(
    await client.get<dynamic>('activities.list_activities', {
      'activity_type': ?type,
      if (search != null && search.isNotEmpty) 'search': search,
      'page_size': '50',
    }),
  ).objs('items');

  /// `{id, status, waitlisted}`.
  Future<Map<String, dynamic>> joinActivity(
    String activity, {
    String? student,
  }) async => asMap(
    await client.post<dynamic>('activities.register', {
      'activity': activity,
      'student': ?student,
    }),
  );

  /// `{id, promoted}` — من رُقّي من قائمة الانتظار إن وُجد.
  Future<Map<String, dynamic>> leaveActivity(String enrolment) async => asMap(
    await client.post<dynamic>('activities.withdraw', {'enrolment': enrolment}),
  );

  Future<Map<String, dynamic>> answerConsent(
    String enrolment, {
    required bool granted,
  }) async => asMap(
    await client.post<dynamic>('activities.give_consent', {
      'enrolment': enrolment,
      'granted': granted ? 1 : 0,
    }),
  );

  Future<Map<String, dynamic>> deleteActivity(String activity) async => asMap(
    await client.post<dynamic>('activities.delete_activity', {
      'activity': activity,
    }),
  );

  /// `{activity, rows, confirmed, waitlisted, awaiting_consent}`.
  Future<Map<String, dynamic>> participantsOf(String activity) async => asMap(
    await client.get<dynamic>('activities.participants', {
      'activity': activity,
    }),
  );

  Future<Map<String, dynamic>> markActivityAttendance(
    List<Map<String, dynamic>> entries,
  ) async => asMap(
    await client.post<dynamic>('activities.mark_attendance', {
      'entries': entries,
    }),
  );

  /// `{types, statuses, programs, groups, supervisors, audiences}`.
  Future<Map<String, dynamic>> activityOptions() async =>
      asMap(await client.get<dynamic>('activities.form_options'));

  Future<Map<String, dynamic>> saveActivityRecord(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('activities.save_activity', {
      'payload': payload,
    }),
  );
}

const _typeIcons = {
  'Trip': Icons.directions_bus_rounded,
  'Club': Icons.groups_rounded,
  'Competition': Icons.emoji_events_rounded,
  'Sports': Icons.sports_soccer_rounded,
  'Workshop': Icons.handyman_rounded,
  'Community Service': Icons.volunteer_activism_rounded,
};

const _typeTones = {
  'Trip': Tone.info,
  'Club': Tone.primary,
  'Competition': Tone.warm,
  'Sports': Tone.success,
};

/// العربية كما كتبها الخادم؛ الإنجليزية من ترجمة الرمز، وإلا الرمز نفسه.
String _label(BuildContext context, String code, String arabic) =>
    Strings.of(context).isArabic && arabic.isNotEmpty
    ? arabic
    : codeLabel(context, code);

Tone _enrolmentTone(String status) => switch (status) {
  'Confirmed' => Tone.success,
  'Waitlisted' => Tone.warm,
  'Withdrawn' => Tone.muted,
  _ => Tone.info,
};

/// الأنشطة والرحلات: الطالب يسجّل نفسه، ووليّ الأمر يسجّل ابنه ويوافق على
/// مشاركته، والطاقم ينشئ الأنشطة ويتابع المشاركين ويسجّل حضورهم.
class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({super.key});

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  late final Future<Map<String, dynamic>>? _options =
      isStaff(context.read<AppState>().role)
      ? context.read<Api>().activityOptions()
      : null;
  String? _type;
  String _search = '';
  String? _busy;
  Timer? _debounce;

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<Api>().activities(type: _type, search: _search);

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _run(
    String id,
    Future<Map<String, dynamic>> Function() op, {
    String? success,
  }) async {
    if (_busy != null) return;
    setState(() => _busy = id);
    final res = await runAction(context, op, success: success);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (res != null) _future = _load();
    });
  }

  /// الأبناء الذين يمكن تسجيلهم في [a]: الابن المختار في الترويسة، أو كل
  /// الأبناء حين يعرض وليّ الأمر «الكل» — ما عدا من سُجّل فعلاً.
  static List<ChildRef> signable(AppState app, Map<String, dynamic> a) {
    final taken = {
      for (final e in a.objs('my_enrolments'))
        if (e.str('status') != 'Withdrawn') e.str('student'),
    };
    final active = app.activeChild;
    return [
      for (final ch in app.children)
        if ((active == null || ch.id == active) && !taken.contains(ch.id)) ch,
    ];
  }

  Future<void> _join(Map<String, dynamic> a) async {
    final app = context.read<AppState>();
    final api = context.read<Api>();
    String? student;
    if (app.role == Role.parent) {
      final kids = signable(app, a);
      if (kids.isEmpty) return;
      student = kids.length == 1
          ? kids.single.id
          : await showAppSheet<String>(
              context,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SheetHeader(
                    title: L('سجّل من؟', 'Sign up which child?').of(context),
                  ),
                  for (final ch in kids)
                    ListTile(
                      leading: Monogram(monogram(ch.name), size: 36),
                      title: Text(ch.name),
                      onTap: () => Navigator.of(context).pop(ch.id),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            );
      if (student == null || !mounted) return;
    }
    await _run(
      a.str('id'),
      () => api.joinActivity(a.str('id'), student: student),
    );
  }

  Future<void> _leave(Map<String, dynamic> a, Map<String, dynamic> e) async {
    final ok = await confirmAction(
      context,
      title: L(
        'الانسحاب من «${a.str('title')}»؟',
        'Withdraw from “${a.str('title')}”?',
      ).of(context),
      body: L(
        'سيُلغى تسجيل ${e.str('student_name')}.',
        '${e.str('student_name')} will be taken off the list.',
      ).of(context),
      confirm: L('انسحاب', 'Withdraw').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    await _run(a.str('id'), () => api.leaveActivity(e.str('id')));
  }

  Future<void> _consent(
    Map<String, dynamic> a,
    Map<String, dynamic> e,
    bool yes,
  ) {
    final api = context.read<Api>();
    return _run(
      a.str('id'),
      () => api.answerConsent(e.str('id'), granted: yes),
      success: yes
          ? L('تمت الموافقة على المشاركة', 'Participation approved').of(context)
          : L('تم رفض المشاركة', 'Participation declined').of(context),
    );
  }

  Future<void> _edit([Map<String, dynamic>? a]) async {
    final saved = await pushPage<bool>(
      context,
      ActivityFormScreen(
        activity: a,
        initialGroup: a == null ? ClassFocus.of(context) : null,
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف «${a.str('title')}»؟',
        'Delete “${a.str('title')}”?',
      ).of(context),
      body: L(
        'لا يمكن التراجع عن هذا الإجراء.',
        'This cannot be undone.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    await _run(a.str('id'), () => api.deleteActivity(a.str('id')));
  }

  Future<void> _participants(Map<String, dynamic> a) async {
    await pushPage<void>(context, ActivityParticipantsScreen(activity: a));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final app = context.watch<AppState>();
    final staff = isStaff(app.role);
    final office = isBackOffice(app.role);
    final instructor = app.session?.scope.instructor;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          final rows = snap.data;
          final header = <Widget>[
            if (staff) ...[
              PrimaryButton(
                label: s.newActivity,
                icon: Icons.add_rounded,
                onPressed: app.periodWritable ? () => _edit() : null,
              ),
              const SizedBox(height: 10),
            ],
            if (rows != null) _kpis(rows, staff),
            const SizedBox(height: 10),
            SearchBox(
              hint: L('ابحث عن نشاط…', 'Search activities…').of(context),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () {
                  _search = v.trim();
                  if (mounted) _reload();
                });
              },
            ),
            if (_options != null) _typeFilter(),
            const SizedBox(height: 12),
          ];
          Widget body;
          if (snap.connectionState == ConnectionState.waiting && rows == null) {
            body = const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            );
          } else if (snap.hasError) {
            body = ErrorView(
              error: snap.error,
              title: s.cannotLoadActivities,
              onRetry: _reload,
            );
          } else if (rows!.isEmpty) {
            body = EmptyState(
              icon: Icons.confirmation_number_rounded,
              title: s.noActivities,
              subtitle: staff
                  ? L(
                      'أنشئ نشاطاً جديداً للبدء.',
                      'Create one to begin.',
                    ).of(context)
                  : s.activitiesAppearHere,
            );
          } else {
            body = Column(
              children: [
                for (final a in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ActivityCard(
                      activity: a,
                      role: app.role,
                      busy: _busy == a.str('id'),
                      onJoin: () => _join(a),
                      onLeave: (e) => _leave(a, e),
                      onConsent: (e, yes) => _consent(a, e, yes),
                      onParticipants: staff ? () => _participants(a) : null,
                      // الإدارة تعدّل كل نشاط، والمعلّم ما يشرف عليه.
                      onEdit:
                          app.periodWritable &&
                              (office ||
                                  (app.role == Role.teacher &&
                                      instructor != null &&
                                      a.str('supervisor') == instructor))
                          ? () => _edit(a)
                          : null,
                      onDelete: office ? () => _delete(a) : null,
                    ),
                  ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [...header, body],
          );
        },
      ),
    );
  }

  Widget _kpis(List<Map<String, dynamic>> rows, bool staff) {
    final mine = [for (final a in rows) ...a.objs('my_enrolments')];
    final tiles = [
      StatTile(
        value: '${rows.where((a) => a.flag('upcoming')).length}',
        label: L('قادمة', 'Upcoming').of(context),
      ),
      StatTile(
        value: '${rows.where((a) => a.flag('open')).length}',
        label: L('التسجيل مفتوح', 'Open').of(context),
        tone: Tone.success,
      ),
      if (staff) ...[
        StatTile(
          value: '${rows.fold<int>(0, (n, a) => n + a.integer('registered'))}',
          label: L('المسجّلون', 'Registered').of(context),
          tone: Tone.info,
        ),
        StatTile(
          value: '${rows.fold<int>(0, (n, a) => n + a.integer('waitlisted'))}',
          label: L('انتظار', 'Waitlist').of(context),
          tone: Tone.warm,
        ),
      ] else ...[
        StatTile(
          value: '${mine.length}',
          label: L('تسجيلاتي', 'My sign-ups').of(context),
          tone: Tone.info,
        ),
        StatTile(
          value:
              '${mine.where((e) => e.str('consent_status') == 'Pending').length}',
          label: L('بانتظار الموافقة', 'Awaiting consent').of(context),
          tone: Tone.warm,
        ),
      ],
    ];
    return Column(
      children: [
        StatRow(tiles: tiles.sublist(0, 2)),
        const SizedBox(height: 8),
        StatRow(tiles: tiles.sublist(2)),
      ],
    );
  }

  Widget _typeFilter() => FutureBuilder<Map<String, dynamic>>(
    future: _options,
    builder: (context, snap) {
      final types = snap.data?.objs('types') ?? const [];
      if (types.isEmpty) return const SizedBox.shrink();
      Widget chip(String? code, String label) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(
          label: Text(label),
          selected: _type == code,
          onSelected: (_) {
            _type = code;
            _reload();
          },
        ),
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            chip(null, L('كل الأنواع', 'All types').of(context)),
            for (final t in types)
              chip(
                t.str('code'),
                _label(context, t.str('code'), t.str('label')),
              ),
          ],
        ),
      );
    },
  );
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.role,
    required this.busy,
    required this.onJoin,
    required this.onLeave,
    required this.onConsent,
    this.onParticipants,
    this.onEdit,
    this.onDelete,
  });

  final Map<String, dynamic> activity;
  final Role role;
  final bool busy;
  final VoidCallback onJoin;
  final ValueChanged<Map<String, dynamic>> onLeave;
  final void Function(Map<String, dynamic> enrolment, bool yes) onConsent;
  final VoidCallback? onParticipants;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final a = activity;
    final type = a.str('type');
    final (bg, fg) = c.tone(_typeTones[type] ?? Tone.muted);
    final capacity = a.integer('capacity');
    final registered = a.integer('registered');
    final waitlisted = a.integer('waitlisted');
    final full = a.flag('full');
    final open = a.flag('open');
    final description = stripHtml(a.str('description')).trim();
    // كل تاريخ ووقت مقطع LTR مستقلّ، والكلمة العربية بينها تبقى RTL.
    final when = [
      ltr(a.str('start_date')),
      if (a.str('end_date').isNotEmpty &&
          a.str('end_date') != a.str('start_date'))
        '${L('إلى', 'to').of(context)} ${ltr(a.str('end_date'))}',
      if (a.str('from_time').isNotEmpty)
        '· ${ltr('${a.str('from_time')}${a.str('to_time').isNotEmpty ? '–${a.str('to_time')}' : ''}')}',
    ].join(' ');
    final enrolments = a.objs('my_enrolments');
    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _typeIcons[type] ?? Icons.confirmation_number_rounded,
                  size: 20,
                  color: fg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.str('title'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(when, style: TextStyle(fontSize: 12, color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Pill(
                // «مفتوح» في الخادم وقد فات آخر موعد: مغلق فعلياً.
                a.str('status') == 'Open' && !open
                    ? L('انتهى التسجيل', 'Registration over').of(context)
                    : _label(context, a.str('status'), a.str('status_label')),
                tone: open ? Tone.success : Tone.muted,
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  tooltip: L('خيارات', 'Options').of(context),
                  onSelected: (v) => v == 'edit' ? onEdit!() : onDelete!(),
                  itemBuilder: (context) => [
                    if (onEdit != null)
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(L('تعديل', 'Edit').of(context)),
                      ),
                    if (onDelete != null)
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          L('حذف', 'Delete').of(context),
                          style: TextStyle(color: c.danger),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Pill(
                _label(context, type, a.str('type_label')),
                tone: Tone.muted,
              ),
              if (a.str('location').isNotEmpty)
                Pill(a.str('location'), tone: Tone.muted),
              if (a.dbl('fee') > 0)
                Pill(
                  L(
                    'الرسوم ${money(a.dbl('fee'))}',
                    'Fee ${money(a.dbl('fee'))}',
                  ).of(context),
                  tone: Tone.info,
                ),
              if (a.flag('requires_consent'))
                Pill(
                  L(
                    'تحتاج موافقة ولي الأمر',
                    'Needs parental consent',
                  ).of(context),
                  tone: Tone.warm,
                ),
              if (a.str('registration_deadline').isNotEmpty && open)
                Pill(
                  L(
                    'آخر موعد ${ltr(a.str('registration_deadline'))}',
                    'Closes ${a.str('registration_deadline')}',
                  ).of(context),
                  tone: Tone.muted,
                ),
            ],
          ),
          if (capacity > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  L('المقاعد', 'Seats').of(context),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
                const Spacer(),
                Num(
                  '$registered/$capacity',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                if (waitlisted > 0)
                  Text(
                    L(
                      ' (+$waitlisted انتظار)',
                      ' (+$waitlisted waiting)',
                    ).of(context),
                    style: TextStyle(fontSize: 11.5, color: c.warm),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Meter(
              value: (registered / capacity).clamp(0, 1).toDouble(),
              color: full ? c.danger : c.primary,
            ),
          ],
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
            ),
          ],
          // ما يفعله المستخدم (أو أبناؤه) في هذا النشاط.
          for (final e in enrolments) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.str('student_name'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                      ),
                      Pill(
                        _label(context, e.str('status'), e.str('status_label')),
                        tone: _enrolmentTone(e.str('status')),
                      ),
                    ],
                  ),
                  if (a.flag('requires_consent') &&
                      e.str('consent_status') != 'Not Required') ...[
                    const SizedBox(height: 4),
                    Text(
                      _label(
                        context,
                        e.str('consent_status'),
                        e.str('consent_label'),
                      ),
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                  if (e.str('consent_status') == 'Pending' &&
                      role == Role.parent) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: busy ? null : () => onConsent(e, true),
                            child: Text(
                              L('أوافق على المشاركة', 'I approve').of(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: busy ? null : () => onConsent(e, false),
                          child: Text(L('رفض', 'Decline').of(context)),
                        ),
                      ],
                    ),
                  ] else if (e.str('status') != 'Withdrawn' &&
                      e.str('consent_status') != 'Pending')
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: busy ? null : () => onLeave(e),
                        child: Text(
                          L('انسحاب', 'Withdraw').of(context),
                          style: TextStyle(color: c.danger),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (onParticipants != null)
            OutlinedButton.icon(
              onPressed: onParticipants,
              icon: const Icon(Icons.groups_rounded, size: 18),
              label: Text(
                L(
                  'المشاركون ($registered)',
                  'Participants ($registered)',
                ).of(context),
              ),
            )
          else if (role == Role.student
              ? !enrolments.any((e) => e.str('status') != 'Withdrawn')
              : role == Role.parent &&
                    _ActivitiesScreenState.signable(
                      context.read<AppState>(),
                      a,
                    ).isNotEmpty)
            PrimaryButton(
              label: !open
                  ? L('التسجيل مغلق', 'Registration closed').of(context)
                  : full
                  ? L(
                      'مكتمل — الانضمام لقائمة الانتظار',
                      'Full — join the waitlist',
                    ).of(context)
                  : L('سجّل الآن', 'Sign up').of(context),
              loading: busy,
              onPressed: open && !busy ? onJoin : null,
            ),
        ],
      ),
    );
  }
}

/// المشاركون في نشاط: الحالة والموافقة، وتسجيل من حضر فعلاً.
class ActivityParticipantsScreen extends StatefulWidget {
  const ActivityParticipantsScreen({super.key, required this.activity});

  final Map<String, dynamic> activity;

  @override
  State<ActivityParticipantsScreen> createState() =>
      _ActivityParticipantsScreenState();
}

class _ActivityParticipantsScreenState
    extends State<ActivityParticipantsScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  final Map<String, bool> _attended = {};
  bool _saving = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().participantsOf(widget.activity.str('id'));

  Future<void> _save() async {
    if (_attended.isEmpty) return;
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.markActivityAttendance([
        for (final e in _attended.entries)
          {'id': e.key, 'attended': e.value ? 1 : 0},
      ]),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) {
        _attended.clear();
        _future = _load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.activity.str('title'),
      bottom: _attended.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: PrimaryButton(
                label: L(
                  'حفظ الحضور (${_attended.length})',
                  'Save attendance (${_attended.length})',
                ).of(context),
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: Strings.of(context).cannotLoadParticipants,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final d = snap.data!;
          final rows = d.objs('rows');
          final consent = d.obj('activity').flag('requires_consent');
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              StatRow(
                tiles: [
                  StatTile(
                    value: '${d.integer('confirmed')}',
                    label: L('مسجّلون', 'Registered').of(context),
                  ),
                  StatTile(
                    value: '${d.integer('waitlisted')}',
                    label: L('انتظار', 'Waitlist').of(context),
                    tone: Tone.warm,
                  ),
                  StatTile(
                    value: '${d.integer('awaiting_consent')}',
                    label: L(
                      'بانتظار الموافقة',
                      'Awaiting consent',
                    ).of(context),
                    tone: Tone.info,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                EmptyState(
                  icon: Icons.person_off_rounded,
                  title: Strings.of(context).noParticipantsYet,
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Material(
                    color: Colors.transparent,
                    child: Column(
                      children: [
                        for (final (i, r) in rows.indexed) ...[
                          if (i > 0) Divider(height: 1, color: c.border),
                          CheckboxListTile(
                            value: _attended[r.str('id')] ?? r.flag('attended'),
                            onChanged: r.str('status') == 'Withdrawn'
                                ? null
                                : (v) => setState(
                                    () => _attended[r.str('id')] = v ?? false,
                                  ),
                            title: Text(
                              r.str('student_name'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                            subtitle: Text(
                              [
                                _label(
                                  context,
                                  r.str('status'),
                                  r.str('status_label'),
                                ),
                                if (consent)
                                  _label(
                                    context,
                                    r.str('consent_status'),
                                    r.str('consent_label'),
                                  ),
                                if (r.str('notes').isNotEmpty) r.str('notes'),
                              ].join(' · ').bidi,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                            secondary: Text(
                              L('حضر', 'Came').of(context),
                              style: TextStyle(fontSize: 11, color: c.muted),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
