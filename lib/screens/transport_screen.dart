import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import 'staff/transport_office_screen.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// النقل المدرسي: خط الطالب وموقفه، وبيانات السائق للتواصل عند الحاجة.
class TransportScreen extends StatefulWidget {
  const TransportScreen({super.key});

  @override
  State<TransportScreen> createState() => _TransportScreenState();
}

class _TransportScreenState extends State<TransportScreen> {
  late Future<_TransportData> _future;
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

  Future<_TransportData> _load() async {
    final api = context.read<Api>();
    final student = context.read<AppState>().viewedStudent;
    final assignments = await api.transportAssignments(student: student);
    // الخطوط تُقرأ لعرض تفاصيل السائق والمواعيد للاشتراك الحالي.
    List<RouteRow> routes = const [];
    try {
      routes = await api.listRoutes();
    } catch (_) {}
    return _TransportData(assignments: assignments.items, routes: routes);
  }

  Future<void> _call(String phone) async {
    final s = Strings.of(context);
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await launchUrl(uri) && mounted) {
      showAppToast(context, s.cannotCall);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // The office runs the routes and who rides them; families see their own.
    if (isBackOffice(context.watch<AppState>().role)) {
      return const TransportOfficeScreen();
    }
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<_TransportData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, _) => const Skeleton(height: 120, radius: 18),
            );
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.cannotLoadTransport,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final data = snapshot.data!;
          if (data.assignments.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                SizedBox(height: 40),
                EmptyState(
                  icon: Icons.directions_bus_rounded,
                  title: s.noTransport,
                  subtitle: s.contactSchoolForTransport,
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              for (final a in data.assignments) ...[
                _AssignmentCard(
                  assignment: a,
                  route: data.routeFor(a.route),
                  onCall: _call,
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.route,
    required this.onCall,
  });

  final TransportAssignment assignment;
  final RouteRow? route;
  final ValueChanged<String> onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.directions_bus_rounded,
                  size: 20,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      assignment.routeName ?? s.transportRoute,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    if (assignment.studentName.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        assignment.studentName,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              if (!assignment.active) Pill(s.suspended, tone: Tone.muted),
            ],
          ),
          if (assignment.stop != null && assignment.stop!.isNotEmpty) ...[
            const SizedBox(height: 13),
            _Line(
              icon: Icons.place_rounded,
              label: s.stop,
              value: assignment.stop!,
            ),
          ],
          if (route != null) ...[
            if (route!.departure.isNotEmpty)
              _Line(
                icon: Icons.schedule_rounded,
                label: s.departure,
                value: route!.departure,
              ),
            if (route!.back.isNotEmpty)
              _Line(
                icon: Icons.update_rounded,
                label: s.returnTrip,
                value: route!.back,
              ),
            if (route!.vehicleNumber != null)
              _Line(
                icon: Icons.numbers_rounded,
                label: s.vehicle,
                value: route!.vehicleNumber!,
              ),
            if (route!.driverName != null) ...[
              const SizedBox(height: 11),
              Row(
                children: [
                  Icon(Icons.person_rounded, size: 16, color: c.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      route!.driverName!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  // الاتصال بالسائق هو الإجراء الوحيد الذي يحتاجه ولي
                  // الأمر فعلاً من هذه الشاشة.
                  if (route!.driverPhone != null &&
                      route!.driverPhone!.isNotEmpty)
                    GestureDetector(
                      onTap: () => onCall(route!.driverPhone!),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.successSoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.call_rounded,
                              size: 15,
                              color: c.success,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.call,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: c.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: c.muted),
          const SizedBox(width: 8),
          Text('$label: ', style: TextStyle(fontSize: 12, color: c.muted)),
          Expanded(
            child: Num(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransportData {
  _TransportData({required this.assignments, required this.routes});

  final List<TransportAssignment> assignments;
  final List<RouteRow> routes;

  RouteRow? routeFor(String? id) {
    if (id == null) return null;
    for (final r in routes) {
      if (r.id == id) return r;
    }
    return null;
  }
}
