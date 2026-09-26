import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../models/json.dart';
import '../state/app_state.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import 'staff/office_hours_screen.dart';
import 'appointment_book_screen.dart';
import '../widgets/bidi_text.dart';

/// المواعيد والساعات المكتبية.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

typedef _Data = ({List<Appointment> appointments, Map<String, dynamic> counts});

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  late Future<_Data> _future = _load();
  String? _status;

  Future<_Data> _load() =>
      context.read<Api>().listAppointments(status: _status);

  /// ردّ الموظّف: تأكيد، أو «تم اللقاء». الاعتذار له سببه في [_decline].
  Future<void> _decide(Appointment a, String status) async {
    final api = context.read<Api>();
    final ok = await runAction(context, () async {
      await api.setAppointmentStatus(a.id, status);
      return true;
    }, success: L('تم تحديث الموعد.', 'Appointment updated.').of(context));
    if (ok == true && mounted) _reload();
  }

  Future<void> _decline(Appointment a) async {
    // الورقة تملك حقلها: التخلّص منه هنا بينما الورقة تُغلق كان يكسرها.
    final text = await showAppSheet<String>(
      context,
      child: _DeclineSheet(subject: a.subject),
    );
    if (text == null || !mounted) return;
    final api = context.read<Api>();
    final ok = await runAction(context, () async {
      await api.setAppointmentStatus(
        a.id,
        'Declined',
        reason: text.isEmpty ? null : text,
      );
      return true;
    }, success: L('تم الاعتذار عن الموعد.', 'Declined.').of(context));
    if (ok == true && mounted) _reload();
  }

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _book() async {
    final booked = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AppointmentBookScreen()),
    );
    if (booked == true && mounted) _reload();
  }

  Future<void> _cancel(Appointment a) async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.cancelAppointment),
        content: Text(a.subject),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              s.cancelAppointment,
              style: TextStyle(color: context.c.danger),
            ),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await context.read<Api>().setAppointmentStatus(a.id, 'Cancelled');
      if (mounted) _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (_, _) => const Skeleton(height: 96, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final d = snapshot.data!;
        final open = d.appointments.where((a) => a.isOpen).toList();
        final done = d.appointments.where((a) => !a.isOpen).toList();
        final staff = isStaff(context.watch<AppState>().role);
        final staffHeader = <Widget>[
          if (staff) ...[
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const OfficeHoursScreen(),
                ),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.schedule_rounded, size: 19),
              label: Text(L('ساعاتي المكتبية', 'My office hours').of(context)),
            ),
            const SizedBox(height: 10),
            StatRow(
              tiles: [
                StatTile(
                  value: '${d.counts.integer('awaiting_me')}',
                  label: L('بانتظار ردّك', 'Awaiting you').of(context),
                  tone: Tone.warm,
                ),
                StatTile(
                  value: '${d.counts.integer('upcoming')}',
                  label: L('مؤكَّدة قادمة', 'Confirmed').of(context),
                  tone: Tone.success,
                ),
                StatTile(
                  value: '${d.counts.integer('mine_open')}',
                  label: L('طلباتي المفتوحة', 'My requests').of(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (code, label) in [
                    (null, L('الكل', 'All')),
                    ('Requested', L('بانتظار الموافقة', 'Requested')),
                    ('Confirmed', L('مؤكَّد', 'Confirmed')),
                    ('Declined', L('معتذَر عنه', 'Declined')),
                    ('Cancelled', L('ملغى', 'Cancelled')),
                    ('Completed', L('تم', 'Completed')),
                  ]) ...[
                    ChoiceChip(
                      label: Text(label.of(context)),
                      selected: _status == code,
                      onSelected: (_) {
                        _status = code;
                        _reload();
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ];

        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async => _reload(),
              child: d.appointments.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 92),
                      children: [
                        ...staffHeader,
                        SizedBox(height: staff ? 20 : 60),
                        EmptyState(
                          icon: Icons.event_available_outlined,
                          title: s.noAppointments,
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 92),
                      children: [
                        ...staffHeader,
                        if (open.isNotEmpty) ...[
                          _SectionTitle(s.upcoming),
                          for (final a in open) ...[
                            _AppointmentCard(
                              appointment: a,
                              onCancel: a.canCancel ? () => _cancel(a) : null,
                              onConfirm: a.canDecide
                                  ? () => _decide(a, 'Confirmed')
                                  : null,
                              onDecline: a.canDecide ? () => _decline(a) : null,
                              onComplete: a.isStaff && a.status == 'Confirmed'
                                  ? () => _decide(a, 'Completed')
                                  : null,
                            ),
                            const SizedBox(height: 11),
                          ],
                        ],
                        if (done.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _SectionTitle(s.past),
                          for (final a in done) ...[
                            _AppointmentCard(appointment: a, onCancel: null),
                            const SizedBox(height: 11),
                          ],
                        ],
                      ],
                    ),
            ),
            Positioned(
              bottom: 18,
              left: 18,
              child: Material(
                color: context.c.primary,
                borderRadius: BorderRadius.circular(18),
                elevation: 6,
                shadowColor: context.c.primary.withValues(alpha: 0.4),
                child: InkWell(
                  onTap: _book,
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          size: 19,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          s.bookAppointment,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9, top: 3),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        color: context.c.muted,
      ),
    ),
  );
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.onCancel,
    this.onConfirm,
    this.onDecline,
    this.onComplete,
  });

  final Appointment appointment;
  final VoidCallback? onCancel;
  final VoidCallback? onConfirm;
  final VoidCallback? onDecline;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final a = appointment;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    color: c.fg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // النبرة والتسمية جاهزتان من الخادم؛ نترجم بالرمز الثابت.
              Pill(
                serverLabel(
                  context,
                  appointmentStatusLabels,
                  a.status,
                  a.statusLabel,
                ),
                tone: toneFromName(a.statusTone),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(Icons.person_rounded, size: 15, color: c.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  // الموظّف يرى من طلب الموعد؛ الطالب والأهل يرون مع من.
                  (a.isStaff ? a.requesterName : a.staffName) ??
                      a.staffName ??
                      a.requesterName ??
                      '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
              Icon(Icons.event_rounded, size: 15, color: c.muted),
              const SizedBox(width: 5),
              Num(
                [
                  a.date.length >= 10 ? a.date.substring(0, 10) : a.date,
                  a.timeLabel,
                ].where((v) => v.isNotEmpty).join(' · ').bidi,
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
          if ((a.studentName ?? '').isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              '${s.aboutStudentLabel}: ${a.studentName}',
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
          if ((a.location ?? '').isNotEmpty) ...[
            const SizedBox(height: 5),
            Row(
              children: [
                Icon(Icons.place_rounded, size: 14, color: c.muted),
                const SizedBox(width: 5),
                Text(
                  a.location!,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ],
          if ((a.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              a.notes!,
              style: TextStyle(fontSize: 12, height: 1.5, color: c.fg),
            ),
          ],
          if ((a.reason ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              L('سبب الاعتذار', 'Reason given').of(context),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: c.danger,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                a.reason!,
                style: TextStyle(fontSize: 11.5, height: 1.6, color: c.muted),
              ),
            ),
          ],
          if (onConfirm != null || onDecline != null || onComplete != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (onConfirm != null)
                  FilledButton.icon(
                    onPressed: onConfirm,
                    style: FilledButton.styleFrom(backgroundColor: c.success),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: Text(L('تأكيد', 'Confirm').of(context)),
                  ),
                if (onDecline != null)
                  OutlinedButton.icon(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(foregroundColor: c.danger),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: Text(L('اعتذار', 'Decline').of(context)),
                  ),
                if (onComplete != null)
                  OutlinedButton.icon(
                    onPressed: onComplete,
                    icon: const Icon(Icons.done_all_rounded, size: 17),
                    label: Text(L('تم اللقاء', 'Met').of(context)),
                  ),
              ],
            ),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onCancel,
              behavior: HitTestBehavior.opaque,
              child: Text(
                s.cancelAppointment,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: c.danger,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// سبب الاعتذار عن موعد؛ تُعيد النص (وقد يكون فارغاً) أو `null` إن أُغلقت.
class _DeclineSheet extends StatefulWidget {
  const _DeclineSheet({required this.subject});

  final String subject;

  @override
  State<_DeclineSheet> createState() => _DeclineSheetState();
}

class _DeclineSheetState extends State<_DeclineSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('الاعتذار عن الموعد', 'Decline').of(context)),
        Text(
          widget.subject,
          style: TextStyle(fontSize: 12.5, color: context.c.muted),
        ),
        const SizedBox(height: 10),
        AppTextField(
          controller: _reason,
          lines: 3,
          hint: L(
            'سبب الاعتذار (يصل إلى صاحب الطلب)',
            'Reason (the requester sees it)',
          ).of(context),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: L('اعتذار', 'Decline').of(context),
          color: context.c.danger,
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
        ),
        const SizedBox(height: 10),
      ],
    ),
  );
}
