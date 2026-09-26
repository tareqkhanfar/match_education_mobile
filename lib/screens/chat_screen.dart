import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import 'conversation_screens.dart';
import 'staff/announcement_form_screen.dart';
import '../widgets/bidi_text.dart';

/// Messages and announcements: a search field, the school's latest
/// announcement in a warm card, then the conversation list — the prototype's
/// `isChat` branch.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late Future<_ChatData> _future;
  String _query = '';
  String? _loadedFor;

  Future<void> _announce([AnnouncementRow? existing]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AnnouncementFormScreen(announcement: existing),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _deleteAnnouncement(AnnouncementRow a) async {
    final ok = await confirmAction(
      context,
      title: L('حذف الإعلان «${a.title}»؟', 'Delete “${a.title}”?').of(context),
      body: L(
        'سيختفي من لوحة الإعلانات لدى الجميع.',
        'It disappears from everyone’s board.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(context, () async {
      await api.deleteAnnouncement(a.id);
      return true;
    });
    if (done == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _compose() async {
    final sent = await pushPage<bool>(context, const ComposeMessageScreen());
    if (sent == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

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

  Future<_ChatData> _load() async {
    final api = context.read<Api>();
    final app = context.read<AppState>();

    final threads = await api.conversations(student: app.viewedStudent);

    // Announcements come from their own endpoint, which every persona may
    // call. A failure there should not cost the user their conversations.
    List<AnnouncementRow> announcements = const [];
    try {
      announcements = await api.announcements();
    } catch (_) {
      announcements = const [];
    }

    return _ChatData(threads: threads, announcements: announcements);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final role = context.watch<AppState>().role;
    return FutureBuilder<_ChatData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 46, radius: 16),
              SizedBox(height: 13),
              Skeleton(height: 110, radius: 19),
              SizedBox(height: 13),
              Skeleton(height: 70, radius: 17),
            ],
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadMessages,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data!;
        final threads = _query.isEmpty
            ? data.threads
            : data.threads
                  .where(
                    (t) =>
                        t.from.contains(_query) ||
                        t.preview.contains(_query) ||
                        (t.subject ?? '').contains(_query),
                  )
                  .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            PrimaryButton(
              label: s.newMessage,
              icon: Icons.edit_rounded,
              onPressed: _compose,
            ),
            // الطاقم ينشر إعلانات (الخادم يسمح للمعلّم والإدارة).
            if (isStaff(role)) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _announce(),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.campaign_rounded, size: 19),
                label: Text(L('إعلان جديد', 'New announcement').of(context)),
              ),
            ],
            const SizedBox(height: 13),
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
                      onChanged: (value) =>
                          setState(() => _query = value.trim()),
                      style: TextStyle(fontSize: 13, color: c.fg),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                        hintText: s.searchConversations,
                        hintStyle: TextStyle(fontSize: 13, color: c.muted),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            for (final announcement in data.announcements) ...[
              _AnnouncementCard(
                announcement: announcement,
                // التعديل والحذف للإدارة وحدها، كما في الويب.
                onEdit: isBackOffice(role)
                    ? () => _announce(announcement)
                    : null,
                onDelete: isBackOffice(role)
                    ? () => _deleteAnnouncement(announcement)
                    : null,
              ),
              const SizedBox(height: 13),
            ],
            if (threads.isEmpty)
              EmptyState(
                icon: Icons.forum_rounded,
                title: _query.isEmpty ? s.noConversations : s.noSearchResults,
              )
            else
              for (final thread in threads) ...[
                _ThreadRow(
                  thread: thread,
                  onClosed: () => setState(() {
                    _future = _load();
                  }),
                ),
                const SizedBox(height: 13),
              ],
          ],
        );
      },
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.announcement,
    this.onEdit,
    this.onDelete,
  });

  final AnnouncementRow announcement;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: c.warmSoft,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.campaign_rounded, size: 19, color: c.warmFg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  announcement.title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.warmFg,
                  ),
                ),
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  tooltip: L('خيارات', 'Options').of(context),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: c.warmFg,
                    size: 20,
                  ),
                  onSelected: (v) =>
                      v == 'edit' ? onEdit?.call() : onDelete?.call(),
                  itemBuilder: (context) => [
                    if (onEdit != null)
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(L('تعديل', 'Edit').of(context)),
                      ),
                    if (onDelete != null)
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(L('حذف', 'Delete').of(context)),
                      ),
                  ],
                ),
            ],
          ),
          if (announcement.plainBody.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              announcement.plainBody,
              style: TextStyle(fontSize: 12.5, height: 1.7, color: c.warmFg),
            ),
          ],
        ],
      ),
    );
  }
}

class _ThreadRow extends StatelessWidget {
  const _ThreadRow({required this.thread, required this.onClosed});

  final MessageRow thread;

  /// بعد العودة من المحادثة: تُحدَّث القائمة (المقروء والردود الجديدة).
  final VoidCallback onClosed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: () async {
        await pushPage<void>(
          context,
          ConversationScreen(
            thread: thread.thread,
            title: thread.from,
            aboutStudent: thread.aboutStudent,
          ),
        );
        onClosed();
      },
      child: Row(
        children: [
          Monogram(thread.initials, size: 44, fontSize: 13),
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
                        thread.from,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Num(
                      shortStamp(thread.time),
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  thread.preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ],
            ),
          ),
          if (thread.unread) ...[
            const SizedBox(width: 8),
            Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: c.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Num(
                '${thread.unreadCount > 0 ? thread.unreadCount : 1}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChatData {
  _ChatData({required this.threads, required this.announcements});

  final List<MessageRow> threads;
  final List<AnnouncementRow> announcements;
}
