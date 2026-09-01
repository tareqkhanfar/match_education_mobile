import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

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
  final _picker = ImagePicker();

  late final Future<
    ({List<MailAudience> audiences, List<Map<String, dynamic>> groups})
  >
  _audiences = context.read<Api>().myAudiences();

  MailAudience? _audience;
  final Set<String> _groups = {};
  final List<ContactRef> _to = [];
  final List<Map<String, dynamic>> _attachments = [];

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
    } else if (r != null) {
      _subject.text = (r.subject?.isNotEmpty ?? false) ? 'رد: ${r.subject}' : '';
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
    setState(() => _uploading = true);
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (shot == null) return;
      if (!mounted) return;
      final r = await context.read<Api>().uploadMailAttachment(shot.path);
      if (mounted) setState(() => _attachments.add(r));
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } catch (_) {
      if (mounted) showAppToast(context, context.str.uploadFailed);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Map<String, dynamic> _payload({required bool draft}) => {
    if (widget.draft != null) 'message': widget.draft!.id,
    'is_draft': draft ? 1 : 0,
    'subject': _subject.text.trim(),
    'body': '<p>${_body.text.trim()}</p>',
    // إما جمهور، أو أشخاص — لا نخلط بينهما.
    if (_audience != null) 'audience': _audience!.key,
    if (_audience != null && _groups.isNotEmpty)
      'audience_groups': _groups.toList(),
    if (_audience == null && _to.isNotEmpty)
      'to': _to.map((c) => c.user).toList(),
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
      showAppToast(context, draft ? s.draftSaved : s.messageSent);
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
            Text(s.pickAudience, style: TextStyle(fontSize: 12.5, color: c.muted)),
            const SizedBox(height: 9),
            FutureBuilder<
              ({List<MailAudience> audiences, List<Map<String, dynamic>> groups})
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
                          if (_audience != null) _to.clear();
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _audience?.key == a.key
                                ? c.primary
                                : c.card,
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
                          }),
                        ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 16),
          ],
          if (_audience == null) ...[
            Text(s.to, style: TextStyle(fontSize: 12.5, color: c.muted)),
            const SizedBox(height: 9),
            _RecipientPicker(
              selected: _to,
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 16),
          ],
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
          const SizedBox(height: 20),
          PrimaryButton(
            label: s.send,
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
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
  });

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
