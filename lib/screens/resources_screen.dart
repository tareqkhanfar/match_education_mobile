import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// مصادر المواد: فيديوهات وأوراق عمل ومستندات، مجمّعة حسب المادة كما
/// يرجعها `resources_hub.list_resources`.
class ResourcesScreen extends StatefulWidget {
  const ResourcesScreen({super.key});

  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  late Future<Map<String, dynamic>> _future;
  String _query = '';
  String? _type;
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

  Future<Map<String, dynamic>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().listResources(
      search: _query.isEmpty ? null : _query,
      resourceType: _type,
      student: app.viewedStudent,
    );
  }

  void _reload() => setState(() {
    _future = _load();
  });

  /// يسجّل الفتح لدى الباك اند ثم يفتح الرابط.
  Future<void> _open(ResourceRow r) async {
    final s = Strings.of(context);
    final target = r.target;
    if (target == null || target.isEmpty) {
      showAppToast(context, s.noFileAttached);
      return;
    }
    final api = context.read<Api>();
    // تسجيل المشاهدة إضافة لطيفة: فشلها يجب ألا يمنع الفتح.
    try {
      await api.openResource(r.id);
    } catch (_) {}
    final uri = Uri.tryParse(api.client.fileUrl(target));
    if (uri == null) {
      if (mounted) showAppToast(context, s.invalidLink);
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showAppToast(context, s.cannotOpenResource);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 19, color: c.muted),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    onSubmitted: (v) {
                      _query = v.trim();
                      _reload();
                    },
                    textInputAction: TextInputAction.search,
                    style: TextStyle(fontSize: 13, color: c.fg),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                      hintText: s.searchResources,
                      hintStyle: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _reload(),
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(height: 11),
                    itemBuilder: (_, _) =>
                        const Skeleton(height: 80, radius: 17),
                  );
                }
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  return ErrorView(
                    error: error,
                    title: s.cannotLoadResources,
                    onRetry: _reload,
                  );
                }

                final data = snapshot.data ?? const <String, dynamic>{};
                final subjects = (data['subjects'] as List?) ?? const [];
                if (subjects.isEmpty) {
                  return EmptyState(
                    icon: Icons.menu_book_rounded,
                    title: _query.isEmpty ? s.noResources : s.noSearchResults,
                    subtitle: _query.isEmpty ? s.resourcesAppearHere : null,
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                  children: [
                    for (final s in subjects.cast<Map<String, dynamic>>()) ...[
                      _SubjectGroup(group: s, onOpen: _open),
                      const SizedBox(height: 18),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SubjectGroup extends StatelessWidget {
  const _SubjectGroup({required this.group, required this.onOpen});

  final Map<String, dynamic> group;
  final ValueChanged<ResourceRow> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final items = (group['items'] as List?) ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 2, bottom: 9),
          child: Row(
            children: [
              Text(
                (group['course'] ?? s.resources) as String,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
              const SizedBox(width: 8),
              Num(
                '${group['count'] ?? items.length}',
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
        ),
        for (final raw in items.cast<Map<String, dynamic>>()) ...[
          _ResourceCard(resource: ResourceRow.fromJson(raw), onOpen: onOpen),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({required this.resource, required this.onOpen});

  final ResourceRow resource;
  final ValueChanged<ResourceRow> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final (bg, fg) = c.tone(_tone);
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      onTap: () => onOpen(resource),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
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
                  resource.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                if (resource.plainDescription.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    resource.plainDescription,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.5, color: c.muted),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  children: [
                    if (resource.typeLabel.isNotEmpty)
                      Text(
                        resource.typeLabel,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    if (resource.topic != null && resource.topic!.isNotEmpty)
                      Text(
                        resource.topic!,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    if (resource.views > 0)
                      Num(
                        s.viewsCount(resource.views),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.open_in_new_rounded, size: 17, color: c.muted),
        ],
      ),
    );
  }

  Tone get _tone => switch (resource.type.toLowerCase()) {
    'video' => Tone.danger,
    'presentation' => Tone.warm,
    'worksheet' => Tone.info,
    'audio' => Tone.primary,
    'link' => Tone.success,
    _ => Tone.muted,
  };

  IconData get _icon => switch (resource.type.toLowerCase()) {
    'video' => Icons.play_circle_rounded,
    'presentation' => Icons.slideshow_rounded,
    'worksheet' => Icons.assignment_rounded,
    'audio' => Icons.headphones_rounded,
    'link' => Icons.link_rounded,
    'document' => Icons.description_rounded,
    _ => Icons.insert_drive_file_rounded,
  };
}
