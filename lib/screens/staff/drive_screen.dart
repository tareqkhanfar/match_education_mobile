import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/client.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/attach_picker.dart';
import '../../widgets/kit.dart';
import '../../widgets/server_file.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension DriveApi on Api {
  Future<Map<String, dynamic>> driveItems({
    String? folder,
    String? search,
  }) async => asMap(
    await client.get<dynamic>('drive.list_items', {
      'folder': ?folder,
      'search': ?search,
    }),
  );

  Future<Map<String, dynamic>> driveTree() async =>
      asMap(await client.get<dynamic>('drive.folder_tree'));

  Future<Map<String, dynamic>> sharedWithMe({String? search}) async => asMap(
    await client.get<dynamic>('drive.shared_with_me', {'search': ?search}),
  );

  Future<Map<String, dynamic>> classDriveFiles(String group) async => asMap(
    await client.get<dynamic>('drive.class_files', {'student_group': group}),
  );

  Future<Map<String, dynamic>> createFolder(
    String title, {
    String? parent,
  }) async => asMap(
    await client.post<dynamic>('drive.create_folder', {
      'title': title,
      'parent_folder': ?parent,
    }),
  );

  Future<Map<String, dynamic>> renameDriveItem(
    String item,
    String kind,
    String title,
  ) async => asMap(
    await client.post<dynamic>('drive.rename_item', {
      'item': item,
      'kind': kind,
      'title': title,
    }),
  );

  /// [folder] `null` = الجذر.
  Future<Map<String, dynamic>> moveDriveItem(
    String item,
    String kind, {
    String? folder,
  }) async => asMap(
    await client.post<dynamic>('drive.move_item', {
      'item': item,
      'kind': kind,
      'folder': ?folder,
    }),
  );

  Future<Map<String, dynamic>> deleteDriveItem(
    String item,
    String kind,
  ) async => asMap(
    await client.post<dynamic>('drive.delete_item', {
      'item': item,
      'kind': kind,
    }),
  );

  Future<Map<String, dynamic>> setDriveSharing(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('drive.set_sharing', {'payload': payload}),
  );

  Future<Map<String, dynamic>> uploadToDrive(
    String path, {
    String? folder,
  }) async => asMap(
    await client.upload<dynamic>(
      'drive.upload',
      path,
      fields: {'folder': ?folder},
    ),
  );
}

/// الامتدادات التي يقبلها الدرايف على الخادم (`drive.ALLOWED_EXTENSIONS`).
const _driveTypes = {
  'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'rtf', //
  'odt', 'odp', 'ods', 'png', 'jpg', 'jpeg', 'gif', 'webp', 'svg', 'bmp', //
  'mp3', 'wav', 'm4a', 'mp4', 'webm', 'mov', 'zip', 'rar', '7z',
};
const _driveMaxBytes = 25 * 1024 * 1024;

/// اسم الملف بلا امتداده: «ورقة عمل 1.txt» تنقلب في سطر عربي إلى
/// «txt.1 ورقة عمل»، فالامتداد يُعرض في سطر التفاصيل.
String _base(Map<String, dynamic> f) {
  final title = f.str('title');
  final ext = f.str('extension');
  if (ext.isNotEmpty && title.toLowerCase().endsWith('.$ext'.toLowerCase())) {
    return title.substring(0, title.length - ext.length - 1);
  }
  return title;
}

String _details(Map<String, dynamic> f, [String? who]) => [
  ?who,
  if (f.str('extension').isNotEmpty) f.str('extension').toUpperCase(),
  ltr(humanSize(f.integer('file_size'))),
  if (f.str('modified').length >= 10) f.str('modified').substring(0, 10),
].where((x) => x.isNotEmpty).join(' · ').bidi;

String humanSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

IconData _kindIcon(String kind) => switch (kind) {
  'image' => Icons.image_rounded,
  'pdf' => Icons.picture_as_pdf_rounded,
  'video' => Icons.movie_rounded,
  'audio' => Icons.audiotrack_rounded,
  'sheet' || 'spreadsheet' => Icons.table_chart_rounded,
  'slides' || 'presentation' => Icons.slideshow_rounded,
  'archive' => Icons.folder_zip_rounded,
  _ => Icons.description_rounded,
};

/// ملفاتي: مساحة المعلّم الخاصة، وما شاركه الزملاء، وملفات الشعب.
class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key});

  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tabs = [
      L('ملفاتي', 'My files'),
      L('مشاركة معي', 'Shared with me'),
      L('ملفات الشعب', 'Class files'),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primarySoft : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: i == _tab ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        tabs[i].of(context),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: i == _tab ? c.primary : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: const [_MyDrive(), _SharedTab(), _ClassFilesTab()],
          ),
        ),
      ],
    );
  }
}

class _MyDrive extends StatefulWidget {
  const _MyDrive();

  @override
  State<_MyDrive> createState() => _MyDriveState();
}

class _MyDriveState extends State<_MyDrive> {
  String? _folder;
  String _search = '';
  Timer? _debounce;
  bool _busy = false;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() => context.read<Api>().driveItems(
    folder: _folder,
    search: _search.isEmpty ? null : _search,
  );

  void _reload() => setState(() {
    _future = _load();
  });

  void _open(String? folder) {
    _folder = folder;
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<String?> _askName(String title, {String initial = ''}) =>
      showAppSheet<String>(
        context,
        child: _NameSheet(title: title, initial: initial),
      );

  Future<void> _newFolder() async {
    final name = await _askName(L('مجلد جديد', 'New folder').of(context));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final api = context.read<Api>();
    final ok = await runAction(
      context,
      () => api.createFolder(name.trim(), parent: _folder),
    );
    if (ok != null && mounted) _reload();
  }

  Future<void> _upload() async {
    final api = context.read<Api>();
    final picked = await pickAttachments(
      context,
      allowed: _driveTypes,
      maxBytes: _driveMaxBytes,
    );
    if (picked.isEmpty || !mounted) return;
    setState(() => _busy = true);
    var ok = 0;
    for (final f in picked) {
      try {
        await api.uploadToDrive(f.path, folder: _folder);
        ok++;
      } on ApiError catch (e) {
        if (mounted) {
          showAppToast(
            context,
            '${f.name}: ${e.displayIn(Strings.of(context).isArabic)}',
          );
        }
      } catch (_) {
        if (mounted) {
          showAppToast(
            context,
            '${f.name}: ${Strings.of(context).uploadFailed}',
          );
        }
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok > 0) {
      showAppToast(
        context,
        L('تم رفع $ok ملف', '$ok file(s) uploaded').of(context),
      );
      _reload();
    }
  }

  Future<void> _rename(Map<String, dynamic> item, String kind) async {
    final name = await _askName(
      L('إعادة تسمية', 'Rename').of(context),
      initial: item.str('title'),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final api = context.read<Api>();
    final ok = await runAction(
      context,
      () => api.renameDriveItem(item.str('id'), kind, name.trim()),
    );
    if (ok != null && mounted) _reload();
  }

  Future<void> _move(Map<String, dynamic> item, String kind) async {
    final api = context.read<Api>();
    final tree = await runAction(context, api.driveTree);
    if (tree == null || !mounted) return;
    final folders = tree
        .objs('folders')
        // مجلد لا يُنقل إلى داخل نفسه.
        .where((f) => kind != 'folder' || f.str('id') != item.str('id'))
        .toList();
    final target = await showAppSheet<String>(
      context,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: L('نقل إلى', 'Move to').of(context)),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.home_rounded),
                    title: Text(
                      L('ملفاتي (الجذر)', 'My files (top)').of(context),
                    ),
                    onTap: () => Navigator.of(context).pop(''),
                  ),
                  for (final f in folders)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.folder_rounded),
                      title: Text(f.str('title')),
                      onTap: () => Navigator.of(context).pop(f.str('id')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (target == null || !mounted) return;
    final ok = await runAction(
      context,
      () => api.moveDriveItem(
        item.str('id'),
        kind,
        folder: target.isEmpty ? null : target,
      ),
    );
    if (ok != null && mounted) _reload();
  }

  Future<void> _delete(Map<String, dynamic> item, String kind) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف «${item.str('title')}»؟',
        'Delete “${item.str('title')}”?',
      ).of(context),
      body: kind == 'folder'
          ? L(
              'يُحذف المجلد وكل ما فيه، ولا يمكن التراجع.',
              'The folder and everything in it is deleted.',
            ).of(context)
          : L(
              'لا يمكن التراجع عن الحذف.',
              'This cannot be undone.',
            ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(
      context,
      () => api.deleteDriveItem(item.str('id'), kind),
    );
    if (done != null && mounted) _reload();
  }

  Future<void> _share(Map<String, dynamic> file) async {
    final saved = await showAppSheet<bool>(
      context,
      child: _ShareSheet(file: file),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _menu(Map<String, dynamic> item, String kind) async {
    final action = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: kind == 'file' ? _base(item) : item.str('title')),
          for (final (key, icon, label) in [
            if (kind == 'file')
              ('open', Icons.open_in_new_rounded, L('فتح', 'Open')),
            if (kind == 'file')
              ('share', Icons.share_rounded, L('مشاركة ونشر', 'Share')),
            (
              'rename',
              Icons.drive_file_rename_outline_rounded,
              L('إعادة تسمية', 'Rename'),
            ),
            ('move', Icons.drive_file_move_rounded, L('نقل', 'Move')),
            ('delete', Icons.delete_outline_rounded, L('حذف', 'Delete')),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                icon,
                color: key == 'delete' ? context.c.danger : null,
              ),
              title: Text(label.of(context)),
              onTap: () => Navigator.of(context).pop(key),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'open':
        await openServerFile(
          context,
          item.strOr('file_url'),
          name: item.strOr('file_name'),
        );
      case 'share':
        await _share(item);
      case 'rename':
        await _rename(item, kind);
      case 'move':
        await _move(item, kind);
      case 'delete':
        await _delete(item, kind);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        final d = snap.data;
        final header = <Widget>[
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: L('رفع ملف', 'Upload').of(context),
                  icon: Icons.upload_file_rounded,
                  loading: _busy,
                  onPressed: _busy ? null : _upload,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _newFolder,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.create_new_folder_rounded, size: 19),
                  label: Text(L('مجلد جديد', 'New folder').of(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppTextField(
            dense: true,
            hint: L('ابحث في ملفاتك…', 'Search your files…').of(context),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                _search = v.trim();
                if (mounted) _reload();
              });
            },
          ),
          if (d != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Meter(
                    value: (d.obj('usage').dbl('percent') / 100).clamp(0, 1),
                    color: d.obj('usage').dbl('percent') > 90
                        ? c.danger
                        : c.primary,
                    height: 6,
                  ),
                ),
                const SizedBox(width: 8),
                Num(
                  '${humanSize(d.obj('usage').integer('used'))} / ${humanSize(d.obj('usage').integer('quota'))}',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.home_rounded, size: 16),
                    label: Text(L('ملفاتي', 'My files').of(context)),
                    onPressed: () => _open(null),
                  ),
                  for (final b in d.objs('breadcrumb')) ...[
                    Icon(Icons.chevron_right_rounded, size: 18, color: c.muted),
                    ActionChip(
                      label: Text(b.str('title')),
                      onPressed: () => _open(b.str('id')),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
        ];
        const pad = EdgeInsets.fromLTRB(18, 0, 18, 24);
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: pad,
            children: [...header, const Skeleton(height: 120, radius: 18)],
          );
        }
        if (snap.hasError) {
          return ListView(
            padding: pad,
            children: [
              ...header,
              ErrorView(
                error: snap.error,
                title: L('تعذّر التحميل', 'Could not load').of(context),
                onRetry: _reload,
              ),
            ],
          );
        }
        final folders = d!.objs('folders');
        final files = d.objs('files');
        return RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _future.then((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: pad,
            children: [
              ...header,
              if (folders.isEmpty && files.isEmpty)
                EmptyState(
                  icon: Icons.folder_open_rounded,
                  title: _search.isEmpty
                      ? L('لا ملفات هنا بعد', 'Nothing here yet').of(context)
                      : L('لا نتائج', 'No results').of(context),
                  subtitle: _search.isEmpty
                      ? L(
                          'ارفع ملفاتك ونظّمها في مجلدات، ثم شاركها مع زملائك أو انشرها لشعبة.',
                          'Upload and organise your files, then share them or publish to a class.',
                        ).of(context)
                      : null,
                ),
              for (final f in folders)
                _Row(
                  icon: Icons.folder_rounded,
                  iconColor: c.warm,
                  title: f.str('title'),
                  subtitle: L(
                    '${f.integer('folder_count')} مجلد · ${f.integer('file_count')} ملف',
                    '${f.integer('folder_count')} folders · ${f.integer('file_count')} files',
                  ).of(context),
                  onTap: () => _open(f.str('id')),
                  onMore: () => _menu(f, 'folder'),
                ),
              for (final f in files)
                _Row(
                  icon: _kindIcon(f.str('kind')),
                  iconColor: c.primary,
                  title: _base(f),
                  subtitle: _details(f),
                  badges: [
                    if (f.flag('shared_with_staff'))
                      Pill(
                        L('مع الزملاء', 'Colleagues').of(context),
                        tone: Tone.info,
                      ),
                    if (f.flag('is_published'))
                      Pill(
                        f.str(
                          'student_group',
                          L('منشور', 'Published').of(context),
                        ),
                        tone: Tone.success,
                      ),
                  ],
                  onTap: () => openServerFile(
                    context,
                    f.strOr('file_url'),
                    name: f.strOr('file_name'),
                  ),
                  onMore: () => _menu(f, 'file'),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.onMore,
    this.badges = const [],
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final List<Widget> badges;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                  if (badges.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(spacing: 5, runSpacing: 4, children: badges),
                    ),
                ],
              ),
            ),
            if (onMore != null)
              IconButton(
                tooltip: L('خيارات', 'Options').of(context),
                onPressed: onMore,
                icon: Icon(Icons.more_vert_rounded, color: c.muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: widget.title),
        AppTextField(controller: _name),
        const SizedBox(height: 12),
        PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          onPressed: () => Navigator.of(context).pop(_name.text),
        ),
        const SizedBox(height: 10),
      ],
    ),
  );
}

/// من يرى الملف: الزملاء، و/أو طلاب شعبة من شعب المعلّم.
class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.file});

  final Map<String, dynamic> file;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  late bool _staff = widget.file.flag('shared_with_staff');
  late bool _published = widget.file.flag('is_published');
  late String? _group = widget.file.strOr('student_group');
  late final _description = TextEditingController(
    text: widget.file.str('description'),
  );
  late final Future<List<Map<String, dynamic>>> _classes = context
      .read<Api>()
      .teacherClasses();
  bool _saving = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_published && _group == null) {
      showAppToast(
        context,
        L(
          'اختر الشعبة التي سيُنشر لها الملف.',
          'Pick the class to publish to.',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.setDriveSharing({
        'file': widget.file.str('id'),
        'shared_with_staff': _staff ? 1 : 0,
        'is_published': _published ? 1 : 0,
        'student_group': _published ? _group : null,
        'description': _description.text.trim(),
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: L(
              'مشاركة «${_base(widget.file)}»',
              'Share “${_base(widget.file)}”',
            ).of(context),
          ),
          SwitchRow(
            title: L('مشاركة مع الزملاء', 'Share with colleagues').of(context),
            value: _staff,
            onChanged: (v) => setState(() => _staff = v),
          ),
          SwitchRow(
            title: L('نشر لشعبة', 'Publish to a class').of(context),
            value: _published,
            onChanged: (v) => setState(() => _published = v),
          ),
          if (_published)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _classes,
              builder: (context, cs) => Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in cs.data ?? const <Map<String, dynamic>>[])
                    ChoiceChip(
                      label: Text(g.str('student_group_name', g.str('name'))),
                      selected: _group == g.str('name'),
                      onSelected: (_) => setState(() => _group = g.str('name')),
                    ),
                ],
              ),
            ),
          FieldLabel(L('وصف (اختياري)', 'Description (optional)').of(context)),
          AppTextField(controller: _description, lines: 2),
          const SizedBox(height: 12),
          PrimaryButton(
            label: L('حفظ', 'Save').of(context),
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: 10),
        ],
      ),
    ),
  );
}

class _SharedTab extends StatefulWidget {
  const _SharedTab();

  @override
  State<_SharedTab> createState() => _SharedTabState();
}

class _SharedTabState extends State<_SharedTab> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .sharedWithMe();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
            onRetry: () => setState(() {
              _future = context.read<Api>().sharedWithMe();
            }),
          );
        }
        final files = snap.data!.objs('files');
        if (files.isEmpty) {
          return EmptyState(
            icon: Icons.folder_shared_rounded,
            title: L(
              'لم يشارك معك أحد ملفات بعد',
              'Nothing shared with you yet',
            ).of(context),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            for (final f in files)
              _Row(
                icon: _kindIcon(f.str('kind')),
                iconColor: c.primary,
                title: _base(f),
                subtitle: _details(
                  f,
                  f.strOr('owner_name') ?? f.strOr('owner_user'),
                ),
                onTap: () => openServerFile(
                  context,
                  f.strOr('file_url'),
                  name: f.strOr('file_name'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ClassFilesTab extends StatefulWidget {
  const _ClassFilesTab();

  @override
  State<_ClassFilesTab> createState() => _ClassFilesTabState();
}

class _ClassFilesTabState extends State<_ClassFilesTab> {
  late final Future<List<Map<String, dynamic>>> _classes = context
      .read<Api>()
      .teacherClasses();
  String? _group;
  Future<Map<String, dynamic>>? _files;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _classes,
          builder: (context, cs) => Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in cs.data ?? const <Map<String, dynamic>>[])
                ChoiceChip(
                  label: Text(g.str('student_group_name', g.str('name'))),
                  selected: _group == g.str('name'),
                  onSelected: (_) => setState(() {
                    _group = g.str('name');
                    _files = context.read<Api>().classDriveFiles(_group!);
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_files == null)
          EmptyState(
            icon: Icons.class_rounded,
            title: L(
              'اختر شعبة لترى ملفاتها المنشورة',
              'Pick a class to see its files',
            ).of(context),
          )
        else
          FutureBuilder<Map<String, dynamic>>(
            key: ValueKey(_group),
            future: _files,
            builder: (context, fs) {
              if (fs.connectionState == ConnectionState.waiting) {
                return const Skeleton(height: 80, radius: 16);
              }
              final files = fs.data?.objs('files') ?? const [];
              if (files.isEmpty) {
                return Text(
                  L(
                    'لا ملفات منشورة لهذه الشعبة.',
                    'No files published to this class.',
                  ).of(context),
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                );
              }
              return Column(
                children: [
                  for (final f in files)
                    _Row(
                      icon: _kindIcon(f.str('kind')),
                      iconColor: c.primary,
                      title: _base(f),
                      subtitle: _details(
                        f,
                        f.strOr('owner_name') ?? f.strOr('owner_user'),
                      ),
                      onTap: () => openServerFile(
                        context,
                        f.strOr('file_url'),
                        name: f.strOr('file_name'),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}
