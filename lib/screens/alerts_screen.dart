import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// Alerts and warnings. Families see the alerts raised about them; staff see
/// the school-wide register. The prototype's `isAlerts` card, either way.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late Future<List<AlertRow>> _future;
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

  Future<List<AlertRow>> _load() {
    final api = context.read<Api>();
    final app = context.read<AppState>();
    // `my_alerts` is scoped to the caller; `list_alerts` is the staff register.
    return isStaff(app.role)
        ? api.listAlerts(student: app.viewedStudent)
        : api.myAlerts();
  }

  Future<void> _acknowledge(AlertRow alert) async {
    final s = Strings.of(context);
    try {
      await context.read<Api>().acknowledgeAlert(alert.id);
      if (!mounted) return;
      showAppToast(context, s.alertAcknowledged);
      setState(() {
        _future = _load();
      });
    } on ApiError catch (error) {
      if (mounted) showAppToast(context, error.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<AlertRow>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (_, _) => const Skeleton(height: 120, radius: 19),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadAlerts,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final alerts = snapshot.data ?? const <AlertRow>[];
        if (alerts.isEmpty) {
          return EmptyState(
            icon: Icons.check_circle_rounded,
            title: s.noAlerts,
            subtitle: s.allGood,
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          itemCount: alerts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 11),
          itemBuilder: (context, i) => _AlertCard(
            alert: alerts[i],
            onAcknowledge: () => _acknowledge(alerts[i]),
          ),
        );
      },
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onAcknowledge});

  final AlertRow alert;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tone = switch (alert.severity.toLowerCase()) {
      'high' || 'critical' || 'danger' => Tone.danger,
      'medium' || 'warning' => Tone.warm,
      'low' || 'info' => Tone.info,
      _ => Tone.muted,
    };
    final label = switch (alert.severity.toLowerCase()) {
      'high' || 'critical' || 'danger' => s.warning,
      'medium' || 'warning' => s.notice,
      'low' || 'info' => s.note,
      _ => alert.severity.isEmpty ? s.notice : alert.severity,
    };
    final (bg, fg) = c.tone(tone);
    final acknowledged = alert.status?.toLowerCase() == 'acknowledged';

    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(15),
      // A serious alert is outlined in its own colour, as in the prototype.
      borderColor: tone == Tone.danger ? fg : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.warning_rounded, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        alert.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    if (alert.date.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Num(
                        alert.date.split(' ').first,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ],
                  ],
                ),
                if (alert.studentName != null &&
                    alert.studentName!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    alert.studentName!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.muted,
                    ),
                  ),
                ],
                if (alert.body.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    alert.body,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      color: c.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Pill(label, tone: tone),
                    const Spacer(),
                    if (!acknowledged)
                      GestureDetector(
                        onTap: onAcknowledge,
                        child: Text(
                          s.acknowledged,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Icon(Icons.check_rounded, size: 15, color: c.success),
                          const SizedBox(width: 4),
                          Text(
                            s.acknowledged,
                            style: TextStyle(fontSize: 11.5, color: c.success),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
