import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// تقديم طلب طباعة أو تعديله.
class PrintRequestComposeScreen extends StatefulWidget {
  const PrintRequestComposeScreen({
    super.key,
    this.request,
    this.types = const [],
  });

  final PrintRequest? request;

  /// أنواع المستندات كما أرسلها الخادم مع القائمة.
  final List<Map<String, dynamic>> types;

  @override
  State<PrintRequestComposeScreen> createState() =>
      _PrintRequestComposeScreenState();
}

class _PrintRequestComposeScreenState extends State<PrintRequestComposeScreen> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _copies = TextEditingController(text: '1');
  final _picker = ImagePicker();

  late final Future<List<GroupRef>> _groups = context.read<Api>().myGroups();

  String _type = 'Worksheet';
  String _priority = 'Normal';
  String? _group;
  DateTime? _neededBy;
  final List<Map<String, dynamic>> _files = [];
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final r = widget.request;
    if (r != null) {
      _title.text = r.title;
      _notes.text = r.notes ?? '';
      _copies.text = '${r.copies}';
      _type = r.documentType.isEmpty ? _type : r.documentType;
      _priority = r.priority;
      _group = (r.studentGroup?.isEmpty ?? true) ? null : r.studentGroup;
      _neededBy = DateTime.tryParse(r.neededBy ?? '');
      _files.addAll(r.attachments);
    } else if (widget.types.isNotEmpty) {
      _type = (widget.types.first['value'] ?? _type) as String;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _copies.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final s = Strings.of(context);
    setState(() => _uploading = true);
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (shot == null || !mounted) return;
      final r = await context.read<Api>().uploadPrintAttachment(shot.path);
      if (mounted) setState(() => _files.add(r));
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } catch (_) {
      if (mounted) showAppToast(context, s.uploadFailed);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _neededBy ?? now.add(const Duration(days: 2)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _neededBy = picked);
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    if (_title.text.trim().isEmpty) {
      showAppToast(context, s.titleRequired);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<Api>().savePrintRequest({
        if (widget.request != null) 'request': widget.request!.id,
        'title': _title.text.trim(),
        'document_type': _type,
        'priority': _priority,
        'copies': int.tryParse(_copies.text.trim()) ?? 1,
        'needed_by': _neededBy == null
            ? ''
            : _neededBy!.toIso8601String().substring(0, 10),
        'student_group': _group ?? '',
        'notes': _notes.text.trim(),
        'attachments': _files,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.requestSaved);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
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
          widget.request == null ? s.newPrintRequest : s.edit,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          _Label(s.postTitle),
          _Field(controller: _title, hint: s.postTitle),
          const SizedBox(height: 15),
          _Label(s.documentType),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final t in widget.types)
                _Chip(
                  label: serverLabel(
                    context,
                    printTypeLabels,
                    t['value'] as String?,
                    (t['label'] ?? '') as String,
                  ),
                  active: _type == t['value'],
                  onTap: () => setState(() => _type = t['value'] as String),
                ),
            ],
          ),
          const SizedBox(height: 15),
          _Label(s.priority),
          Wrap(
            spacing: 7,
            children: [
              _Chip(
                label: s.normalPriority,
                active: _priority == 'Normal',
                onTap: () => setState(() => _priority = 'Normal'),
              ),
              _Chip(
                label: s.urgent,
                active: _priority == 'Urgent',
                onTap: () => setState(() => _priority = 'Urgent'),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Label(s.copies),
                    _Field(
                      controller: _copies,
                      hint: '1',
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Label(s.neededBy),
                    AppCard(
                      radius: 14,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 14,
                      ),
                      onTap: _pickDate,
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_rounded,
                            size: 17,
                            color: c.muted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _neededBy == null
                                ? Text(
                                    '—',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: c.muted,
                                    ),
                                  )
                                : Num(
                                    _neededBy!
                                        .toIso8601String()
                                        .substring(0, 10),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: c.fg,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          _Label(s.pickClass),
          FutureBuilder<List<GroupRef>>(
            future: _groups,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Skeleton(height: 40, radius: 12);
              }
              final groups = snapshot.data ?? const <GroupRef>[];
              if (groups.isEmpty) {
                return Text(
                  s.noClasses,
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                );
              }
              return Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final g in groups)
                    _Chip(
                      label: g.label,
                      active: _group == g.name,
                      // اختيار الشعبة اختياري: نقرة ثانية تلغيه.
                      onTap: () => setState(
                        () => _group = _group == g.name ? null : g.name,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 15),
          _Label(s.notesLabel),
          _Field(controller: _notes, hint: s.notesLabel, lines: 4),
          const SizedBox(height: 15),
          _Label('${s.files} (${_files.length})'),
          for (final f in _files)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                radius: 13,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.description_rounded,
                      size: 18,
                      color: c.success,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (f['file_name'] ?? '') as String,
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
                      onTap: () => setState(() => _files.remove(f)),
                      child: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
            child: Text(
              _uploading ? s.uploading : s.addFile,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: s.save,
            icon: Icons.check_rounded,
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: context.c.muted,
      ),
    ),
  );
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: active ? c.primary : c.card,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: active ? c.primary : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : c.fg,
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.lines = 1,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String hint;
  final int lines;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 3,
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
