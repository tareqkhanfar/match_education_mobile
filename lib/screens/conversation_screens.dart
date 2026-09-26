import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/teacher_api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/attach_picker.dart';
import '../widgets/kit.dart';
import '../widgets/paged_list.dart';
import '../widgets/server_file.dart';
import '../widgets/teacher_kit.dart';

extension MessagingApi on Api {
  /// كل من يحقّ للمستخدم مراسلته: `{people, groups, courses, policy}`.
  Future<Map<String, dynamic>> audience() async =>
      asMap(await client.get<dynamic>('messaging.audience'));

  /// المحادثة كاملة بمرفقاتها: `{thread, subject, participants, observing,
  /// messages}`. فتحها يعلّم رسائل المستخدم الواردة مقروءة.
  Future<Map<String, dynamic>> conversationOf(String thread) async => asMap(
    await client.get<dynamic>('messaging.conversation', {'thread': thread}),
  );

  /// رسالة واحدة لأشخاص أو شُعب أو مواد (كل مستلم يبدأ محادثة خاصة به)، أو
  /// ردّ داخل محادثة حين يُمرَّر [thread]. يعيد `{sent, messages, recipients}`.
  Future<Map<String, dynamic>> sendChat({
    required String body,
    List<String> recipients = const [],
    List<String> groups = const [],
    List<String> courses = const [],
    String? subject,
    String? thread,
    String? aboutStudent,
    List<UploadedFile> files = const [],
  }) async => asMap(
    await client.post<dynamic>('messaging.send', {
      'body': body,
      if (recipients.isNotEmpty) 'recipients': recipients,
      if (groups.isNotEmpty) 'groups': groups,
      if (courses.isNotEmpty) 'courses': courses,
      if (subject != null && subject.isNotEmpty) 'subject': subject,
      'thread': ?thread,
      'about_student': ?aboutStudent,
      if (files.isNotEmpty) 'files': [for (final f in files) f.toJson()],
    }),
  );
}

/// «2026-08-05 22:55:29.91» ← «2026-08-05 22:55».
String shortStamp(String raw) => raw.length > 16 ? raw.substring(0, 16) : raw;

/// أولياء الأمور لا يرفعون ملفات (نداء الرفع للطاقم والطلاب فقط).
bool canAttach(Role role) => role != Role.parent;

/// محادثة واحدة: الرسائل بمرفقاتها، والرد مع مرفقات. حين تطالع الإدارة
/// محادثة ليست طرفاً فيها (`observing`) تُعرض للقراءة فقط.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.thread,
    required this.title,
    this.aboutStudent,
  });

  final String thread;
  final String title;
  final String? aboutStudent;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  final _reply = TextEditingController();
  final List<UploadedFile> _files = [];
  bool _sending = false;
  bool _uploading = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().conversationOf(widget.thread);

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final api = context.read<Api>();
    final picked = await pickAttachments(context);
    if (picked.isEmpty || !mounted) return;
    if (_files.length + picked.length > 5) {
      showAppToast(
        context,
        L('الحد الأقصى 5 ملفات.', 'At most 5 files.').of(context),
      );
      return;
    }
    setState(() => _uploading = true);
    final done = await uploadPicked(context, picked, api.uploadAssignmentFile);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _files.addAll(done);
    });
  }

  Future<void> _send(Map<String, dynamic> data) async {
    final text = _reply.text.trim();
    if ((text.isEmpty && _files.isEmpty) || _sending) return;
    final me = context.read<AppState>().session?.user;
    final messages = data.objs('messages');
    // الرد لمن كتب إليّ؛ وفي محادثة بدأتُها ولم يُرَدّ عليها، لمن أرسلتُ إليه.
    final incoming = messages.where((m) => !m.flag('outgoing'));
    final recipient = incoming.isNotEmpty
        ? incoming.first.str('sender')
        : messages.isNotEmpty
        ? messages.first.str('recipient')
        : data
              .objs('participants')
              .map((p) => p.str('user'))
              .firstWhere((u) => u != me, orElse: () => '');
    if (recipient.isEmpty) {
      showAppToast(
        context,
        L('تعذّر تحديد المستلم', 'Could not tell who to reply to').of(context),
      );
      return;
    }
    setState(() => _sending = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.sendChat(
        body: text,
        recipients: [recipient],
        thread: widget.thread,
        aboutStudent: widget.aboutStudent,
        files: List.of(_files),
      ),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (res != null) {
        _reply.clear();
        _files.clear();
        _future = _load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final role = context.watch<AppState>().role;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        final data = snap.data;
        final me = context.read<AppState>().session?.user;
        final names = [
          for (final p
              in data?.objs('participants') ?? const <Map<String, dynamic>>[])
            if (p.str('user') != me) p.str('name'),
        ];
        final observing = data?.flag('observing') ?? false;
        return TeacherPage(
          title: names.isEmpty ? widget.title : names.join('، '),
          bottom: data == null || observing
              ? null
              : _composer(data, canAttach(role)),
          body: Builder(
            builder: (context) {
              if (snap.connectionState == ConnectionState.waiting &&
                  data == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ErrorView(
                  error: snap.error,
                  title: Strings.of(context).cannotLoadMessages,
                  onRetry: () => setState(() => _future = _load()),
                );
              }
              final messages = data!.objs('messages');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (data.str('subject').isNotEmpty || observing)
                    Container(
                      color: c.card,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              data.str('subject'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.muted,
                              ),
                            ),
                          ),
                          if (observing)
                            Pill(
                              L('مطالعة إدارية', 'Admin review').of(context),
                              tone: Tone.warm,
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: messages.isEmpty
                        ? EmptyState(
                            icon: Icons.forum_rounded,
                            title: Strings.of(context).noMessages,
                          )
                        : ListView.separated(
                            reverse: true,
                            padding: const EdgeInsets.all(16),
                            itemCount: messages.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) => _Bubble(
                              message: messages[messages.length - 1 - i],
                              showSender: observing,
                            ),
                          ),
                  ),
                  if (observing)
                    Container(
                      color: c.card,
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        L(
                          'تطالع هذه المحادثة للمتابعة فقط، ولا يمكنك الرد فيها.',
                          'You are reviewing this conversation; replies are off.',
                        ).of(context),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _composer(Map<String, dynamic> data, bool attach) {
    final c = context.c;
    final s = Strings.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_files.isNotEmpty || _uploading)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in _files)
                    InputChip(
                      avatar: const Icon(Icons.attach_file_rounded, size: 16),
                      label: Text(f.name, overflow: TextOverflow.ellipsis),
                      onDeleted: () => setState(() => _files.remove(f)),
                    ),
                  if (_uploading)
                    const Padding(
                      padding: EdgeInsets.all(6),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (attach)
                IconButton(
                  tooltip: L('إرفاق ملف', 'Attach a file').of(context),
                  onPressed: _uploading || _sending ? null : _attach,
                  icon: Icon(Icons.attach_file_rounded, color: c.muted),
                ),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.border),
                  ),
                  child: TextField(
                    controller: _reply,
                    minLines: 1,
                    maxLines: 5,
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
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: s.send,
                onPressed: _sending || _uploading ? null : () => _send(data),
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.showSender});

  final Map<String, dynamic> message;
  final bool showSender;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final outgoing = message.flag('outgoing');
    final body = stripHtml(message.str('body')).trim();
    final files = message.objs('files');
    return Align(
      // الرسائل الصادرة في جهة النهاية، والواردة في جهة البداية.
      alignment: outgoing
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: outgoing ? c.primarySoft : c.card,
          borderRadius: BorderRadius.circular(15),
          border: outgoing ? null : Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!outgoing || showSender)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  message.str('sender_name'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: outgoing ? c.primary : c.fg,
                  ),
                ),
              ),
            if (body.isNotEmpty)
              SelectableText(
                body,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.7,
                  color: outgoing ? c.primary : c.fg,
                ),
              ),
            for (final f in files)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => openServerFile(
                      context,
                      f.str('file_url'),
                      name: f.str('file_name'),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.insert_drive_file_rounded,
                            size: 17,
                            color: c.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              f.str('file_name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Num(
              shortStamp(message.str('sent_on')),
              style: TextStyle(fontSize: 10.5, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Target { people, groups, courses }

/// رسالة جديدة: لأشخاص، أو لشعبة كاملة، أو لطلاب مادة — عدّة مستلمين معاً،
/// مع موضوع ومرفقات. كل مستلم يتلقّاها في محادثة خاصة به.
class ComposeMessageScreen extends StatefulWidget {
  const ComposeMessageScreen({super.key, this.to});

  /// مستلم محدّد مسبقاً (من ملف طالب مثلاً).
  final String? to;

  @override
  State<ComposeMessageScreen> createState() => _ComposeMessageScreenState();
}

class _ComposeMessageScreenState extends State<ComposeMessageScreen> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .audience();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  final _search = TextEditingController();
  late final Map<_Target, Set<String>> _picked = {
    _Target.people: {?widget.to},
    _Target.groups: {},
    _Target.courses: {},
  };
  final List<UploadedFile> _files = [];
  _Target _target = _Target.people;
  bool _sending = false;
  bool _uploading = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    _search.dispose();
    super.dispose();
  }

  int get _total => _picked.values.fold(0, (a, s) => a + s.length);

  Future<void> _attach() async {
    final api = context.read<Api>();
    final picked = await pickAttachments(context);
    if (picked.isEmpty || !mounted) return;
    if (_files.length + picked.length > 5) {
      showAppToast(
        context,
        L('الحد الأقصى 5 ملفات.', 'At most 5 files.').of(context),
      );
      return;
    }
    setState(() => _uploading = true);
    final done = await uploadPicked(context, picked, api.uploadAssignmentFile);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _files.addAll(done);
    });
  }

  Future<void> _send() async {
    if (_total == 0) {
      showAppToast(context, Strings.of(context).pickRecipient);
      return;
    }
    if (_body.text.trim().isEmpty && _files.isEmpty) {
      showAppToast(
        context,
        L(
          'اكتب رسالة أو أرفق ملفاً',
          'Write a message or attach a file',
        ).of(context),
      );
      return;
    }
    setState(() => _sending = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.sendChat(
        body: _body.text.trim(),
        recipients: _picked[_Target.people]!.toList(),
        groups: _picked[_Target.groups]!.toList(),
        courses: _picked[_Target.courses]!.toList(),
        subject: _subject.text.trim(),
        files: List.of(_files),
      ),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  String _label(_Target t) => switch (t) {
    _Target.people => L('أشخاص', 'People'),
    _Target.groups => L('شُعب', 'Sections'),
    _Target.courses => L('مواد', 'Subjects'),
  }.of(context);

  /// `(id, name, hint)` لكل خيار في التبويب.
  List<(String, String, String)> _options(
    Map<String, dynamic> a,
    _Target target,
  ) => switch (target) {
    _Target.people => [
      for (final p in a.objs('people'))
        (p.str('user'), p.str('name'), p.str('role')),
    ],
    _Target.groups => [
      for (final g in a.objs('groups'))
        (
          g.str('id'),
          g.str('name'),
          L(
            '${g.integer('members')} طالباً',
            '${g.integer('members')} pupils',
          ).of(context),
        ),
    ],
    _Target.courses => [
      for (final c in a.objs('courses')) (c.str('id'), c.str('name'), ''),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final role = context.watch<AppState>().role;
    return TeacherPage(
      title: s.newMessage,
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: PrimaryButton(
          label: _total == 0
              ? s.send
              : L('إرسال ($_total)', 'Send ($_total)').of(context),
          icon: Icons.send_rounded,
          loading: _sending,
          onPressed: _sending || _uploading ? null : _send,
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(error: snap.error, title: s.cannotLoadContacts);
          }
          final a = snap.data!;
          final targets = [
            _Target.people,
            if (a.objs('groups').isNotEmpty) _Target.groups,
            if (a.objs('courses').isNotEmpty) _Target.courses,
          ];
          final q = _search.text.trim();
          final options = _options(a, _target)
              .where((o) => q.isEmpty || o.$2.contains(q) || o.$3.contains(q))
              .toList();
          final picked = _picked[_target]!;
          final byId = {
            for (final t in targets)
              for (final o in _options(a, t)) o.$1: o.$2,
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              if (targets.length > 1)
                SegmentedButton<_Target>(
                  showSelectedIcon: false,
                  segments: [
                    for (final t in targets)
                      ButtonSegment(
                        value: t,
                        label: Text(
                          _picked[t]!.isEmpty
                              ? _label(t)
                              : '${_label(t)} (${_picked[t]!.length})',
                        ),
                      ),
                  ],
                  selected: {_target},
                  onSelectionChanged: (v) => setState(() {
                    _target = v.first;
                    _search.clear();
                  }),
                ),
              if (_total > 0) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in targets)
                      for (final id in _picked[t]!)
                        InputChip(
                          label: Text(byId[id] ?? id),
                          onDeleted: () =>
                              setState(() => _picked[t]!.remove(id)),
                        ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              SearchBox(
                controller: _search,
                hint: s.searchRecipient,
                onChanged: (_) => setState(() {}),
              ),
              if (a.obj('policy').flag('restricted') &&
                  _target == _Target.people)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    L(
                      'يمكنك مراسلة معلميك وإدارة المدرسة فقط.',
                      'You can message your teachers and the school office only.',
                    ).of(context),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 280),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: options.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          s.noSearchResults,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.muted),
                        ),
                      )
                    : Material(
                        color: Colors.transparent,
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: options.length,
                          itemBuilder: (context, i) {
                            final (id, name, hint) = options[i];
                            return CheckboxListTile(
                              dense: true,
                              value: picked.contains(id),
                              onChanged: (on) => setState(
                                () => on == true
                                    ? picked.add(id)
                                    : picked.remove(id),
                              ),
                              title: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: c.fg,
                                ),
                              ),
                              subtitle: hint.isEmpty
                                  ? null
                                  : Text(
                                      hint,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: c.muted,
                                      ),
                                    ),
                            );
                          },
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              FieldLabel(s.subjectOptional),
              AppTextField(controller: _subject),
              const SizedBox(height: 10),
              FieldLabel(s.messageBody),
              AppTextField(controller: _body, lines: 6),
              if (canAttach(role)) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _uploading ? null : _attach,
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: Text(L('إرفاق ملف', 'Attach a file').of(context)),
                    ),
                    for (final f in _files)
                      InputChip(
                        label: Text(f.name, overflow: TextOverflow.ellipsis),
                        onDeleted: () => setState(() => _files.remove(f)),
                      ),
                    if (_uploading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
