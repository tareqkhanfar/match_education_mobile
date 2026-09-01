import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'appointment_book_screen.dart';

/// المواعيد والساعات المكتبية.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

typedef _Data = ({
  List<Appointment> appointments,
  Map<String, dynamic> counts,
});

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  late Future<_Data> _future = _load();

  Future<_Data> _load() => context.read<Api>().listAppointments();

  void _reload() => setState(() => _future = _load());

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

        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async => _reload(),
              child: d.appointments.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.event_available_outlined,
                          title: s.noAppointments,
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 92),
                      children: [
                        if (open.isNotEmpty) ...[
                          _SectionTitle(s.upcoming),
                          for (final a in open) ...[
                            _AppointmentCard(
                              appointment: a,
                              onCancel: a.canCancel ? () => _cancel(a) : null,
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
  const _AppointmentCard({required this.appointment, required this.onCancel});

  final Appointment appointment;
  final VoidCallback? onCancel;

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
                  a.staffName ?? a.requesterName ?? '',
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
                ].where((v) => v.isNotEmpty).join(' · '),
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
          if ((a.reason ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 9,
              ),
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
