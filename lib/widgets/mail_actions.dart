import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// ما يمكن فعله برسالة واحدة.
///
/// القائمة والقارئ يستخدمان المجموعة نفسها، فلا تتصرّف الرسالة بطريقة في
/// الصندوق وبأخرى عند فتحها. كل إجراء له عكسه — الأرشفة لها «إرجاع»،
/// والمحذوفات لها «استعادة» — لأن إجراءً بلا طريق عودة يُخيف المستخدم من
/// الضغط عليه أصلاً.
enum MailAction {
  star,
  unstar,
  archive,
  unarchive,
  markRead,
  markUnread,
  trash,
  restore,
  deleteDraft,
}

/// الإجراءات المتاحة لهذه الرسالة في هذا المجلد.
///
/// الحالة تُقرأ من الرسالة نفسها، والمجلد احتياط: رسالة تصل من خادم أقدم لا
/// يُرسل `is_deleted` تبقى معروفة الحالة لأنها ظهرت في «المحذوفات».
List<MailAction> mailActionsFor(MailMessage m, String folder) {
  // المسودة لم تُرسل بعد: لا نجمة ولا أرشيف، فقط تُفتح أو تُحذف.
  if (m.isDraft) return const [MailAction.deleteDraft];
  // المجدولة تنتظر وقت إرسالها ولا تُنقل بين المجلدات.
  if (m.isScheduled || folder == 'scheduled') return const [];

  final deleted = m.isDeleted || folder == 'trash';
  if (deleted) return const [MailAction.restore];

  final archived = m.isArchived || folder == 'archive';
  return [
    m.isStarred ? MailAction.unstar : MailAction.star,
    archived ? MailAction.unarchive : MailAction.archive,
    // الرسالة الصادرة مقروءة دائماً عند مرسلها.
    if (!m.outgoing) m.isRead ? MailAction.markUnread : MailAction.markRead,
    MailAction.trash,
  ];
}

/// هل يُخرج الإجراء الرسالة من المجلد المعروض؟ القارئ يُغلق عندها.
bool mailActionLeavesView(MailAction a) => switch (a) {
  MailAction.archive ||
  MailAction.unarchive ||
  MailAction.trash ||
  MailAction.restore ||
  MailAction.deleteDraft => true,
  _ => false,
};

String mailActionLabel(Strings s, MailAction a) => switch (a) {
  MailAction.star => s.starAction,
  MailAction.unstar => s.unstarAction,
  MailAction.archive => s.archiveAction,
  MailAction.unarchive => s.unarchiveAction,
  MailAction.markRead => s.markReadAction,
  MailAction.markUnread => s.markUnreadAction,
  MailAction.trash => s.moveToTrash,
  MailAction.restore => s.restoreAction,
  MailAction.deleteDraft => s.deleteDraftAction,
};

IconData mailActionIcon(MailAction a) => switch (a) {
  MailAction.star => Icons.star_outline_rounded,
  MailAction.unstar => Icons.star_rounded,
  MailAction.archive => Icons.archive_outlined,
  MailAction.unarchive => Icons.unarchive_outlined,
  MailAction.markRead => Icons.mark_email_read_outlined,
  MailAction.markUnread => Icons.mark_email_unread_outlined,
  MailAction.trash => Icons.delete_outline_rounded,
  MailAction.restore => Icons.restore_from_trash_rounded,
  MailAction.deleteDraft => Icons.delete_forever_rounded,
};

bool _destructive(MailAction a) =>
    a == MailAction.trash || a == MailAction.deleteDraft;

/// ينفّذ الإجراء على الخادم ويُعلم المستخدم بما حدث.
///
/// يُعيد `true` حين تغيّر شيء فعلاً، ليُعيد المستدعي التحميل من الخادم —
/// القائمة تُبنى دائماً مما يقوله الخادم، لا من حالة محلية قد تتباعد عنه.
Future<bool> runMailAction(
  BuildContext context,
  MailMessage m,
  MailAction a,
) async {
  final api = context.read<Api>();
  final s = Strings.of(context);

  if (a == MailAction.deleteDraft) {
    final ok = await _confirm(context, s.confirmDeleteDraft, s.delete);
    if (!ok || !context.mounted) return false;
  }

  try {
    final String done;
    switch (a) {
      case MailAction.star:
        await api.setMailFlags(m.id, isStarred: true);
        done = s.starredDone;
      case MailAction.unstar:
        await api.setMailFlags(m.id, isStarred: false);
        done = s.unstarredDone;
      case MailAction.archive:
        await api.setMailFlags(m.id, isArchived: true);
        done = s.archivedDone;
      case MailAction.unarchive:
        await api.setMailFlags(m.id, isArchived: false);
        done = s.unarchivedDone;
      case MailAction.markRead:
        await api.setMailFlags(m.id, isRead: true);
        done = s.readDone;
      case MailAction.markUnread:
        await api.setMailFlags(m.id, isRead: false);
        done = s.unreadDone;
      case MailAction.trash:
        await api.setMailFlags(m.id, isDeleted: true);
        done = s.trashedDone;
      case MailAction.restore:
        await api.setMailFlags(m.id, isDeleted: false);
        done = s.restoredDone;
      case MailAction.deleteDraft:
        await api.deleteDraft(m.id);
        done = s.draftDeletedDone;
    }
    if (context.mounted) showAppToast(context, done);
    return true;
  } on ApiError catch (e) {
    if (context.mounted) showAppToast(context, e.displayIn(context.isArabic));
    return false;
  } catch (_) {
    if (context.mounted) showAppToast(context, s.errGeneric);
    return false;
  }
}

/// قائمة كل الإجراءات، بضغطة مطوّلة على الرسالة.
///
/// السحب وحده كان الطريق الوحيد، وهو خفيّ: من لا يعرف أن الصف يُسحب يظن
/// أن التطبيق لا يؤرشف ولا يميّز أصلاً.
Future<MailAction?> showMailActionSheet(
  BuildContext context,
  MailMessage m,
  String folder,
) {
  final actions = mailActionsFor(m, folder);
  if (actions.isEmpty) return Future.value();
  final s = Strings.of(context);
  final c = context.c;
  return showAppSheet<MailAction>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: s.mailActions),
        const SizedBox(height: 6),
        Text(
          m.titleLine,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
        const SizedBox(height: 10),
        for (final a in actions)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              mailActionIcon(a),
              color: _destructive(a)
                  ? c.danger
                  : (a == MailAction.unstar ? c.warm : c.fg),
            ),
            title: Text(
              mailActionLabel(s, a),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _destructive(a) ? c.danger : c.fg,
              ),
            ),
            onTap: () => Navigator.of(context).pop(a),
          ),
      ],
    ),
  );
}

Future<bool> _confirm(BuildContext context, String text, String action) async {
  final s = Strings.of(context);
  final c = context.c;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(text, style: const TextStyle(fontSize: 14, height: 1.7)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(action, style: TextStyle(color: c.danger)),
        ),
      ],
    ),
  );
  return ok == true;
}
