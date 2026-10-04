import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/attach_picker.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import '../widgets/bidi_text.dart';

extension MailExtrasApi on Api {
  /// `{recipients: [{user, name, kind, copy, enabled}], total, groups,
  /// disabled}` — كما سيوسّعها الإرسال نفسه.
  Future<Map<String, dynamic>> previewMailRecipients(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('mail.preview_recipients', {'payload': payload}),
  );

  /// سحب رسالة مجدولة؛ تعود مسودة.
  Future<Map<String, dynamic>> cancelScheduledMail(String message) async =>
      asMap(
        await client.post<dynamic>('mail.cancel_schedule', {
          'message': message,
        }),
      );

  /// قوالبي وقوالب الزملاء المشتركة: `{templates, placeholders}`.
  Future<Map<String, dynamic>> mailTemplates() async =>
      asMap(await client.get<dynamic>('mail.list_templates'));

  Future<Map<String, dynamic>> saveMailTemplate(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('mail.save_template', {'payload': payload}),
  );

  Future<Map<String, dynamic>> deleteMailTemplate(String template) async =>
      asMap(
        await client.post<dynamic>('mail.delete_template', {
          'template': template,
        }),
      );

  /// القالب بعد تعويض رموزه: `{subject, body, title}`.
  Future<Map<String, dynamic>> applyMailTemplate(String template) async =>
      asMap(
        await client.post<dynamic>('mail.apply_template', {
          'template': template,
        }),
      );
}

/// إنشاء رسالة.
///
/// القاعدة الحاكمة: الجمهور يُرسل **كمفتاح** ولا يُفكّ إلى عناوين. الخادم
/// هو من يوسّعه، فتبقى سياسة المدرسة محفوظة ولا تتسرّب قوائم المستخدمين
/// إلى الجهاز. لذلك نعرض بطاقة جمهور واحدة بعدد المستلمين، لا أسماءهم.
class MailComposeScreen extends StatefulWidget {
  const MailComposeScreen({super.key, this.draft, this.replyTo});

  /// مسودة قائمة نُكملها.
  final MailMessage? draft;

  /// الرسالة التي نردّ عليها — تربط الرسالة بالسلسلة.
  final MailMessage? replyTo;

  @override
  State<MailComposeScreen> createState() => _MailComposeScreenState();
}

class _MailComposeScreenState extends State<MailComposeScreen> {
  final _subject = TextEditingController();
  final _body = TextEditingController();

  late final Future<
    ({List<MailAudience> audiences, List<Map<String, dynamic>> groups})
  >
  _audiences = context.read<Api>().myAudiences();

  MailAudience? _audience;
  final Set<String> _groups = {};

  /// أشخاص من الجمهور أُلغي تحديدهم — لا يتّسع بهم الجمهور أبداً.
  final Set<String> _exclude = {};
  Future<Map<String, dynamic>>? _audiencePreview;

  void _refreshPreview() {
    _exclude.clear();
    _audiencePreview = _audience == null
        ? null
        : context.read<Api>().previewAudience(_audience!.key, _groups.toList());
  }

  final List<ContactRef> _to = [];
  final List<ContactRef> _cc = [];
  final List<ContactRef> _bcc = [];
  final List<Map<String, dynamic>> _attachments = [];
  bool _showCc = false;
  bool _noReply = false;
  bool _copyGuardians = false;

  /// موعد الإرسال المؤجّل؛ null للإرسال الآن.
  DateTime? _schedule;

  bool _sending = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    final r = widget.replyTo;
    if (d != null) {
      _subject.text = d.subject ?? '';
      _body.text = d.plainBody;
      _attachments.addAll(d.attachments);
      for (final r in d.recipients) {
        final ref = ContactRef(
          user: r.str('user'),
          name: r.str('name', r.str('user')),
        );
        switch (r.str('kind')) {
          case 'cc':
            _cc.add(ref);
          case 'bcc':
            _bcc.add(ref);
          default:
            if (d.audienceKey == null) _to.add(ref);
        }
      }
      _showCc = _cc.isNotEmpty || _bcc.isNotEmpty;
      _noReply = d.noReply;
      _copyGuardians = d.copyGuardians;
      _schedule = DateTime.tryParse(d.scheduledFor ?? '');
    } else if (r != null) {
      _subject.text = (r.subject?.isNotEmpty ?? false)
          ? 'رد: ${r.subject}'
          : '';
      // الرد يذهب للمُرسِل وحده، لا لجمهور الرسالة الأصلية.
      _to.add(ContactRef(user: r.sender, name: r.senderName));
    }
  }

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final api = context.read<Api>();
    final picked = await pickAttachments(context);
    if (picked.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    final done = await uploadPicked(
      context,
      picked,
      (path) async => asMap(await api.uploadMailAttachment(path)),
    );
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _attachments.addAll([for (final f in done) f.toJson()]);
    });
  }

  /// من سيصله فعلاً — يحسبه الخادم بالدالة نفسها التي يرسل بها.
  Future<void> _preview() async {
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.previewMailRecipients(_payload(draft: false)),
    );
    if (res == null || !mounted) return;
    await showAppSheet<void>(context, child: _PreviewSheet(result: res));
  }

  Future<void> _templates() async {
    final picked = await showAppSheet<Map<String, dynamic>>(
      context,
      child: _TemplatesSheet(
        subject: _subject.text.trim(),
        body: _body.text.trim(),
      ),
    );
    if (picked == null || !mounted) return;
    final api = context.read<Api>();
    final applied = await runAction(
      context,
      () => api.applyMailTemplate(picked.str('name')),
    );
    if (applied == null || !mounted) return;
    setState(() {
      if (applied.str('subject').isNotEmpty) {
        _subject.text = applied.str('subject');
      }
      _body.text = stripHtml(applied.str('body')).trim();
    });
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _schedule ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _schedule ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (!at.isAfter(DateTime.now())) {
      if (mounted) {
        showAppToast(
          context,
          L('اختر وقتاً في المستقبل', 'Pick a time in the future').of(context),
        );
      }
      return;
    }
    setState(() => _schedule = at);
  }

  String get _scheduleText {
    final d = _schedule!;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${isoDate(d)} ${two(d.hour)}:${two(d.minute)}';
  }

  Map<String, dynamic> _payload({required bool draft}) => {
    if (widget.draft != null) 'message': widget.draft!.id,
    'is_draft': draft ? 1 : 0,
    'subject': _subject.text.trim(),
    'body': '<p>${_body.text.trim()}</p>',
    // جمهور وأشخاص بالاسم معاً؛ الخادم يوحّدهم بلا تكرار.
    if (_audience != null) 'audience': _audience!.key,
    if (_audience != null && _groups.isNotEmpty)
      'audience_groups': _groups.toList(),
    if (_audience != null && _exclude.isNotEmpty)
      'audience_exclude': _exclude.toList(),
    'to': _to.map((c) => c.user).toList(),
    'cc': _cc.map((c) => c.user).toList(),
    'bcc': _bcc.map((c) => c.user).toList(),
    'no_reply': _noReply ? 1 : 0,
    'copy_guardians': _copyGuardians ? 1 : 0,
    if (!draft && _schedule != null) 'scheduled_for': '$_scheduleText:00',
    if (_attachments.isNotEmpty) 'attachments': _attachments,
    if (widget.replyTo != null) 'reply_to': widget.replyTo!.id,
    if (widget.replyTo?.aboutStudent != null)
      'about_student': widget.replyTo!.aboutStudent,
  };

  Future<void> _submit({required bool draft}) async {
    final s = Strings.of(context);
    if (!draft) {
      if (_audience == null && _to.isEmpty) {
        showAppToast(context, s.recipientsRequired);
        return;
      }
      if (_subject.text.trim().isEmpty) {
        showAppToast(
          context,
          L('عنوان الرسالة مطلوب', 'A subject is required').of(context),
        );
        return;
      }
      if (_body.text.trim().isEmpty) {
        showAppToast(context, s.bodyRequired);
        return;
      }
    }
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await context.read<Api>().saveMessage(_payload(draft: draft));
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(
        context,
        draft
            ? s.draftSaved
            : _schedule != null
            ? L('تمت جدولة الرسالة', 'Message scheduled').of(context)
            : s.messageSent,
      );
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: c.muted),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Text(
          s.compose,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : () => _submit(draft: true),
            child: Text(
              s.saveDraft,
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        children: [
          // الرد يبقى موجّهاً للمرسل؛ لا نعرض اختيار الجمهور.
          if (widget.replyTo == null) ...[
            Text(
              s.pickAudience,
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            const SizedBox(height: 9),
            FutureBuilder<
              ({
                List<MailAudience> audiences,
                List<Map<String, dynamic>> groups,
              })
            >(
              future: _audiences,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Skeleton(height: 44, radius: 13);
                }
                final list = snapshot.data?.audiences ?? const <MailAudience>[];
                if (list.isEmpty) {
                  return Text(
                    s.orPickPeople,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in list)
                      GestureDetector(
                        onTap: () => setState(() {
                          _audience = _audience?.key == a.key ? null : a;
                          _groups.clear();
                          _refreshPreview();
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _audience?.key == a.key ? c.primary : c.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _audience?.key == a.key
                                  ? c.primary
                                  : c.border,
                            ),
                          ),
                          child: Text(
                            a.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _audience?.key == a.key
                                  ? Colors.white
                                  : c.fg,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (_audience?.canNarrow ?? false) ...[
              const SizedBox(height: 14),
              Text(
                s.narrowToSections,
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
              const SizedBox(height: 9),
              FutureBuilder<
                ({
                  List<MailAudience> audiences,
                  List<Map<String, dynamic>> groups,
                })
              >(
                future: _audiences,
                builder: (context, snapshot) {
                  final groups = snapshot.data?.groups ?? const [];
                  if (groups.isEmpty) return const SizedBox.shrink();
                  return Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final g in groups)
                        _Chip(
                          label: (g['label'] ?? g['id'] ?? '') as String,
                          active: _groups.contains(g['id']),
                          onTap: () => setState(() {
                            final id = g['id'] as String;
                            _groups.contains(id)
                                ? _groups.remove(id)
                                : _groups.add(id);
                            _refreshPreview();
                          }),
                        ),
                    ],
                  );
                },
              ),
            ],
            if (_audiencePreview != null) ...[
              const SizedBox(height: 12),
              _AudienceRecipients(
                future: _audiencePreview!,
                excluded: _exclude,
                onChanged: () => setState(() {}),
              ),
            ],
            const SizedBox(height: 16),
          ],
          Text(
            _audience == null
                ? s.to
                : L(
                    'وأشخاص بالاسم (اختياري)',
                    'And named people (optional)',
                  ).of(context),
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
          const SizedBox(height: 9),
          _RecipientPicker(selected: _to, onChanged: () => setState(() {})),
          if (_showCc) ...[
            const SizedBox(height: 12),
            Text(
              L('نسخة', 'Cc').of(context),
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            const SizedBox(height: 9),
            _RecipientPicker(selected: _cc, onChanged: () => setState(() {})),
            const SizedBox(height: 12),
            Text(
              L('نسخة مخفية', 'Bcc').of(context),
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            const SizedBox(height: 9),
            _RecipientPicker(selected: _bcc, onChanged: () => setState(() {})),
            const SizedBox(height: 4),
            Text(
              L(
                'المستلمون في «نسخة مخفية» لا يظهرون لبقية المستلمين.',
                'Bcc recipients are hidden from everyone else.',
              ).of(context),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
          ] else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _showCc = true),
                child: Text(L('+ نسخة / نسخة مخفية', '+ Cc / Bcc').of(context)),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  s.subject,
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ),
              TextButton.icon(
                onPressed: _templates,
                icon: const Icon(Icons.bookmarks_rounded, size: 17),
                label: Text(L('القوالب', 'Templates').of(context)),
              ),
            ],
          ),
          _Input(controller: _subject, hint: s.subject),
          const SizedBox(height: 11),
          _Input(controller: _body, hint: s.messageBody, lines: 8),
          const SizedBox(height: 13),
          OutlinedButton(
            onPressed: _uploading ? null : _attach,
            style: OutlinedButton.styleFrom(
              foregroundColor: c.primary,
              side: BorderSide(color: c.border),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _uploading
                      ? Icons.hourglass_top_rounded
                      : Icons.attach_file_rounded,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  _uploading ? s.uploading : s.addAttachment,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          for (final a in _attachments) ...[
            const SizedBox(height: 9),
            AppCard(
              radius: 13,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Icon(Icons.description_rounded, size: 18, color: c.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      (a['file_name'] ?? '') as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _attachments.remove(a)),
                    child: Icon(Icons.close_rounded, size: 17, color: c.muted),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          SwitchRow(
            title: L('نسخة لأولياء الأمور', 'Copy the guardians').of(context),
            subtitle: L(
              'يُضاف وليّ أمر كل طالب مستلم تلقائياً.',
              "Each pupil recipient's guardians are added.",
            ).of(context),
            value: _copyGuardians,
            onChanged: (v) => setState(() => _copyGuardians = v),
          ),
          SwitchRow(
            title: L('بلا ردود', 'No replies').of(context),
            subtitle: L(
              'إعلان للقراءة فقط؛ لا يستطيع المستلمون الرد.',
              'Read-only notice; recipients cannot reply.',
            ).of(context),
            value: _noReply,
            onChanged: (v) => setState(() => _noReply = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PickerBox(
                  icon: Icons.schedule_send_rounded,
                  text: _schedule == null
                      ? L('إرسال الآن', 'Send now').of(context)
                      : L(
                          'يُرسل في $_scheduleText',
                          'Sends at $_scheduleText',
                        ).of(context),
                  placeholder: _schedule == null,
                  onTap: _pickSchedule,
                ),
              ),
              if (_schedule != null)
                IconButton(
                  tooltip: L('إلغاء الجدولة', 'Send now instead').of(context),
                  onPressed: () => setState(() => _schedule = null),
                  icon: Icon(Icons.close_rounded, color: c.muted),
                ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _sending ? null : _preview,
            icon: const Icon(Icons.groups_rounded, size: 18),
            label: Text(L('من سيصله؟', 'Who will get it?').of(context)),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: _schedule == null
                ? s.send
                : L('جدولة الإرسال', 'Schedule').of(context),
            icon: Icons.send_rounded,
            loading: _sending,
            onPressed: () => _submit(draft: false),
          ),
          if (widget.draft != null) ...[
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () async {
                  await context.read<Api>().deleteDraft(widget.draft!.id);
                  if (!context.mounted) return;
                  Navigator.of(context).pop(true);
                  showAppToast(context, s.draftDeleted);
                },
                child: Text(
                  s.deleteDraftAction,
                  style: TextStyle(fontSize: 13, color: c.danger),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: active ? c.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? c.primary : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? c.primary : c.fg,
          ),
        ),
      ),
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.controller,
    required this.hint,
    this.lines = 1,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final int lines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 4,
        style: TextStyle(fontSize: 13.5, height: 1.6, color: c.fg),
        decoration: InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13.5, color: c.muted),
        ),
      ),
    );
  }
}

/// بحث المستلمين — يُستدعى الخادم عند الكتابة، فلا نحمّل دليلاً كاملاً.
class _RecipientPicker extends StatefulWidget {
  const _RecipientPicker({required this.selected, required this.onChanged});

  final List<ContactRef> selected;
  final VoidCallback onChanged;

  @override
  State<_RecipientPicker> createState() => _RecipientPickerState();
}

class _RecipientPickerState extends State<_RecipientPicker> {
  final _q = TextEditingController();
  List<ContactRef> _results = const [];
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _search(String v) {
    final now = DateTime.now();
    _last = now;
    // تأجيل: لا نرسل طلباً على كل حرف.
    Future.delayed(const Duration(milliseconds: 400), () async {
      if (!mounted || _last != now || v.trim().length < 2) return;
      try {
        final r = await context.read<Api>().searchRecipients(v.trim());
        if (mounted) setState(() => _results = r);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.selected.isNotEmpty) ...[
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final r in widget.selected)
                GestureDetector(
                  onTap: () {
                    widget.selected.remove(r);
                    widget.onChanged();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          r.name,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.close_rounded, size: 14, color: c.primary),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
        ],
        _Input(
          controller: _q,
          hint: Strings.of(context).searchRecipient,
          onChanged: _search,
        ),
        if (_results.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final r in _results.take(6))
            AppCard(
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              onTap: () {
                if (!widget.selected.any((x) => x.user == r.user)) {
                  widget.selected.add(r);
                }
                setState(() {
                  _results = const [];
                  _q.clear();
                });
                widget.onChanged();
              },
              child: Row(
                children: [
                  Monogram(r.initials, size: 30, fontSize: 10.5),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      r.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  if (r.role.isNotEmpty)
                    Text(
                      r.role,
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// من سيصله فعلاً، مجمّعين حسب النوع.
class _PreviewSheet extends StatelessWidget {
  const _PreviewSheet({required this.result});

  final Map<String, dynamic> result;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final rows = result.objs('recipients');
    String kind(String k) => switch (k) {
      'student' => L('طالب', 'Pupil'),
      'guardian' => L('وليّ أمر', 'Guardian'),
      _ => L('موظف', 'Staff'),
    }.of(context);
    String copy(String k) => switch (k) {
      'cc' => L(' · نسخة', ' · cc'),
      'bcc' => L(' · مخفية', ' · bcc'),
      _ => L('', ''),
    }.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: L(
              '${result.integer('total')} مستلماً',
              '${result.integer('total')} recipients',
            ).of(context),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                L(
                  'لن تصل الرسالة إلى أحد بهذا التحديد.',
                  'Nobody would receive this message.',
                ).of(context),
                textAlign: TextAlign.center,
                style: TextStyle(color: c.danger),
              ),
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in result.objs('groups'))
                  Pill(
                    '${kind(g.str('kind'))}: ${g.integer('count')}',
                    tone: Tone.primary,
                  ),
                if (result.integer('disabled') > 0)
                  Pill(
                    L(
                      '${result.integer('disabled')} حساب معطّل',
                      '${result.integer('disabled')} disabled',
                    ).of(context),
                    tone: Tone.warm,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  final r = rows[i];
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      r.str('name'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: r.flag('enabled') ? c.fg : c.muted,
                      ),
                    ),
                    subtitle: Text(
                      '${kind(r.str('kind'))}${copy(r.str('copy'))}'
                      '${r.flag('enabled') ? '' : L(' · معطّل', ' · disabled').of(context)}',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// قوالب الرسائل: اختيار قالب يملأ الموضوع والنص، أو حفظ الحالية قالباً.
/// يعيد القالب المختار.
class _TemplatesSheet extends StatefulWidget {
  const _TemplatesSheet({required this.subject, required this.body});

  final String subject;
  final String body;

  @override
  State<_TemplatesSheet> createState() => _TemplatesSheetState();
}

class _TemplatesSheetState extends State<_TemplatesSheet> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .mailTemplates();
  final _title = TextEditingController();
  bool _saving = false;
  bool _shared = false;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _reload() => setState(() {
    _future = context.read<Api>().mailTemplates();
  });

  Future<void> _keep() async {
    if (_title.text.trim().isEmpty) {
      showAppToast(
        context,
        L('اسم القالب مطلوب', 'A name is required').of(context),
      );
      return;
    }
    setState(() => _busy = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveMailTemplate({
        'title': _title.text.trim(),
        'subject': widget.subject,
        'body': widget.body.isEmpty ? '' : textToHtml(widget.body),
        'is_shared': _shared ? 1 : 0,
      }),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) {
        _saving = false;
        _title.clear();
      }
    });
    if (res != null) _reload();
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف القالب «${t.str('title')}»؟',
        'Delete “${t.str('title')}”?',
      ).of(context),
      body: L(
        'لن يؤثر ذلك على الرسائل المُرسلة.',
        'Sent messages are not affected.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.deleteMailTemplate(t.str('name')),
    );
    if (res != null && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          final templates = snap.data?.objs('templates') ?? const [];
          final tokens = [
            for (final p in snap.data?.objs('placeholders') ?? const [])
              p.str('token'),
          ];
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(title: L('قوالب الرسائل', 'Templates').of(context)),
              if (snap.connectionState == ConnectionState.waiting &&
                  !snap.hasData)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snap.hasError)
                ErrorView(
                  error: snap.error,
                  title: L('تعذّر التحميل', 'Could not load').of(context),
                  onRetry: _reload,
                )
              else if (templates.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    L(
                      'لا توجد قوالب بعد — احفظ رسالتك الحالية قالباً.',
                      'No templates yet — save this message as one.',
                    ).of(context),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final t in templates)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          onTap: () => Navigator.of(context).pop(t),
                          title: Text(
                            t.str('title'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          subtitle: Text(
                            [
                              t.str('category'),
                              if (!t.flag('mine'))
                                L(
                                  'من ${t.str('owner_name')}',
                                  'from ${t.str('owner_name')}',
                                ).of(context),
                              if (t.str('subject').isNotEmpty) t.str('subject'),
                            ].where((x) => x.isNotEmpty).join(' · ').bidi,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                          trailing: t.flag('mine')
                              ? IconButton(
                                  tooltip: L('حذف', 'Delete').of(context),
                                  onPressed: () => _delete(t),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: c.danger,
                                  ),
                                )
                              : null,
                        ),
                    ],
                  ),
                ),
              const Divider(),
              if (_saving) ...[
                FieldLabel(L('اسم القالب', 'Template name').of(context)),
                AppTextField(
                  controller: _title,
                  hint: L(
                    'مثال: إشعار غياب',
                    'e.g. Absence notice',
                  ).of(context),
                ),
                SwitchRow(
                  title: L(
                    'مشاركته مع الزملاء (للقراءة فقط)',
                    'Share with colleagues (read-only)',
                  ).of(context),
                  value: _shared,
                  onChanged: (v) => setState(() => _shared = v),
                ),
                PrimaryButton(
                  label: L('حفظ القالب', 'Save template').of(context),
                  loading: _busy,
                  onPressed: _busy ? null : _keep,
                ),
              ] else
                TextButton(
                  onPressed: () => setState(() => _saving = true),
                  child: Text(
                    L(
                      '+ حفظ الرسالة الحالية قالباً',
                      '+ Save this message as a template',
                    ).of(context),
                  ),
                ),
              if (tokens.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 8),
                  child: Text(
                    L(
                      'رموز تُستبدل تلقائياً: ${tokens.join('، ')}',
                      'Filled in automatically: ${tokens.join(', ')}',
                    ).of(context),
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// من يصله الجمهور المختار — كلهم محدَّدون، وإلغاء التحديد يستبعد صاحبه من
/// هذه الرسالة.
class _AudienceRecipients extends StatefulWidget {
  const _AudienceRecipients({
    required this.future,
    required this.excluded,
    required this.onChanged,
  });

  final Future<Map<String, dynamic>> future;
  final Set<String> excluded;
  final VoidCallback onChanged;

  @override
  State<_AudienceRecipients> createState() => _AudienceRecipientsState();
}

class _AudienceRecipientsState extends State<_AudienceRecipients> {
  String _find = '';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = Strings.of(context).isArabic;
    return FutureBuilder<Map<String, dynamic>>(
      future: widget.future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator(minHeight: 2);
        }
        final all = snap.data?.objs('recipients') ?? const [];
        if (all.isEmpty) {
          return Text(
            ar ? 'لا يوجد مستلمون في هذا الجمهور.' : 'Nobody in this audience.',
            style: TextStyle(fontSize: 12, color: c.muted),
          );
        }
        final shown = _find.trim().isEmpty
            ? all
            : all.where((r) => r.str('name').contains(_find.trim())).toList();
        final kept = all.length - widget.excluded.length;
        return Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Num(
                      ar
                          ? 'المستلمون ($kept من ${all.length})'
                          : 'Recipients ($kept of ${all.length})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      widget.excluded.clear();
                      widget.onChanged();
                    },
                    child: Text(ar ? 'الكل' : 'All'),
                  ),
                  TextButton(
                    onPressed: () {
                      widget.excluded.addAll(all.map((r) => r.str('user')));
                      widget.onChanged();
                    },
                    child: Text(ar ? 'لا أحد' : 'None'),
                  ),
                ],
              ),
              if (all.length > 8)
                TextField(
                  onChanged: (v) => setState(() => _find = v),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    hintText: ar ? 'ابحث في المستلمين…' : 'Search recipients…',
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in shown)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: !widget.excluded.contains(r.str('user')),
                        onChanged: (on) {
                          on == true
                              ? widget.excluded.remove(r.str('user'))
                              : widget.excluded.add(r.str('user'));
                          widget.onChanged();
                        },
                        title: Text(
                          r.str('name'),
                          style: TextStyle(fontSize: 13, color: c.fg),
                        ),
                        secondary: Text(
                          r.str('role'),
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
