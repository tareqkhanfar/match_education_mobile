import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import 'staff/announcement_form_screen.dart';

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
    final sent = await showAppSheet<bool>(
      context,
      child: const _ComposeSheet(),
    );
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
                _ThreadRow(thread: thread),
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
  const _ThreadRow({required this.thread});

  final MessageRow thread;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: () =>
          showAppSheet<void>(context, child: _ThreadSheet(thread: thread)),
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
                      thread.time,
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

/// One conversation, with a reply box wired to `messaging.send`.
class _ThreadSheet extends StatefulWidget {
  const _ThreadSheet({required this.thread});

  final MessageRow thread;

  @override
  State<_ThreadSheet> createState() => _ThreadSheetState();
}

class _ThreadSheetState extends State<_ThreadSheet> {
  late Future<Map<String, dynamic>> _future;
  final _reply = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _future = context.read<Api>().conversation(widget.thread.thread);
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<Api>().sendMessage(
        // Reply to whoever wrote the thread; for a thread this user
        // started, `from_user` is already the other party.
        recipient: widget.thread.fromUser,
        body: text,
        thread: widget.thread.thread,
        aboutStudent: widget.thread.aboutStudent,
      );
      _reply.clear();
      if (!mounted) return;
      setState(() {
        _future = context.read<Api>().conversation(widget.thread.thread);
      });
      showAppToast(context, s.messageSent);
    } on ApiError catch (error) {
      if (mounted) showAppToast(context, error.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: widget.thread.from),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final messages =
                    (snapshot.data?['messages'] as List?)
                        ?.cast<Map<String, dynamic>>() ??
                    const [];
                if (messages.isEmpty) {
                  return EmptyState(
                    icon: Icons.forum_rounded,
                    title: s.noMessages,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: messages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final message = messages[i];
                    final outgoing = message['outgoing'] == true;
                    return Align(
                      alignment: outgoing
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.7,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: outgoing ? c.primarySoft : c.secondary,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              (message['body'] as String? ?? '').trim(),
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.7,
                                color: outgoing ? c.primary : c.fg,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Num(
                              message['sent_on'] as String? ?? '',
                              style: TextStyle(fontSize: 10.5, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.border),
                  ),
                  child: TextField(
                    controller: _reply,
                    style: TextStyle(fontSize: 13, color: c.fg),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                      hintText: s.writeMessage,
                      hintStyle: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              GestureDetector(
                onTap: _send,
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      // RTL: send points to the left, the reading direction.
                      : const Icon(
                          Icons.send_rounded,
                          size: 19,
                          color: Colors.white,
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

class _ChatData {
  _ChatData({required this.threads, required this.announcements});

  final List<MessageRow> threads;
  final List<AnnouncementRow> announcements;
}

/// إنشاء رسالة: اختيار مستلم من `communication.contacts` ثم الإرسال.
class _ComposeSheet extends StatefulWidget {
  const _ComposeSheet();

  @override
  State<_ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<_ComposeSheet> {
  late final Future<List<ContactRef>> _future = context.read<Api>().contacts();
  final _body = TextEditingController();
  final _subject = TextEditingController();
  ContactRef? _to;
  String _search = '';
  bool _sending = false;

  @override
  void dispose() {
    _body.dispose();
    _subject.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    if (_sending) return;
    final to = _to;
    if (to == null) {
      showAppToast(context, s.pickRecipient);
      return;
    }
    final text = _body.text.trim();
    if (text.isEmpty) {
      showAppToast(context, s.writeMessageBody);
      return;
    }
    setState(() => _sending = true);
    try {
      await context.read<Api>().sendMessage(
        recipient: to.user,
        body: text,
        subject: _subject.text.trim().isEmpty ? null : _subject.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.messageSent);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(title: s.newMessage),
          const SizedBox(height: 13),
          if (_to == null)
            Flexible(
              child: FutureBuilder<List<ContactRef>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    final e = snapshot.error;
                    return ErrorView(error: e, title: s.cannotLoadContacts);
                  }
                  final all = snapshot.data ?? const <ContactRef>[];
                  final rows = _search.isEmpty
                      ? all
                      : all
                            .where(
                              (x) =>
                                  x.name.contains(_search) ||
                                  x.role.contains(_search),
                            )
                            .toList();
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: c.muted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                onChanged: (v) =>
                                    setState(() => _search = v.trim()),
                                style: TextStyle(fontSize: 13, color: c.fg),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  hintText: s.searchRecipient,
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 11),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: rows.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, i) => AppCard(
                            radius: 14,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            onTap: () => setState(() => _to = rows[i]),
                            child: Row(
                              children: [
                                Monogram(
                                  rows[i].initials,
                                  size: 34,
                                  fontSize: 11,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        rows[i].name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: c.fg,
                                        ),
                                      ),
                                      if (rows[i].role.isNotEmpty)
                                        Text(
                                          rows[i].role,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: c.muted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            )
          else ...[
            AppCard(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Monogram(_to!.initials, size: 34, fontSize: 11),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _to!.name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _to = null),
                    child: Icon(Icons.close_rounded, size: 18, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: TextField(
                controller: _subject,
                style: TextStyle(fontSize: 13, color: c.fg),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  hintText: s.subjectOptional,
                  hintStyle: TextStyle(fontSize: 13, color: c.muted),
                ),
              ),
            ),
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: c.border),
              ),
              child: TextField(
                controller: _body,
                minLines: 4,
                maxLines: 8,
                style: TextStyle(fontSize: 13, height: 1.6, color: c.fg),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: s.messageBody,
                  hintStyle: TextStyle(fontSize: 13, color: c.muted),
                ),
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(label: s.send, loading: _sending, onPressed: _send),
          ],
        ],
      ),
    );
  }
}
