import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'print_request_compose_screen.dart';
import '../widgets/server_file.dart';
import '../widgets/teacher_kit.dart';
import '../widgets/bidi_text.dart';

/// طابور الطباعة.
///
/// المعلّم يرى طلباته وحدها — الخادم يفرض ذلك، لأن ورقة امتحان زميله ليست
/// له. الحالات وأنواع المستندات تأتي مع كل قائمة، فلا نُضمّن جداولها.
class PrintRequestsScreen extends StatefulWidget {
  const PrintRequestsScreen({super.key});

  @override
  State<PrintRequestsScreen> createState() => _PrintRequestsScreenState();
}

typedef _Queue = ({
  List<PrintRequest> requests,
  Map<String, dynamic> counts,
  List<Map<String, dynamic>> statuses,
  List<Map<String, dynamic>> types,
});

class _PrintRequestsScreenState extends State<PrintRequestsScreen> {
  String? _status;
  late Future<_Queue> _future = _load();

  Future<_Queue> _load() =>
      context.read<Api>().listPrintRequests(status: _status);

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _compose({
    PrintRequest? request,
    List<Map<String, dynamic>> types = const [],
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PrintRequestComposeScreen(request: request, types: types),
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _changeStatus(
    PrintRequest r,
    List<Map<String, dynamic>> statuses,
  ) async {
    final picked = await showAppSheet<String>(
      context,
      child: _StatusSheet(statuses: statuses, current: r.status),
    );
    if (picked == null || !mounted) return;
    final s = Strings.of(context);
    try {
      await context.read<Api>().setPrintStatus(r.id, picked);
      if (!mounted) return;
      _reload();
      showAppToast(context, s.statusChanged);
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  /// The office deletes for everyone; a teacher withdraws their own request.
  Future<void> _delete(PrintRequest r) async {
    final office = r.canHandle;
    final ok = await confirmAction(
      context,
      title: office
          ? L('حذف الطلب نهائياً؟', 'Delete the request for good?').of(context)
          : L('سحب الطلب؟', 'Withdraw the request?').of(context),
      body: office
          ? L(
              'سيُحذف الطلب وملفاته من النظام نهائياً، ولن يظهر للمعلم ولا للسكرتاريا. لا يمكن التراجع.',
              'The request and its files are removed for everyone. This cannot be undone.',
            ).of(context)
          : L(
              'سيُحذف الطلب وملفاته نهائياً.',
              'The request and its files are removed.',
            ).of(context),
      confirm: office
          ? L('حذف نهائي', 'Delete').of(context)
          : L('سحب الطلب', 'Withdraw').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Api>().deletePrintRequest(r.id);
      if (!mounted) return;
      _reload();
      showAppToast(
        context,
        office
            ? L(
                'تم حذف الطلب نهائياً لدى الجميع.',
                'Deleted for everyone.',
              ).of(context)
            : L('تم سحب الطلب.', 'Request withdrawn.').of(context),
      );
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  Future<void> _open(PrintRequest r, _Queue d) async {
    final action = await showAppSheet<String>(
      context,
      child: _DetailsSheet(request: r),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'edit':
        await _compose(request: r, types: d.types);
      case 'status':
        await _changeStatus(r, d.statuses);
      case 'delete':
        await _delete(r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<_Queue>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => const Skeleton(height: 96, radius: 16),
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
        return Stack(
          children: [
            Column(
              children: [
                _StatusStrip(
                  statuses: d.statuses,
                  counts: d.counts,
                  current: _status,
                  onPick: (v) => setState(() {
                    _status = v;
                    _future = _load();
                  }),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async => _reload(),
                    child: d.requests.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 60),
                              EmptyState(
                                icon: Icons.print_outlined,
                                title: s.noPrintRequests,
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(18, 2, 18, 92),
                            itemCount: d.requests.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) => _RequestCard(
                              request: d.requests[i],
                              onEdit: () => _open(d.requests[i], d),
                              onChangeStatus: d.requests[i].canHandle
                                  ? () =>
                                        _changeStatus(d.requests[i], d.statuses)
                                  : null,
                            ),
                          ),
                  ),
                ),
              ],
            ),
            Positioned(
              bottom: 18,
              left: 18,
              child: _Fab(
                label: s.newPrintRequest,
                onTap: () => _compose(types: d.types),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({
    required this.statuses,
    required this.counts,
    required this.current,
    required this.onPick,
  });

  final List<Map<String, dynamic>> statuses;
  final Map<String, dynamic> counts;
  final String? current;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        children: [
          _Tab(
            label: s.all,
            active: current == null,
            onTap: () => onPick(null),
          ),
          for (final st in statuses) ...[
            const SizedBox(width: 7),
            _Tab(
              label: serverLabel(
                context,
                printStatusLabels,
                st['value'] as String?,
                (st['label'] ?? '') as String,
              ),
              count: (counts[st['value']] as num?)?.toInt(),
              active: current == st['value'],
              onTap: () => onPick(st['value'] as String?),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.active,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: active ? c.primary : c.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? c.primary : c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : c.fg,
              ),
            ),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 6),
              Num(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white70 : c.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.onEdit,
    required this.onChangeStatus,
  });

  final PrintRequest request;
  final VoidCallback? onEdit;
  final VoidCallback? onChangeStatus;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.all(13),
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    color: c.fg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Pill(
                serverLabel(
                  context,
                  printStatusLabels,
                  request.status,
                  request.statusLabel,
                ),
                tone: toneFromName(request.statusTone),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              Pill(
                serverLabel(
                  context,
                  printTypeLabels,
                  request.documentType,
                  request.typeLabel,
                ),
                tone: Tone.muted,
              ),
              if (request.isUrgent) Pill(s.urgent, tone: Tone.danger),
              Pill('${request.copies}× ${s.copies}', tone: Tone.muted),
              if (request.attachments.isNotEmpty)
                Pill(
                  '${request.attachments.length} ${s.files}',
                  tone: Tone.info,
                ),
            ],
          ),
          if ((request.neededBy ?? '').isNotEmpty) ...[
            const SizedBox(height: 9),
            Row(
              children: [
                Icon(Icons.event_rounded, size: 15, color: c.muted),
                const SizedBox(width: 6),
                Text(
                  '${s.neededBy} ',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
                Num(
                  request.neededBy!.length >= 10
                      ? request.neededBy!.substring(0, 10)
                      : request.neededBy!,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ],
          const SizedBox(height: 7),
          _Stamp(
            label: L('تاريخ الطلب', 'Requested').of(context),
            value: request.requestedOn,
          ),
          if ((request.completedOn ?? '').isNotEmpty)
            _Stamp(
              label: request.status == 'Rejected'
                  ? L('تاريخ الرفض', 'Rejected').of(context)
                  : L('تاريخ الإنجاز', 'Completed').of(context),
              value: request.completedOn,
              by: request.handledByName,
            ),
          if ((request.secretaryNotes ?? '').isNotEmpty) ...[
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                '${s.secretaryNote}: ${request.secretaryNotes}',
                style: TextStyle(fontSize: 11.5, height: 1.6, color: c.muted),
              ),
            ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${s.requestedBy}: ${request.requestedBy ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ),
              if (onChangeStatus != null)
                GestureDetector(
                  onTap: onChangeStatus,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4, left: 4),
                    child: Text(
                      s.changeStatus,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: c.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusSheet extends StatelessWidget {
  const _StatusSheet({required this.statuses, required this.current});

  final List<Map<String, dynamic>> statuses;
  final String current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: s.changeStatus),
        const SizedBox(height: 12),
        for (final st in statuses)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
              onTap: () => Navigator.of(context).pop(st['value'] as String?),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      serverLabel(
                        context,
                        printStatusLabels,
                        st['value'] as String?,
                        (st['label'] ?? '') as String,
                      ),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  if (st['value'] == current)
                    Icon(Icons.check_rounded, size: 18, color: c.primary),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Fab extends StatelessWidget {
  const _Fab({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.primary,
      borderRadius: BorderRadius.circular(18),
      elevation: 6,
      shadowColor: c.primary.withValues(alpha: 0.4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_rounded, size: 19, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                label,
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
    );
  }
}

/// «26/09/2026 · 05:07 م» — a recorded moment is always shown with its time.
String printStamp(String? value) {
  if (value == null || value.isEmpty) return '—';
  final d = DateTime.tryParse(value.replaceFirst(' ', 'T'));
  if (d == null) return value;
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ampm = d.hour < 12 ? 'ص' : 'م';
  return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(h)}:${two(d.minute)} $ampm';
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.value, this.by});

  final String label;
  final String? value;
  final String? by;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Icon(Icons.schedule_rounded, size: 14, color: c.muted),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: c.muted,
            ),
          ),
          Num(
            printStamp(value),
            style: TextStyle(fontSize: 11.5, color: c.muted),
          ),
          if ((by ?? '').isNotEmpty)
            Flexible(
              child: Text(
                ' · $by',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// A request opened: its files (served through the queue's own check — the
/// private file route refused the office a teacher's upload) and what the
/// viewer may do with it. Pops with 'edit', 'status' or 'delete'.
class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({required this.request});

  final PrintRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = request;
    final files = r.attachments;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: r.title),
        const SizedBox(height: 6),
        _Stamp(
          label: L('تاريخ الطلب', 'Requested').of(context),
          value: r.requestedOn,
        ),
        if ((r.completedOn ?? '').isNotEmpty)
          _Stamp(
            label: r.status == 'Rejected'
                ? L('تاريخ الرفض', 'Rejected').of(context)
                : L('تاريخ الإنجاز', 'Completed').of(context),
            value: r.completedOn,
            by: r.handledByName,
          ),
        if ((r.notes ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            r.notes!,
            style: TextStyle(fontSize: 12.5, height: 1.6, color: c.fg),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          L('الملفات', 'Files').of(context),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        const SizedBox(height: 8),
        if (files.isEmpty)
          Text(
            L('لا ملفات.', 'No files.').of(context),
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        for (final f in files)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              radius: 13,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              onTap: () => downloadAndOpen(
                context,
                'print_requests.download',
                {'request': r.id, 'file_url': f['file_url']},
                fallbackName: (f['file_name'] as String?) ?? 'file',
              ),
              child: Row(
                children: [
                  Icon(Icons.description_outlined, size: 18, color: c.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      (f['file_name'] as String?) ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  Icon(Icons.download_rounded, size: 18, color: c.muted),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (r.canHandle)
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop('status'),
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: Text(Strings.of(context).changeStatus),
              ),
            if (r.canEdit)
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop('edit'),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(L('تعديل', 'Edit').of(context)),
              ),
            if (r.canEdit)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: c.danger),
                onPressed: () => Navigator.of(context).pop('delete'),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(
                  r.canHandle
                      ? L('حذف', 'Delete').of(context)
                      : L('سحب', 'Withdraw').of(context),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
