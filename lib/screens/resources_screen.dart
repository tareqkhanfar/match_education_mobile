import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/period_sheet.dart';
import '../widgets/server_file.dart';
import '../widgets/teacher_kit.dart';
import 'staff/resource_form_screen.dart';
import '../widgets/bidi_text.dart';

/// مصادر المواد: فيديوهات وأوراق عمل ومستندات، مجمّعة حسب المادة كما
/// يرجعها `resources_hub.list_resources`.
///
/// الأسرة تقرأ وتفتح. الطاقم ينشر ويعدّل ويحذف — والمعلّم ما نشره هو فقط
/// (`can_edit` من الخادم)، ويرى المسودات التي لا يراها الطلاب.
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

  /// الملفات والرابط: واحد يُفتح مباشرة، وأكثر يُختار منها.
  Future<void> _open(Map<String, dynamic> r) async {
    final s = Strings.of(context);
    final targets = <(String, String, IconData)>[
      if (r.str('url').isNotEmpty)
        (r.str('url'), r.str('url'), Icons.link_rounded),
      for (final f in r.objs('files'))
        (
          f.str('file_url'),
          f.str('file_name', f.str('file_url').split('/').last),
          Icons.insert_drive_file_rounded,
        ),
    ];
    if (targets.isEmpty) {
      showAppToast(context, s.noFileAttached);
      return;
    }
    final api = context.read<Api>();
    // تسجيل المشاهدة إضافة لطيفة: فشلها يجب ألا يمنع الفتح.
    api.openResource(r.str('id')).then((_) {}, onError: (_) {});
    if (targets.length == 1) {
      await openServerFile(context, targets.first.$1, name: targets.first.$2);
      return;
    }
    final c = context.c;
    final picked = await showAppSheet<(String, String)>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: r.str('title')),
          for (final (url, name, icon) in targets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: c.primary),
              title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.of(context).pop((url, name)),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (picked != null && mounted) {
      await openServerFile(context, picked.$1, name: picked.$2);
    }
  }

  Future<void> _edit([Map<String, dynamic>? r]) async {
    final saved = await pushPage<bool>(
      context,
      ResourceFormScreen(resource: r),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف «${r.str('title')}»؟',
        'Delete “${r.str('title')}”?',
      ).of(context),
      body: L(
        'سيختفي من صفحة الطلاب ولا يمكن التراجع.',
        'It disappears for pupils; this cannot be undone.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(context, () async {
      await api.deleteResource(r.str('id'));
      return true;
    });
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final app = context.watch<AppState>();
    final staff = isStaff(app.role);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              if (staff) ...[
                const ReadOnlyPeriodBanner(),
                PrimaryButton(
                  label: L('مصدر تعليمي جديد', 'New resource').of(context),
                  icon: Icons.add_rounded,
                  onPressed: app.periodWritable ? () => _edit() : null,
                ),
                const SizedBox(height: 10),
              ],
              Container(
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
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                          hintText: s.searchResources,
                          hintStyle: TextStyle(fontSize: 13, color: c.muted),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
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
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadResources,
                    onRetry: _reload,
                  );
                }

                final data = snapshot.data ?? const <String, dynamic>{};
                final subjects = data.objs('subjects');
                final types = data.objs('types');
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                  children: [
                    if (types.isNotEmpty) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: Text(L('الكل', 'All').of(context)),
                              selected: _type == null,
                              onSelected: (_) {
                                _type = null;
                                _reload();
                              },
                            ),
                            for (final t in types) ...[
                              const SizedBox(width: 6),
                              ChoiceChip(
                                label: Text(resourceTypeLabel(context, t)),
                                selected: _type == t.str('code'),
                                onSelected: (_) {
                                  _type = t.str('code');
                                  _reload();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (subjects.isEmpty)
                      EmptyState(
                        icon: Icons.menu_book_rounded,
                        title: _query.isEmpty && _type == null
                            ? s.noResources
                            : s.noSearchResults,
                        subtitle: _query.isEmpty && _type == null
                            ? (staff
                                  ? L(
                                      'انشر ملخصاً أو ورقة عمل أو فيديو لطلابك.',
                                      'Publish a summary, worksheet or video.',
                                    ).of(context)
                                  : s.resourcesAppearHere)
                            : null,
                      ),
                    for (final g in subjects) ...[
                      _SubjectGroup(
                        group: g,
                        staff: staff,
                        writable: app.periodWritable,
                        onOpen: _open,
                        onEdit: _edit,
                        onDelete: _delete,
                      ),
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
  const _SubjectGroup({
    required this.group,
    required this.staff,
    required this.writable,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> group;
  final bool staff;
  final bool writable;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final items = group.objs('items');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 2, bottom: 9),
          child: Row(
            children: [
              Text(
                group.str('course', s.resources),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
              const SizedBox(width: 8),
              Num(
                '${group.integer('count', items.length)}',
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
        ),
        for (final r in items) ...[
          _ResourceCard(
            resource: r,
            staff: staff,
            onOpen: onOpen,
            onEdit: staff && writable && r.flag('can_edit') ? onEdit : null,
            onDelete: staff && writable && r.flag('can_edit') ? onDelete : null,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.resource,
    required this.staff,
    required this.onOpen,
    this.onEdit,
    this.onDelete,
  });

  final Map<String, dynamic> resource;
  final bool staff;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final ValueChanged<Map<String, dynamic>>? onEdit;
  final ValueChanged<Map<String, dynamic>>? onDelete;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final (bg, fg) = c.tone(_tone);
    final row = ResourceRow.fromJson(resource);
    final files = resource.objs('files').length;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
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
                  row.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                if (row.plainDescription.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    row.plainDescription,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.5, color: c.muted),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (staff && resource.str('status') == 'Draft')
                      Pill(L('مسودة', 'Draft').of(context), tone: Tone.warm),
                    if (row.typeLabel.isNotEmpty)
                      Text(
                        resourceTypeLabel(context, {
                          'code': row.type,
                          'label': row.typeLabel,
                        }),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    if (row.topic != null && row.topic!.isNotEmpty)
                      Text(
                        row.topic!,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    if (staff && resource.str('student_group').isNotEmpty)
                      Text(
                        resource.str('student_group'),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    if (files > 1)
                      Text(
                        L('$files ملفات', '$files files').of(context),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    if (row.views > 0)
                      Num(
                        s.viewsCount(row.views),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (onEdit != null || onDelete != null)
            Column(
              children: [
                if (onEdit != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('تعديل', 'Edit').of(context),
                    onPressed: () => onEdit!(resource),
                    icon: Icon(Icons.edit_rounded, size: 18, color: c.muted),
                  ),
                if (onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: L('حذف', 'Delete').of(context),
                    onPressed: () => onDelete!(resource),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: c.danger,
                    ),
                  ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 8, left: 8),
              child: Icon(Icons.open_in_new_rounded, size: 17, color: c.muted),
            ),
        ],
      ),
    );
  }

  String get _type => resource.str('type').toLowerCase();

  Tone get _tone => switch (_type) {
    'video' => Tone.danger,
    'presentation' => Tone.warm,
    'worksheet' => Tone.info,
    'audio' => Tone.primary,
    'link' => Tone.success,
    _ => Tone.muted,
  };

  IconData get _icon => switch (_type) {
    'video' => Icons.play_circle_rounded,
    'presentation' => Icons.slideshow_rounded,
    'worksheet' => Icons.assignment_rounded,
    'audio' => Icons.headphones_rounded,
    'link' => Icons.link_rounded,
    'document' => Icons.description_rounded,
    _ => Icons.insert_drive_file_rounded,
  };
}
