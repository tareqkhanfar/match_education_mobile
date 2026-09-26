import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/student_picker.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// «7:00:00» (as the server sends it) → «07:00»; anything else as given.
String _hm(String t) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(t.trim());
  return m == null ? t : '${m[1]!.padLeft(2, '0')}:${m[2]}';
}

/// النقل المدرسي للإدارة: الخطوط (سائقها ومقاعدها ومحطاتها) والطلاب
/// المسجّلون عليها.
class TransportOfficeScreen extends StatefulWidget {
  const TransportOfficeScreen({super.key});

  @override
  State<TransportOfficeScreen> createState() => _TransportOfficeScreenState();
}

class _TransportOfficeScreenState extends State<TransportOfficeScreen> {
  int _tab = 0;
  late Future<(List<Map<String, dynamic>>, List<Map<String, dynamic>>)>
  _future = _load();

  Future<(List<Map<String, dynamic>>, List<Map<String, dynamic>>)>
  _load() async {
    final api = context.read<Api>();
    final routes = await api.routesRaw();
    final assigned = (await api.transportAssignmentsRaw()).objs('items');
    return (routes, assigned);
  }

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _route([Map<String, dynamic>? r]) async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => RouteFormScreen(route: r)));
    if (saved == true && mounted) _reload();
  }

  Future<void> _routeActions(Map<String, dynamic> r) async {
    final action = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: r.str('route_name')),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(L('تعديل', 'Edit').of(context)),
            onTap: () => Navigator.of(context).pop('edit'),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline_rounded,
              color: context.c.danger,
            ),
            title: Text(
              L('حذف الخط', 'Delete route').of(context),
              style: TextStyle(color: context.c.danger),
            ),
            onTap: () => Navigator.of(context).pop('delete'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'edit') return _route(r);
    final ok = await confirmAction(
      context,
      title: L('حذف الخط؟', 'Delete the route?').of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final res = await runAction(
      context,
      () => context.read<Api>().deleteRoute(r.str('id')),
    );
    if (res != null && mounted) _reload();
  }

  Future<void> _assign(List<Map<String, dynamic>> routes) async {
    final student = await pickStudent(
      context,
      title: L('تسجيل طالب على خط', 'Assign a pupil').of(context),
    );
    if (student == null || !mounted) return;
    final picked = await showAppSheet<(String, String)>(
      context,
      child: _RoutePickSheet(routes: routes),
    );
    if (picked == null || !mounted) return;
    final res = await runAction(
      context,
      () => context.read<Api>().saveTransportAssignment({
        'student': student.id,
        'route': picked.$1,
        if (picked.$2.isNotEmpty) 'stop': picked.$2,
        'active': 1,
      }),
    );
    if (res != null && mounted) _reload();
  }

  Future<void> _unassign(Map<String, dynamic> a) async {
    final ok = await confirmAction(
      context,
      title: L(
        'إلغاء تسجيل الطالب؟',
        'Remove the pupil from the route?',
      ).of(context),
      body: '${a.str('student_name')} — ${a.str('route_name')}',
      confirm: L('إلغاء التسجيل', 'Remove').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final res = await runAction(
      context,
      () => context.read<Api>().deleteTransportAssignment(a.str('id')),
    );
    if (res != null && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<
      (List<Map<String, dynamic>>, List<Map<String, dynamic>>)
    >(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: _reload,
          );
        }
        final (routes, assigned) = snap.data!;
        final tabs = [
          '${L('الخطوط', 'Routes').of(context)} (${routes.length})',
          '${L('الطلاب المسجّلون', 'Assigned pupils').of(context)} (${assigned.length})',
        ];
        return Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: SegmentedButton<int>(
                    segments: [
                      for (var i = 0; i < tabs.length; i++)
                        ButtonSegment(value: i, label: Text(tabs[i])),
                    ],
                    selected: {_tab},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _tab = v.first),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async => _reload(),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 92),
                      children: _tab == 0
                          ? [
                              if (routes.isEmpty)
                                EmptyState(
                                  icon: Icons.directions_bus_rounded,
                                  title: L(
                                    'لا خطوط بعد',
                                    'No routes yet',
                                  ).of(context),
                                ),
                              for (final r in routes)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: AppCard(
                                    radius: 16,
                                    padding: const EdgeInsets.all(13),
                                    onTap: () => _routeActions(r),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                r.str('route_name'),
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: c.fg,
                                                ),
                                              ),
                                            ),
                                            Pill(
                                              '${r.integer('assigned')}/${r.integer('capacity')}',
                                              tone: r.integer('seats_left') == 0
                                                  ? Tone.danger
                                                  : Tone.info,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          [
                                            if (r.str('driver_name').isNotEmpty)
                                              r.str('driver_name'),
                                            if (r
                                                .str('vehicle_number')
                                                .isNotEmpty)
                                              r.str('vehicle_number'),
                                            if (r
                                                .str('departure_time')
                                                .isNotEmpty)
                                              '${_hm(r.str('departure_time'))} – ${_hm(r.str('return_time'))}',
                                          ].join(' · ').bidi,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: c.muted,
                                          ),
                                        ),
                                        if (r.strs('stops').isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              r.strs('stops').join('، '),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.muted,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                            ]
                          : [
                              if (assigned.isEmpty)
                                EmptyState(
                                  icon: Icons.people_outline_rounded,
                                  title: L(
                                    'لا طلاب مسجّلون',
                                    'Nobody assigned',
                                  ).of(context),
                                ),
                              for (final a in assigned)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: AppCard(
                                    radius: 14,
                                    padding: const EdgeInsets.all(12),
                                    onTap: () => _unassign(a),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                a.str('student_name'),
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.fg,
                                                ),
                                              ),
                                              Text(
                                                [
                                                      a.str('route_name'),
                                                      a.str('stop'),
                                                    ]
                                                    .where((x) => x.isNotEmpty)
                                                    .join(' · '),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: c.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (!a.flag('active'))
                                          Pill(
                                            L('منتهٍ', 'Ended').of(context),
                                            tone: Tone.muted,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              bottom: 18,
              left: 18,
              child: FilledButton.icon(
                onPressed: _tab == 0 ? () => _route() : () => _assign(routes),
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  _tab == 0
                      ? L('خط جديد', 'New route').of(context)
                      : L('تسجيل طالب', 'Assign a pupil').of(context),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RoutePickSheet extends StatefulWidget {
  const _RoutePickSheet({required this.routes});

  final List<Map<String, dynamic>> routes;

  @override
  State<_RoutePickSheet> createState() => _RoutePickSheetState();
}

class _RoutePickSheetState extends State<_RoutePickSheet> {
  Map<String, dynamic>? _route;
  String _stop = '';

  @override
  Widget build(BuildContext context) {
    final active = widget.routes.where((r) => r.flag('active')).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('الخط والمحطة', 'Route and stop').of(context)),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final r in active)
              ChoiceChip(
                label: Text(
                  '${r.str('route_name')} (${r.integer('seats_left')})',
                ),
                selected: _route == r,
                onSelected: r.integer('seats_left') > 0
                    ? (_) => setState(() {
                        _route = r;
                        _stop = '';
                      })
                    : null,
              ),
          ],
        ),
        if (_route != null && _route!.strs('stops').isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final st in _route!.strs('stops'))
                ChoiceChip(
                  label: Text(st),
                  selected: _stop == st,
                  onSelected: (_) => setState(() => _stop = st),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _route == null
              ? null
              : () => Navigator.of(context).pop((_route!.str('id'), _stop)),
          child: Text(L('تسجيل', 'Assign').of(context)),
        ),
      ],
    );
  }
}

/// A route added or edited: driver, vehicle, seats, times, fee and stops.
class RouteFormScreen extends StatefulWidget {
  const RouteFormScreen({super.key, this.route});

  final Map<String, dynamic>? route;

  @override
  State<RouteFormScreen> createState() => _RouteFormScreenState();
}

class _RouteFormScreenState extends State<RouteFormScreen> {
  late final Map<String, TextEditingController> _c = {
    for (final f in [
      'route_name',
      'driver_name',
      'driver_phone',
      'vehicle_number',
      'capacity',
      'monthly_fee',
      'departure_time',
      'return_time',
    ])
      f: TextEditingController(
        text: widget.route == null
            ? ''
            : (f.endsWith('_time')
                  ? _hm(widget.route!.str(f))
                  : (f == 'capacity'
                        ? '${widget.route!.integer(f)}'
                        : (f == 'monthly_fee'
                              ? fmtNum(
                                  widget.route!.dblOr(f),
                                ).replaceAll('—', '')
                              : widget.route!.str(f)))),
      ),
  };
  late final _stops = TextEditingController(
    text: widget.route?.strs('stops').join('\n') ?? '',
  );
  late bool _active = widget.route?.flag('active') ?? true;
  bool _saving = false;

  @override
  void dispose() {
    for (final x in _c.values) {
      x.dispose();
    }
    _stops.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_c['route_name']!.text.trim().isEmpty) {
      showAppToast(
        context,
        L('اسم الخط مطلوب', 'A route name is required').of(context),
      );
      return;
    }
    String? time(String k) {
      final t = _hm(_c[k]!.text.trim());
      return t.isEmpty ? null : (t.length == 5 ? '$t:00' : t);
    }

    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveRoute({
        if (widget.route != null) 'id': widget.route!.str('id'),
        'route_name': _c['route_name']!.text.trim(),
        'driver_name': _c['driver_name']!.text.trim(),
        'driver_phone': _c['driver_phone']!.text.trim(),
        'vehicle_number': _c['vehicle_number']!.text.trim(),
        'capacity': int.tryParse(_c['capacity']!.text.trim()) ?? 0,
        'monthly_fee': double.tryParse(_c['monthly_fee']!.text.trim()) ?? 0,
        'departure_time': ?time('departure_time'),
        'return_time': ?time('return_time'),
        'active': _active ? 1 : 0,
        'stops': _stops.text
            .split('\n')
            .map((x) => x.trim())
            .where((x) => x.isNotEmpty)
            .toList(),
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  Widget _f(
    String k,
    L label, {
    TextInputType? kb,
    String? hint,
    bool number = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label.of(context)),
      AppTextField(controller: _c[k], keyboard: kb, hint: hint, number: number),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return TeacherPage(
      title: widget.route == null
          ? L('خط جديد', 'New route').of(context)
          : L('تعديل الخط', 'Edit route').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
        children: [
          _f('route_name', L('اسم الخط', 'Route name')),
          _f('driver_name', L('السائق', 'Driver')),
          _f(
            'driver_phone',
            L('هاتف السائق', "Driver's phone"),
            kb: TextInputType.phone,
          ),
          _f('vehicle_number', L('رقم المركبة', 'Vehicle number')),
          _f('capacity', L('عدد المقاعد', 'Seats'), number: true),
          _f('monthly_fee', L('الرسوم الشهرية', 'Monthly fee'), number: true),
          _f('departure_time', L('وقت الانطلاق', 'Departure'), hint: '07:00'),
          _f('return_time', L('وقت العودة', 'Return'), hint: '14:30'),
          FieldLabel(
            L('المحطات — كل محطة في سطر', 'Stops — one per line').of(context),
          ),
          AppTextField(controller: _stops, lines: 4),
          const SizedBox(height: 8),
          SwitchRow(
            title: L('الخط يعمل', 'Route in service').of(context),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
        ],
      ),
    );
  }
}
