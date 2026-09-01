import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// كتابة منشور أو تعديله.
///
/// نعرض خيارات الجمهور كاملة ونترك الرفض للخادم: المعلّم لا ينشر للمدرسة
/// كاملة ولا لشعبة لا يدرّسها، والقرار هناك. إخفاء الخيار راحةٌ للمستخدم،
/// لا حاجزَ أمان.
class CommunityComposeScreen extends StatefulWidget {
  const CommunityComposeScreen({super.key, this.post});

  final CommunityPost? post;

  @override
  State<CommunityComposeScreen> createState() => _CommunityComposeScreenState();
}

class _CommunityComposeScreenState extends State<CommunityComposeScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _picker = ImagePicker();

  late final Future<List<GroupRef>> _groups = context.read<Api>().myGroups();

  String _type = 'Achievement';
  String _audience = 'Class';
  String? _group;
  String? _student;
  String? _studentName;
  bool _publish = true;
  bool _allowComments = true;
  bool _pinned = false;

  final List<Map<String, dynamic>> _photos = [];
  bool _saving = false;
  bool _uploading = false;

  static const _maxPhotos = 10;

  @override
  void initState() {
    super.initState();
    final p = widget.post;
    if (p != null) {
      _title.text = p.title;
      _body.text = p.plainBody;
      _type = p.postType.isEmpty ? _type : p.postType;
      _audience = p.audience.isEmpty ? _audience : p.audience;
      _group = (p.studentGroup?.isEmpty ?? true) ? null : p.studentGroup;
      _studentName = p.studentName;
      _publish = p.isPublished;
      _allowComments = p.allowComments;
      _pinned = p.pinned;
      _photos.addAll(p.photos);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final s = Strings.of(context);
    if (_photos.length >= _maxPhotos) {
      showAppToast(context, s.maxPhotos(_maxPhotos));
      return;
    }
    setState(() => _uploading = true);
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (shot == null || !mounted) return;
      final r = await context.read<Api>().uploadPostPhoto(shot.path);
      if (mounted) setState(() => _photos.add(r));
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } catch (_) {
      if (mounted) showAppToast(context, s.uploadFailed);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickStudent() async {
    if (_group == null) {
      showAppToast(context, Strings.of(context).pickClass);
      return;
    }
    final picked = await showAppSheet<RosterStudent>(
      context,
      child: _StudentSheet(studentGroup: _group!),
    );
    if (picked != null && mounted) {
      setState(() {
        _student = picked.id;
        _studentName = picked.name;
      });
    }
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    if (_title.text.trim().isEmpty) {
      showAppToast(context, s.titleRequired);
      return;
    }
    if (_audience == 'Class' && (_group == null || _group!.isEmpty)) {
      showAppToast(context, s.pickClass);
      return;
    }
    if (_audience == 'Student' && (_student == null || _student!.isEmpty)) {
      showAppToast(context, s.pickStudent);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<Api>().savePost({
        if (widget.post != null) 'post': widget.post!.id,
        'title': _title.text.trim(),
        'body': '<p>${_body.text.trim()}</p>',
        'post_type': _type,
        'audience': _audience,
        // الحقول غير المتعلقة بالجمهور المختار تُمسح صراحة، وإلا بقي
        // ربطٌ قديم من تعديل سابق.
        'student_group': _audience == 'School' ? '' : (_group ?? ''),
        'student': _audience == 'Student' ? (_student ?? '') : '',
        'is_published': _publish ? 1 : 0,
        'allow_comments': _allowComments ? 1 : 0,
        'pinned': _pinned ? 1 : 0,
        'photos': _photos,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.postSaved);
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
          widget.post == null ? s.newPost : s.edit,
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
          _Label(s.messageBody),
          _Field(controller: _body, hint: s.messageBody, lines: 6),
          const SizedBox(height: 16),
          _Label(s.documentType),
          _Options(
            values: communityPostTypes,
            current: _type,
            onPick: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 16),
          _Label(s.audience),
          _Options(
            values: communityAudiences,
            current: _audience,
            onPick: (v) => setState(() {
              _audience = v;
              if (v == 'School') {
                _group = null;
                _student = null;
                _studentName = null;
              }
              if (v != 'Student') {
                _student = null;
                _studentName = null;
              }
            }),
          ),
          if (_audience != 'School') ...[
            const SizedBox(height: 15),
            _Label(s.pickClass),
            FutureBuilder<List<GroupRef>>(
              future: _groups,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Skeleton(height: 44, radius: 13);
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
                        onTap: () => setState(() {
                          _group = g.name;
                          _student = null;
                          _studentName = null;
                        }),
                      ),
                  ],
                );
              },
            ),
          ],
          if (_audience == 'Student') ...[
            const SizedBox(height: 15),
            _Label(s.pickStudent),
            AppCard(
              radius: 14,
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 13,
              ),
              onTap: _pickStudent,
              child: Row(
                children: [
                  Icon(Icons.person_rounded, size: 18, color: c.muted),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _studentName ?? s.pickStudent,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _studentName == null ? c.muted : c.fg,
                      ),
                    ),
                  ),
                  Icon(Icons.expand_more_rounded, size: 18, color: c.muted),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          _Label('${s.photos} (${_photos.length}/$_maxPhotos)'),
          if (_photos.isNotEmpty)
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: RemoteImage(
                        url: _photos[i]['file_url'] as String?,
                        width: 92,
                        height: 92,
                      ),
                    ),
                    PositionedDirectional(
                      top: 4,
                      end: 4,
                      child: GestureDetector(
                        onTap: () => setState(() => _photos.removeAt(i)),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _uploading ? null : _addPhoto,
            style: OutlinedButton.styleFrom(
              foregroundColor: c.primary,
              side: BorderSide(color: c.border),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              _uploading ? s.uploading : s.addPhoto,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 18),
          _Switch(
            label: s.publishNow,
            value: _publish,
            onChanged: (v) => setState(() => _publish = v),
          ),
          _Switch(
            label: s.allowComments,
            value: _allowComments,
            onChanged: (v) => setState(() => _allowComments = v),
          ),
          _Switch(
            label: s.pinToTop,
            value: _pinned,
            onChanged: (v) => setState(() => _pinned = v),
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

class _StudentSheet extends StatelessWidget {
  const _StudentSheet({required this.studentGroup});

  final String studentGroup;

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
          SheetHeader(title: s.pickStudent),
          const SizedBox(height: 12),
          Flexible(
            child: FutureBuilder<List<RosterStudent>>(
              future: context.read<Api>().classStudents(studentGroup),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadRoster,
                  );
                }
                final rows = snapshot.data ?? const <RosterStudent>[];
                if (rows.isEmpty) {
                  return EmptyState(
                    icon: Icons.person_off_rounded,
                    title: s.noStudentsInSection,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => AppCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    onTap: () => Navigator.of(context).pop(rows[i]),
                    child: Row(
                      children: [
                        Monogram(rows[i].initials, size: 34, fontSize: 11),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            rows[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                );
              },
            ),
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

class _Options extends StatelessWidget {
  const _Options({
    required this.values,
    required this.current,
    required this.onPick,
  });

  final Map<String, L> values;
  final String current;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    runSpacing: 7,
    children: [
      for (final e in values.entries)
        _Chip(
          label: e.value.of(context),
          active: current == e.key,
          onTap: () => onPick(e.key),
        ),
    ],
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

class _Switch extends StatelessWidget {
  const _Switch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: c.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.hint, this.lines = 1});

  final TextEditingController controller;
  final String hint;
  final int lines;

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
