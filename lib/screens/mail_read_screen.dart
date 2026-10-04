import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/server_file.dart';
import '../widgets/mail_actions.dart';
import '../widgets/moderation.dart';
import 'mail_compose_screen.dart';
import '../widgets/teacher_kit.dart';
import '../widgets/bidi_text.dart';
import '../widgets/linkified_text.dart';

/// شاشة قراءة كاملة — لا نافذة منبثقة، كما يفعل عميل البريد.
class MailReadScreen extends StatefulWidget {
  const MailReadScreen({
    super.key,
    required this.messageId,
    this.folder = 'inbox',
  });

  final String messageId;

  /// المجلد الذي فُتحت منه؛ يحدد إن كانت الأرشفة «أرشفة» أم «إرجاع».
  final String folder;

  @override
  State<MailReadScreen> createState() => _MailReadScreenState();
}

class _MailReadScreenState extends State<MailReadScreen> {
  late Future<MailMessage> _future = _load();
  bool _dirty = false;

  Future<MailMessage> _load() async {
    final api = context.read<Api>();
    final m = await api.getMessage(widget.messageId);
    // فتح الرسالة يعني قراءتها؛ لا نُزعج المستخدم إن فشل التعليم.
    if (!m.isRead && !m.outgoing) {
      try {
        await api.setMailFlags(m.id, isRead: true);
        _dirty = true;
      } catch (_) {}
    }
    return m;
  }

  /// إجراء على الرسالة المفتوحة — الإجراءات نفسها التي في القائمة.
  ///
  /// ما يُخرج الرسالة من مجلدها (أرشفة، إرجاع، حذف، استعادة) يُغلق القارئ
  /// ويعود إلى القائمة محدَّثة؛ وما سواه يبقى ويُحدّث الرسالة في مكانها.
  /// سحب رسالة مجدولة قبل موعدها؛ تعود إلى المسودات لتُعدَّل.
  Future<void> _unschedule(MailMessage m) async {
    final ok = await confirmAction(
      context,
      title: L('سحب الرسالة المجدولة؟', 'Pull back this message?').of(context),
      body: L(
        'ستعود إلى المسودات ويمكنك تعديلها وإرسالها لاحقاً.',
        'It returns to drafts, to edit and send later.',
      ).of(context),
      confirm: L('سحب', 'Pull back').of(context),
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(context, () => api.cancelScheduledMail(m.id));
    if (res != null && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _act(MailMessage m, MailAction a) async {
    final changed = await runMailAction(context, m, a);
    if (!changed || !mounted) return;
    _dirty = true;
    if (mailActionLeavesView(a)) {
      Navigator.of(context).pop(true);
    } else {
      // «غير مقروءة» تُحفظ ثم نغادر: البقاء فيها يعيد تعليمها مقروءة فوراً.
      if (a == MailAction.markUnread) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _future = _reloadWithoutMarking();
      });
    }
  }

  /// إعادة التحميل بعد إجراء لا تُعلِّم الرسالة مقروءة من جديد.
  Future<MailMessage> _reloadWithoutMarking() =>
      context.read<Api>().getMessage(widget.messageId);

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
            s.mail,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        body: FutureBuilder<MailMessage>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ErrorView(
                error: snapshot.error,
                title: s.cannotLoadMessage,
                onRetry: () => setState(() {
                  _future = _load();
                }),
              );
            }
            final m = snapshot.data!;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    children: [
                      Text(
                        m.titleLine,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Monogram(m.initials, size: 40),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  m.senderName,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.fg,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Num(
                                  m.sentOn.length >= 16
                                      ? m.sentOn.substring(0, 16)
                                      : m.sentOn,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // البلاغ والحظر على رسالة كتبها غيرك؛ رسالتك أنت
                          // لا شيء فيها يُبلَّغ عنه.
                          if (!m.outgoing)
                            PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_vert_rounded,
                                color: c.muted,
                              ),
                              tooltip: s.more,
                              onSelected: (v) async {
                                if (v == 'report') {
                                  await showReportSheet(
                                    context,
                                    contentType: 'message',
                                    reference: m.id,
                                  );
                                } else if (v == 'block') {
                                  final done = await confirmBlock(
                                    context,
                                    user: m.sender,
                                    name: m.senderName,
                                  );
                                  // الرسالة نفسها لم تعد تُعرض بعد الحظر،
                                  // فالعودة أصدق من شاشة لمحتوى محجوب.
                                  if (done && context.mounted) {
                                    Navigator.of(context).pop(true);
                                  }
                                }
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'report',
                                  child: Text(
                                    s.reportMessage,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'block',
                                  child: Text(
                                    s.blockUserNamed(m.senderName),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: c.danger,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      // مجدولة: لم تُرسل بعد، ولا يراها إلا المرسِل.
                      if (m.isScheduled) ...[
                        const SizedBox(height: 13),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: c.warmSoft,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 17,
                                color: c.warmFg,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  '${s.scheduledFor} ${ltr(shortStamp(m.scheduledFor ?? ''))}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.warmFg,
                                  ),
                                ),
                              ),
                              if (m.outgoing)
                                TextButton(
                                  onPressed: () => _unschedule(m),
                                  child: Text(
                                    L(
                                      'سحبها مسودة',
                                      'Back to drafts',
                                    ).of(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      // جمهور موسَّع على الخادم: بطاقة واحدة، لا قائمة أسماء.
                      if (m.toAudience) ...[
                        const SizedBox(height: 13),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.groups_rounded,
                                size: 17,
                                color: c.primary,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  '${m.audienceLabel} — '
                                  '${s.plural(m.audienceCount, 'مستلماً', 'recipient', 'recipients')}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      LinkifiedText(
                        htmlToLinkText(m.body ?? ''),
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.8,
                          color: c.fg,
                        ),
                      ),
                      if (m.attachments.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          s.attachments,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: c.muted,
                          ),
                        ),
                        const SizedBox(height: 9),
                        for (final a in m.attachments)
                          _Attachment(attachment: a),
                      ],
                      if (m.threadMessages.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Divider(color: c.border),
                        const SizedBox(height: 12),
                        for (final t in m.threadMessages) _ThreadItem(item: t),
                      ],
                    ],
                  ),
                ),
                _ActionBar(
                  message: m,
                  onReply: () async {
                    final sent = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => MailComposeScreen(replyTo: m),
                      ),
                    );
                    if (sent == true && mounted) {
                      _dirty = true;
                      setState(() {
                        _future = _load();
                      });
                    }
                  },
                  actions: mailActionsFor(m, widget.folder),
                  onAction: (a) => _act(m, a),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Attachment extends StatelessWidget {
  const _Attachment({required this.attachment});

  final Map<String, dynamic> attachment;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    final url = attachment['file_url'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        radius: 13,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        onTap: url == null
            ? null
            : () async {
                final uri = Uri.tryParse(api.client.fileUrl(url));
                if (uri != null) {
                  await openServerFile(context, url);
                }
              },
        child: Row(
          children: [
            Icon(Icons.description_rounded, size: 19, color: c.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                (attachment['file_name'] ?? '') as String,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.fg,
                ),
              ),
            ),
            Icon(Icons.download_rounded, size: 17, color: c.muted),
          ],
        ),
      ),
    );
  }
}

class _ThreadItem extends StatelessWidget {
  const _ThreadItem({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (item['sender_name'] ?? '') as String,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                ),
                Num(
                  '${item['sent_on'] ?? ''}'.split(' ').first,
                  style: TextStyle(fontSize: 10.5, color: c.muted),
                ),
              ],
            ),
            const SizedBox(height: 7),
            LinkifiedText(
              htmlToLinkText((item['body'] ?? '') as String),
              style: TextStyle(fontSize: 12.5, height: 1.7, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.message,
    required this.onReply,
    required this.actions,
    required this.onAction,
  });

  final MailMessage message;
  final VoidCallback onReply;
  final List<MailAction> actions;
  final ValueChanged<MailAction> onAction;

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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              // `no_reply` يعني أن الخادم يرفض الرد؛ فلا نعرض زراً يفشل.
              if (message.canReply) ...[
                Expanded(
                  child: PrimaryButton(
                    label: s.replyAction,
                    icon: Icons.reply_rounded,
                    onPressed: onReply,
                  ),
                ),
                const SizedBox(width: 10),
              ] else
                Expanded(
                  child: Text(
                    s.noReplyAllowed,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ),
              // الإجراءات تتبع حالة الرسالة: المؤرشفة تُرجَع، والمحذوفة تُستعاد.
              for (final a in actions) ...[
                const SizedBox(width: 7),
                _IconAction(
                  icon: mailActionIcon(a),
                  tooltip: mailActionLabel(s, a),
                  color: switch (a) {
                    MailAction.unstar => c.warm,
                    MailAction.trash || MailAction.deleteDraft => c.danger,
                    MailAction.restore || MailAction.unarchive => c.primary,
                    _ => c.muted,
                  },
                  onTap: () => onAction(a),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }
}
