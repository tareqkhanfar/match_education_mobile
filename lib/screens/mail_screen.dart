import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'mail_compose_screen.dart';
import 'mail_read_screen.dart';

/// المراسلات — صندوق بريد كامل، لا شاشة محادثات.
///
/// قائمة صفوف كثيفة بنقطة «غير مقروء»، والإجراءات بالسحب: النجمة يميناً
/// والأرشفة/الحذف يساراً — وهو ما يناسب الإبهام على الهاتف بدل أزرار
/// تظهر عند المرور كما في الويب.
class MailScreen extends StatefulWidget {
  const MailScreen({super.key});

  @override
  State<MailScreen> createState() => _MailScreenState();
}

class _MailScreenState extends State<MailScreen> {
  String _folder = 'inbox';
  String? _search;
  late Future<_MailData> _future = _load();

  Future<_MailData> _load() async {
    final api = context.read<Api>();
    final folders = await api.mailFolders();
    final list = await api.listMessages(folder: _folder, search: _search);
    return _MailData(
      folders: folders.folders,
      unread: folders.unread,
      messages: list.messages,
    );
  }

  void _reload() => setState(() => _future = _load());

  void _pickFolder(String key) {
    if (key == _folder) return;
    setState(() {
      _folder = key;
      _future = _load();
    });
  }

  Future<void> _open(MailMessage m) async {
    // المسودة تُفتح للتحرير، والرسالة تُفتح للقراءة.
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => m.isDraft
            ? MailComposeScreen(draft: m)
            : MailReadScreen(messageId: m.id),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  Future<void> _compose() async {
    final sent = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const MailComposeScreen()));
    if (sent == true && mounted) _reload();
  }

  Future<void> _flag(
    MailMessage m, {
    bool? starred,
    bool? archived,
    bool? deleted,
  }) async {
    try {
      await context.read<Api>().setMailFlags(
        m.id,
        isStarred: starred,
        isArchived: archived,
        isDeleted: deleted,
      );
      if (mounted) _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Column(
      children: [
        _SearchBar(
          onCompose: _compose,
          onSearch: (v) {
            _search = v.trim().isEmpty ? null : v.trim();
            _reload();
          },
        ),
        const SizedBox(height: 11),
        Expanded(
          child: FutureBuilder<_MailData>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: 8,
                  separatorBuilder: (_, _) => const SizedBox(height: 9),
                  itemBuilder: (_, _) => const Skeleton(height: 62, radius: 12),
                );
              }
              if (snapshot.hasError) {
                return ErrorView(
                  error: snapshot.error,
                  title: s.cannotLoadMessages,
                  onRetry: _reload,
                );
              }

              final d = snapshot.data!;
              return Column(
                children: [
                  _FolderStrip(
                    folders: d.folders,
                    current: _folder,
                    onPick: _pickFolder,
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: d.messages.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 60),
                              EmptyState(
                                icon: Icons.mail_outline_rounded,
                                title: _search != null
                                    ? s.noSearchResults
                                    : s.noMessages,
                              ),
                            ],
                          )
                        : RefreshIndicator(
                            onRefresh: () async => _reload(),
                            child: ListView.separated(
                              padding: const EdgeInsets.only(bottom: 88),
                              itemCount: d.messages.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: c.border),
                              itemBuilder: (context, i) => _MailRow(
                                message: d.messages[i],
                                folder: _folder,
                                onTap: () => _open(d.messages[i]),
                                onStar: () => _flag(
                                  d.messages[i],
                                  starred: !d.messages[i].isStarred,
                                ),
                                onArchive: () =>
                                    _flag(d.messages[i], archived: true),
                                onDelete: () =>
                                    _flag(d.messages[i], deleted: true),
                              ),
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onSearch, required this.onCompose});

  final ValueChanged<String> onSearch;
  final VoidCallback onCompose;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: c.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onSubmitted: onSearch,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(fontSize: 13, color: c.fg),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        hintText: s.searchConversations,
                        hintStyle: TextStyle(fontSize: 13, color: c.muted),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 9),
          GestureDetector(
            onTap: onCompose,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.edit_rounded,
                size: 19,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderStrip extends StatelessWidget {
  const _FolderStrip({
    required this.folders,
    required this.current,
    required this.onPick,
  });

  final List<MailFolder> folders;
  final String current;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: folders.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, i) {
          final f = folders[i];
          final active = f.key == current;
          return GestureDetector(
            onTap: () => onPick(f.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? c.primary : c.card,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: active ? c.primary : c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    f.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : c.fg,
                    ),
                  ),
                  if (f.count > 0) ...[
                    const SizedBox(width: 6),
                    Num(
                      '${f.count}',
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
        },
      ),
    );
  }
}

/// صفّ رسالة: كثيف كعميل بريد، لا بطاقة.
class _MailRow extends StatelessWidget {
  const _MailRow({
    required this.message,
    required this.folder,
    required this.onTap,
    required this.onStar,
    required this.onArchive,
    required this.onDelete,
  });

  final MailMessage message;
  final String folder;
  final VoidCallback onTap;
  final VoidCallback onStar;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final unread = !message.isRead && !message.outgoing;

    return Dismissible(
      key: ValueKey(message.id),
      // السحب لا يحذف مباشرة: نُنفّذ الإجراء ثم نُعيد التحميل، فالقائمة
      // تُبنى من الخادم لا من حالة محلية قد تتباعد.
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          onStar();
        } else {
          folder == 'trash' ? onDelete() : onArchive();
        }
        return false;
      },
      background: _SwipeBg(
        icon: message.isStarred
            ? Icons.star_rounded
            : Icons.star_outline_rounded,
        color: c.warm,
        alignEnd: false,
      ),
      secondaryBackground: _SwipeBg(
        icon: folder == 'trash'
            ? Icons.delete_forever_rounded
            : Icons.archive_rounded,
        color: folder == 'trash' ? c.danger : c.muted,
        alignEnd: true,
      ),
      child: Material(
        color: unread ? c.primarySoft.withValues(alpha: 0.35) : c.bg,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // نقطة «غير مقروء» بدل تغميق الصف كاملاً.
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: unread ? c.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              message.outgoing && message.toAudience
                                  ? message.audienceLabel!
                                  : message.senderName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: unread
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: c.fg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Num(
                            _shortDate(message.sentOn),
                            style: TextStyle(fontSize: 10.5, color: c.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        message.titleLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: c.fg,
                        ),
                      ),
                      if (message.preview.isNotEmpty &&
                          message.preview != message.titleLine) ...[
                        const SizedBox(height: 2),
                        Text(
                          message.preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                      if (message.isDraft ||
                          message.attachments.isNotEmpty ||
                          message.toAudience) ...[
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            if (message.isDraft) Pill(s.draft, tone: Tone.warm),
                            if (message.toAudience) ...[
                              if (message.isDraft) const SizedBox(width: 6),
                              Icon(
                                Icons.groups_rounded,
                                size: 13,
                                color: c.muted,
                              ),
                              const SizedBox(width: 4),
                              Num(
                                '${message.audienceCount}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: c.muted,
                                ),
                              ),
                            ],
                            if (message.attachments.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.attach_file_rounded,
                                size: 13,
                                color: c.muted,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (message.isStarred) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.star_rounded, size: 16, color: c.warm),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// `2026-08-05 23:58:57` ⟵ نعرض التاريخ فقط.
  static String _shortDate(String raw) =>
      raw.length >= 10 ? raw.substring(0, 10) : raw;
}

class _SwipeBg extends StatelessWidget {
  const _SwipeBg({
    required this.icon,
    required this.color,
    required this.alignEnd,
  });

  final IconData icon;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) => Container(
    color: color.withValues(alpha: 0.15),
    alignment: alignEnd ? Alignment.centerLeft : Alignment.centerRight,
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Icon(icon, color: color, size: 22),
  );
}

class _MailData {
  _MailData({
    required this.folders,
    required this.unread,
    required this.messages,
  });

  final List<MailFolder> folders;
  final int unread;
  final List<MailMessage> messages;
}
