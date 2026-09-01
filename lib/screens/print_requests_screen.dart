import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'print_request_compose_screen.dart';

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

  void _reload() => setState(() => _future = _load());

  Future<void> _compose({PrintRequest? request, List<Map<String, dynamic>> types = const []}) async {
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
                              onEdit: d.requests[i].canEdit
                                  ? () => _compose(
                                      request: d.requests[i],
                                      types: d.types,
                                    )
                                  : null,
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
          if ((request.secretaryNotes ?? '').isNotEmpty) ...[
            const SizedBox(height: 9),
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
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 13,
              ),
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
