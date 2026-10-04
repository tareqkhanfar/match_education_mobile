import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/moderation.dart';
import 'community_compose_screen.dart';
import '../widgets/bidi_text.dart';
import '../widgets/linkified_text.dart';

/// منشور واحد بتعليقاته.
///
/// كل إجراء على تعليق (حذف/إخفاء) مشروط بعلَم يرسله الخادم لذلك التعليق
/// بالذات — `can_delete` و `can_hide` — لا بدور المستخدم.
class CommunityPostScreen extends StatefulWidget {
  const CommunityPostScreen({super.key, required this.postId});

  final String postId;

  @override
  State<CommunityPostScreen> createState() => _CommunityPostScreenState();
}

class _CommunityPostScreenState extends State<CommunityPostScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  final _comment = TextEditingController();
  String? _replyTo;
  String? _replyToName;
  bool _sending = false;
  bool _dirty = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().getPost(widget.postId);

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
      _dirty = true;
      if (mounted) _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  Future<void> _send() async {
    final body = _comment.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<Api>().addComment(
        widget.postId,
        body,
        parentComment: _replyTo,
      );
      _comment.clear();
      _replyTo = null;
      _replyToName = null;
      _dirty = true;
      if (mounted) _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmDelete() async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deletePostAction),
        content: Text(s.confirmDeletePost),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.delete, style: TextStyle(color: context.c.danger)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await context.read<Api>().deletePost(widget.postId);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_dirty);
      },
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.card,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: Border(bottom: BorderSide(color: c.border)),
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: c.muted),
            onPressed: () => Navigator.of(context).pop(_dirty),
          ),
          title: Text(
            s.community,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ErrorView(
                error: snapshot.error,
                title: s.errGeneric,
                onRetry: _reload,
              );
            }
            final json = snapshot.data!;
            final post = CommunityPost.fromJson(json);
            final comments = ((json['comments'] as List?) ?? const [])
                .cast<Map<String, dynamic>>();
            final photos = post.photos
                .map((p) => (p['file_url'] ?? '') as String)
                .where((u) => u.isNotEmpty)
                .toList();

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    children: [
                      Row(
                        children: [
                          Monogram(post.initials, size: 40),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  post.authorName,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.fg,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  post.scopeLine,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (post.canEdit)
                            PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_horiz_rounded,
                                color: c.muted,
                              ),
                              onSelected: (v) async {
                                if (v == 'edit') {
                                  final saved = await Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              CommunityComposeScreen(
                                                post: post,
                                              ),
                                        ),
                                      );
                                  if (saved == true && mounted) {
                                    _dirty = true;
                                    _reload();
                                  }
                                } else if (v == 'delete') {
                                  await _confirmDelete();
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(s.edit),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    s.deletePostAction,
                                    style: TextStyle(color: c.danger),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Pill(
                            serverLabel(
                              context,
                              communityPostTypes,
                              post.postType,
                              post.typeLabel,
                            ),
                            tone: Tone.info,
                          ),
                          const SizedBox(width: 7),
                          Pill(
                            serverLabel(
                              context,
                              communityAudiences,
                              post.audience,
                              post.audienceLabel,
                            ),
                            tone: Tone.muted,
                          ),
                          const Spacer(),
                          Num(
                            post.postedOn.length >= 16
                                ? post.postedOn.substring(0, 16)
                                : post.postedOn,
                            style: TextStyle(fontSize: 11, color: c.muted),
                          ),
                        ],
                      ),
                      if (post.title.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          post.title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.4,
                            color: c.fg,
                          ),
                        ),
                      ],
                      if (post.plainBody.isNotEmpty) ...[
                        const SizedBox(height: 11),
                        LinkifiedText(
                          htmlToLinkText(post.body),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.8,
                            color: c.fg,
                          ),
                        ),
                      ],
                      if (photos.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        for (var i = 0; i < photos.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PhotoViewer(urls: photos, initial: i),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: RemoteImage(url: photos[i]),
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _guard(
                              () => context.read<Api>().toggleLike(post.id),
                            ),
                            behavior: HitTestBehavior.opaque,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  post.likedByMe
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 20,
                                  color: post.likedByMe ? c.danger : c.muted,
                                ),
                                const SizedBox(width: 6),
                                Num(
                                  '${post.likes}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: post.likedByMe ? c.danger : c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Divider(color: c.border),
                      const SizedBox(height: 12),
                      Text(
                        '${s.comments} (${comments.length})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 11),
                      if (comments.isEmpty)
                        Text(
                          s.noComments,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                      // الردود تُعرض تحت أصلها؛ الترتيب من الخادم زمني.
                      for (final cm in comments.where(
                        (x) => x['parent_comment'] == null,
                      )) ...[
                        _Comment(
                          comment: cm,
                          onReply: post.allowComments
                              ? () => setState(() {
                                  _replyTo = cm['id'] as String?;
                                  _replyToName =
                                      cm['author_name'] as String? ?? '';
                                })
                              : null,
                          onDelete: () => _guard(
                            () => context.read<Api>().deleteComment(
                              cm['id'] as String,
                            ),
                          ),
                          onHide: () => _guard(
                            () => context.read<Api>().hideComment(
                              cm['id'] as String,
                              hidden: cm['is_hidden'] != true,
                            ),
                          ),
                          onRefresh: _reload,
                        ),
                        for (final r in comments.where(
                          (x) => x['parent_comment'] == cm['id'],
                        ))
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 34,
                            ),
                            child: _Comment(
                              comment: r,
                              onReply: null,
                              onDelete: () => _guard(
                                () => context.read<Api>().deleteComment(
                                  r['id'] as String,
                                ),
                              ),
                              onHide: () => _guard(
                                () => context.read<Api>().hideComment(
                                  r['id'] as String,
                                  hidden: r['is_hidden'] != true,
                                ),
                              ),
                              onRefresh: _reload,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                if (post.allowComments)
                  _CommentBox(
                    controller: _comment,
                    sending: _sending,
                    replyToName: _replyToName,
                    onCancelReply: () => setState(() {
                      _replyTo = null;
                      _replyToName = null;
                    }),
                    onSend: _send,
                  )
                else
                  Container(
                    width: double.infinity,
                    color: c.card,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    child: Text(
                      s.commentsClosed,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Comment extends StatelessWidget {
  const _Comment({
    required this.comment,
    required this.onReply,
    required this.onDelete,
    required this.onHide,
    required this.onRefresh,
  });

  final Map<String, dynamic> comment;
  final VoidCallback? onReply;
  final VoidCallback onDelete;
  final VoidCallback onHide;

  /// يُعاد تحميل المنشور بعد حظر كاتب تعليق، فيختفي ما كتبه من الشاشة فوراً.
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final hidden = comment['is_hidden'] == true;
    final name = (comment['author_name'] ?? '') as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Monogram(monogram(name), size: 30, fontSize: 10.5),
          const SizedBox(width: 9),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                      ),
                      Num(
                        '${comment['posted_on'] ?? ''}'.split(' ').first,
                        style: TextStyle(fontSize: 10.5, color: c.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  LinkifiedText(
                    hidden
                        ? s.hiddenByModerator
                        : htmlToLinkText((comment['body'] ?? '') as String),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      fontStyle: hidden ? FontStyle.italic : FontStyle.normal,
                      color: hidden ? c.muted : c.fg,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (onReply != null)
                        _Link(label: s.replyAction, onTap: onReply!),
                      if (comment['can_hide'] == true) ...[
                        const SizedBox(width: 14),
                        _Link(
                          label: hidden ? s.show : s.hideComment,
                          onTap: onHide,
                        ),
                      ],
                      if (comment['can_delete'] == true) ...[
                        const SizedBox(width: 14),
                        _Link(
                          label: s.delete,
                          onTap: onDelete,
                          color: c.danger,
                        ),
                      ],
                      // الإبلاغ والحظر لما كتبه غيرك — يرسل الخادم العلَمين
                      // لكل تعليق على حدة ولا يُستنتجان من الدور.
                      if (comment['can_report'] == true) ...[
                        const SizedBox(width: 14),
                        _Link(
                          label: s.report,
                          onTap: () => showReportSheet(
                            context,
                            contentType: 'comment',
                            reference: comment['id'] as String,
                          ),
                        ),
                      ],
                      if (comment['can_block'] == true) ...[
                        const SizedBox(width: 14),
                        _Link(
                          label: s.blockUser,
                          color: c.danger,
                          onTap: () async {
                            final done = await confirmBlock(
                              context,
                              user: comment['author'] as String? ?? '',
                              name: name,
                            );
                            if (done) onRefresh();
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap, this.color});

  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color ?? context.c.primary,
        ),
      ),
    );
  }
}

class _CommentBox extends StatelessWidget {
  const _CommentBox({
    required this.controller,
    required this.sending,
    required this.replyToName,
    required this.onCancelReply,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final String? replyToName;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (replyToName != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 9, 16, 0),
                child: Row(
                  children: [
                    Icon(Icons.reply_rounded, size: 14, color: c.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${s.replyAction} — $replyToName',
                        style: TextStyle(fontSize: 11.5, color: c.primary),
                      ),
                    ),
                    GestureDetector(
                      onTap: onCancelReply,
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      decoration: BoxDecoration(
                        color: c.secondary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: TextField(
                        controller: controller,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => onSend(),
                        style: TextStyle(fontSize: 13, color: c.fg),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          hintText: s.writeComment,
                          hintStyle: TextStyle(fontSize: 13, color: c.muted),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  GestureDetector(
                    onTap: sending ? null : onSend,
                    child: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sending ? c.muted : c.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
