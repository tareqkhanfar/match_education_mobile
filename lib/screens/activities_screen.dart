import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/activity_form.dart';
import '../widgets/kit.dart';

/// الأنشطة والرحلات المدرسية.
///
/// الطالب وولي الأمر يسجّلان ويوافقان؛ الكادر يرى قوائم المشاركين.
class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({super.key});

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  late Future<List<ActivityRow>> _future;
  String? _loadedFor;
  String? _busyId;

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

  Future<List<ActivityRow>> _load() => context.read<Api>().listActivities();

  Future<void> _withdraw(ActivityRow a) async {
    final s = Strings.of(context);
    final enrolment = a.enrolment;
    if (enrolment == null || _busyId != null) return;
    setState(() => _busyId = a.id);
    try {
      await context.read<Api>().withdrawActivity(enrolment);
      if (!mounted) return;
      showAppToast(context, s.registrationCancelled);
      setState(() {
        _future = _load();
      });
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// موافقة ولي الأمر على مشاركة ابنه — شرط لبعض الرحلات.
  Future<void> _consent(ActivityRow a) async {
    final s = Strings.of(context);
    final enrolment = a.enrolment;
    if (enrolment == null || _busyId != null) return;
    setState(() => _busyId = a.id);
    try {
      await context.read<Api>().giveConsent(enrolment);
      if (!mounted) return;
      showAppToast(context, s.consentRecorded);
      setState(() {
        _future = _load();
      });
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// نشاط جديد — للمعلّم والإدارة. المعلّم يفتحه لشعبه وصفوفه.
  Future<void> _create() async {
    final saved = await showActivityForm(context);
    if (saved == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _participants(ActivityRow a) async {
    await showAppSheet<void>(context, child: _ParticipantsSheet(activity: a));
  }

  Future<void> _register(ActivityRow a) async {
    final s = Strings.of(context);
    if (_busyId != null) return;
    setState(() => _busyId = a.id);
    final app = context.read<AppState>();
    try {
      await context.read<Api>().registerActivity(
        a.id,
        // ولي الأمر يسجّل باسم ابنه المختار؛ الطالب يسجّل نفسه.
        student: app.role == Role.parent ? app.activeChild : null,
      );
      if (!mounted) return;
      showAppToast(context, s.registeredIn(a.title));
      setState(() {
        _future = _load();
      });
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final role = context.watch<AppState>().role;
    final canRegister = role == Role.student || role == Role.parent;
    final staff = isStaff(role);

    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<List<ActivityRow>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(height: 13),
              itemBuilder: (_, _) => const Skeleton(height: 150, radius: 19),
            );
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              error: error,
              title: s.cannotLoadActivities,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final rows = snapshot.data ?? const <ActivityRow>[];
          final newButton = staff
              ? PrimaryButton(
                  label: s.newActivity,
                  icon: Icons.add_rounded,
                  onPressed: _create,
                )
              : null;
          if (rows.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                if (newButton != null) ...[
                  newButton,
                  const SizedBox(height: 20),
                ],
                EmptyState(
                  icon: Icons.confirmation_number_rounded,
                  title: s.noActivities,
                  subtitle: s.activitiesAppearHere,
                ),
              ],
            );
          }

          final offset = newButton == null ? 0 : 1;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: rows.length + offset,
            separatorBuilder: (_, _) => const SizedBox(height: 13),
            itemBuilder: (context, index) {
              if (index < offset) return newButton!;
              final i = index - offset;
              return _ActivityCard(
                activity: rows[i],
                canRegister: canRegister,
                isParent: role == Role.parent,
                staff: staff,
                busy: _busyId == rows[i].id,
                onRegister: () => _register(rows[i]),
                onWithdraw: () => _withdraw(rows[i]),
                onConsent: () => _consent(rows[i]),
                onParticipants: () => _participants(rows[i]),
              );
            },
          );
        },
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.canRegister,
    required this.isParent,
    required this.staff,
    required this.busy,
    required this.onRegister,
    required this.onWithdraw,
    required this.onConsent,
    required this.onParticipants,
  });

  final ActivityRow activity;
  final bool canRegister;
  final bool isParent;
  final bool staff;
  final bool busy;
  final VoidCallback onRegister;
  final VoidCallback onWithdraw;
  final VoidCallback onConsent;
  final VoidCallback onParticipants;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tone = activity.isOpen
        ? (activity.isFull ? Tone.warm : Tone.success)
        : Tone.muted;
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                child: Icon(_icon, size: 20, color: fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activity.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        activity.typeLabel,
                        activity.location,
                      ].where((v) => v != null && v.isNotEmpty).join(' · '),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Pill(activity.isFull ? s.full : activity.statusLabel, tone: tone),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              if (activity.whenLabel.isNotEmpty)
                _Fact(icon: Icons.event_rounded, text: activity.whenLabel),
              if (activity.fee > 0)
                _Fact(icon: Icons.payments_rounded, text: money(activity.fee)),
              if (activity.seatsLeft != null)
                _Fact(
                  icon: Icons.groups_rounded,
                  text: s.seatsLeft(activity.seatsLeft ?? 0, activity.capacity),
                ),
            ],
          ),
          if (activity.requiresConsent) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.info_rounded, size: 15, color: c.warm),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.needsGuardianConsent,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ),
              ],
            ),
          ],
          if (canRegister && activity.isOpen && !activity.registered) ...[
            const SizedBox(height: 13),
            PrimaryButton(
              label: activity.isFull ? s.listFull : s.registerMe,
              loading: busy,
              onPressed: activity.isFull ? null : onRegister,
            ),
          ],
          if (activity.registered) ...[
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: c.successSoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, size: 17, color: c.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.registered,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.success,
                      ),
                    ),
                  ),
                  if (activity.enrolment != null)
                    GestureDetector(
                      onTap: busy ? null : onWithdraw,
                      child: Text(
                        s.cancel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: c.danger,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // الموافقة مطلوبة ولم تُعطَ بعد: أظهرها لولي الأمر وحده.
            if (isParent &&
                activity.requiresConsent &&
                activity.consentGiven != true &&
                activity.enrolment != null) ...[
              const SizedBox(height: 10),
              PrimaryButton(
                label: s.iConsent,
                icon: Icons.verified_rounded,
                color: c.warm,
                foreground: const Color(0xFF3A2708),
                loading: busy,
                onPressed: onConsent,
              ),
            ],
          ],
          if (staff) ...[
            const SizedBox(height: 13),
            OutlinedButton(
              onPressed: onParticipants,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.primary,
                side: BorderSide(color: c.border),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.groups_rounded, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    s.participantsTitle(activity.registrations),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  IconData get _icon => switch (activity.type.toLowerCase()) {
    'trip' => Icons.directions_bus_rounded,
    'sport' || 'sports' => Icons.sports_soccer_rounded,
    'club' => Icons.groups_rounded,
    'competition' => Icons.emoji_events_rounded,
    _ => Icons.confirmation_number_rounded,
  };
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c.muted),
        const SizedBox(width: 5),
        Num(text, style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    );
  }
}

/// قائمة المشاركين في نشاط — للكادر.
class _ParticipantsSheet extends StatefulWidget {
  const _ParticipantsSheet({required this.activity});

  final ActivityRow activity;

  @override
  State<_ParticipantsSheet> createState() => _ParticipantsSheetState();
}

class _ParticipantsSheetState extends State<_ParticipantsSheet> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .activityParticipants(widget.activity.id);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: widget.activity.title),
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
                  final e = snapshot.error;
                  return ErrorView(error: e, title: s.cannotLoadParticipants);
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final rows =
                    ((data['items'] ?? data['participants']) as List?)
                        ?.cast<Map<String, dynamic>>() ??
                    const [];
                if (rows.isEmpty) {
                  return EmptyState(
                    icon: Icons.person_off_rounded,
                    title: s.noParticipantsYet,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 9),
                  itemBuilder: (context, i) {
                    final r = rows[i];
                    final name =
                        (r['student_name'] ?? r['student'] ?? '') as String;
                    final consent = r['consent_given'] == true;
                    return AppCard(
                      radius: 15,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Monogram(monogram(name), size: 36, fontSize: 12),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                          ),
                          if (widget.activity.requiresConsent)
                            Pill(
                              consent ? s.consented : s.awaitingConsent,
                              tone: consent ? Tone.success : Tone.warm,
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
