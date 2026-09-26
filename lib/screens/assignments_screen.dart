import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'assignment_detail_screen.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// Assignments, with the prototype's three tabs. What each tab means depends
/// on the persona: a student sees their own work, a teacher sees the class's
/// submissions waiting to be marked.
class AssignmentsScreen extends StatefulWidget {
  const AssignmentsScreen({super.key});

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  int _tab = 0;
  late Future<List<AssignmentRow>> _future;
  String? _loadedFor;

  /// Tab labels differ by role, as the prototype's `asgSets` split does.
  List<String> _tabsFor(Strings s) => isStaff(context.read<AppState>().role)
      ? [s.needsGrading, s.open, s.closed]
      : [s.due, s.submitted, s.graded];

  /// التبويب يُطبَّق هنا لا على الخادم.
  ///
  /// كان التطبيق يمرّر `status: pending|submitted|graded` إلى الخادم، وهي
  /// حالات **تسليم الطالب**؛ بينما `MS Assignment.status` حالة الواجب نفسه
  /// ولا تقبل إلا Open وGrading وClosed. فلا يتطابق شيء أبداً وتعود كل
  /// تبويبات الأسرة فارغة مهما كان لديها من واجبات. الويب لا يرسل الحقل
  /// أصلاً ويصنّف من `my_submission` — وهذا ما نفعله الآن.
  bool _inTab(AssignmentRow a, bool staff) {
    final raw = a.mine?.statusRaw ?? '';
    if (staff) {
      return switch (_tab) {
        0 => raw == 'Submitted',
        1 => a.statusRaw == 'Open' || a.status == 'Open',
        _ => a.statusRaw == 'Closed' || a.status == 'Closed',
      };
    }
    return switch (_tab) {
      // «مستحقة»: لم يُسلّم بعد.
      0 => raw.isEmpty,
      1 => raw == 'Submitted' || raw == 'Late' || raw == 'Returned',
      _ => raw == 'Graded',
    };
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

  Future<List<AssignmentRow>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().listAssignments(student: app.viewedStudent);
  }

  // تبديل التبويب صار تصفيةً محلّية: لا نداء شبكة لكل ضغطة.
  void _pick(int index) => setState(() => _tab = index);

  /// يفتح صفحة الواجب. الشاشة نفسها تنادي `record_view` عند بنائها، فمجرّد
  /// وصول الأسرة إليها يُسجَّل — وعليه يقوم تمييز المعلّم بين «لم يطّلع»
  /// و«اطّلع ولم يُسلّم».
  Future<void> _openDetail(AssignmentRow assignment) async {
    final role = context.read<AppState>().role;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AssignmentDetailScreen(
          assignment: assignment,
          onSubmit: role == Role.student
              ? () {
                  Navigator.of(context).pop();
                  _openSubmitSheet(assignment);
                }
              : null,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _openSubmitSheet(AssignmentRow assignment) async {
    final submitted = await showAppSheet<bool>(
      context,
      child: _SubmitSheet(assignment: assignment),
    );
    if (submitted == true && mounted) {
      setState(() {
        _tab = 1;
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final tabs = _tabsFor(s);
    final c = context.c;
    final role = context.watch<AppState>().role;
    final staff = isStaff(role);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _pick(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primarySoft : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: i == _tab ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == _tab ? c.primary : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          child: FutureBuilder<List<AssignmentRow>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(height: 13),
                  itemBuilder: (_, _) =>
                      const Skeleton(height: 150, radius: 19),
                );
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return ErrorView(
                  error: error,
                  title: s.cannotLoadAssignments,
                  onRetry: () => setState(() {
                    _future = _load();
                  }),
                );
              }

              final all = snapshot.data ?? const <AssignmentRow>[];
              final items = all.where((a) => _inTab(a, staff)).toList();
              if (items.isEmpty) {
                return EmptyState(
                  icon: Icons.assignment_turned_in_rounded,
                  title: switch (_tab) {
                    0 => staff ? s.noSubmissionsToGrade : s.noDueAssignments,
                    1 => staff ? s.noOpenAssignments : s.noSubmittedYet,
                    _ => staff ? s.noClosedAssignments : s.noGradedAssignments,
                  },
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 13),
                itemBuilder: (context, i) => _AssignmentCard(
                  assignment: items[i],
                  staff: staff,
                  onSubmit: () => _openSubmitSheet(items[i]),
                  // فتح الواجب يسجَّل على الخادم داخل الشاشة نفسها.
                  onOpen: staff ? null : () => _openDetail(items[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.staff,
    required this.onSubmit,
    this.onOpen,
  });

  final AssignmentRow assignment;
  final bool staff;
  final VoidCallback onSubmit;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final status = _status(context);
    final (bg, fg) = c.tone(status.tone);

    // A teacher's card shows how much of the class has handed in; a student's
    // shows a submit action.
    final total = assignment.total ?? 0;
    final showProgress = staff && total > 0;
    final progress = showProgress ? assignment.submitted / total : 0.0;

    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(15),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      assignment.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        assignment.subject,
                        if (assignment.due.isNotEmpty) s.dueOn(assignment.due),
                      ].where((v) => v.isNotEmpty).join(' · ').bidi,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Pill(status.label, tone: status.tone),
            ],
          ),
          if (stripHtml(assignment.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              stripHtml(assignment.description ?? '').trim(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, height: 1.7, color: c.muted),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (!staff && !assignment.hasSubmitted)
                GestureDetector(
                  onTap: onSubmit,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.photo_camera_rounded, size: 18, color: fg),
                        const SizedBox(width: 7),
                        Text(
                          s.submitAssignment,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!staff && assignment.score != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Num(
                    '${assignment.score!.round()}'
                    '${assignment.max != null ? '/${assignment.max!.round()}' : ''}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ),
              if (showProgress) ...[
                Expanded(
                  child: Meter(value: progress, color: c.success, height: 7),
                ),
                const SizedBox(width: 8),
                Num(
                  '${assignment.submitted}/$total',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.muted,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  ({String label, Tone tone}) _status(BuildContext context) {
    final s = Strings.of(context);
    if (staff) {
      final total = assignment.total ?? 0;
      if (total > 0 && assignment.submitted >= total) {
        return (label: s.complete, tone: Tone.success);
      }
      return (label: s.needsGrading, tone: Tone.warm);
    }
    // حالة الطالب تأتي من تسليمه هو، لا من عدّاد الشعبة، ولا من علامة قد
    // تكون صفراً لأن Frappe يخزّن الـFloat صفراً لا NULL.
    final mine = assignment.mine;
    if (mine == null) {
      return (label: s.notSubmitted, tone: Tone.danger);
    }
    final label = serverLabel(
      context,
      submissionStatusLabels,
      mine.statusRaw,
      mine.serverLabel,
    );
    final tone = switch (mine.statusRaw) {
      'Graded' || 'Returned' => Tone.success,
      'Submitted' => Tone.info,
      'Late' => Tone.warm,
      _ => Tone.danger,
    };
    return (label: label.isEmpty ? s.notSubmitted : label, tone: tone);
  }
}

/// The submit sheet: a written answer, photos from the camera and files from
/// the device — all three of which `assignments.submit_assignment` accepts,
/// with attachments uploaded first via `assignments.upload_file`.
class _SubmitSheet extends StatefulWidget {
  const _SubmitSheet({required this.assignment});

  final AssignmentRow assignment;

  @override
  State<_SubmitSheet> createState() => _SubmitSheetState();
}

class _SubmitSheetState extends State<_SubmitSheet> {
  final _controller = TextEditingController();
  final _picker = ImagePicker();

  /// Uploaded attachments: the stored file URL and the name to show.
  final List<({String url, String name})> _files = [];

  bool _sending = false;
  bool _uploading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _upload(String path, String name) async {
    final s = Strings.of(context);
    setState(() => _uploading = true);
    try {
      final url = await context.read<Api>().uploadFile(path);
      if (!mounted) return;
      if (url.isEmpty) {
        showAppToast(context, s.uploadFailed);
      } else {
        setState(() => _files.add((url: url, name: name)));
        showAppToast(context, s.uploadedFile(name));
      }
    } on ApiError catch (error) {
      if (mounted) showAppToast(context, error.displayIn(context.isArabic));
    } catch (_) {
      if (mounted) showAppToast(context, s.uploadFailed);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickCamera() async {
    final s = Strings.of(context);
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (shot != null) await _upload(shot.path, shot.name);
    } catch (_) {
      if (mounted) showAppToast(context, s.cannotOpenCamera);
    }
  }

  /// Pictures from the gallery — a photographed worksheet is what students
  /// actually attach. A general document picker needs `file_picker`, whose
  /// current release still uses the legacy Kotlin Gradle Plugin and will not
  /// build against this Flutter; revisit once upstream migrates.
  Future<void> _pickFile() async {
    final s = Strings.of(context);
    try {
      final picked = await _picker.pickMultiImage(imageQuality: 85);
      for (final image in picked) {
        await _upload(image.path, image.name);
      }
    } catch (_) {
      if (mounted) showAppToast(context, s.cannotPickFile);
    }
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    if (_sending) return;
    final text = _controller.text.trim();
    // Either an answer or an attachment is enough; both is better.
    if (text.isEmpty && _files.isEmpty) {
      showAppToast(context, s.writeOrAttach);
      return;
    }
    setState(() => _sending = true);
    try {
      await context.read<Api>().submitAssignment(
        assignment: widget.assignment.id,
        content: text.isEmpty ? null : text,
        files: _files.isEmpty ? null : _files.map((f) => f.url).toList(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.submissionSent);
    } on ApiError catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        showAppToast(context, error.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(title: s.submitAssignment),
        const SizedBox(height: 6),
        Text(
          widget.assignment.title,
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
        const SizedBox(height: 15),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: TextField(
            controller: _controller,
            maxLines: 6,
            minLines: 4,
            style: TextStyle(fontSize: 13.5, height: 1.7, color: c.fg),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: s.writeAnswer,
              hintStyle: TextStyle(fontSize: 13.5, color: c.muted),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _AttachTile(
                icon: Icons.photo_camera_rounded,
                label: s.camera,
                onTap: _uploading ? null : _pickCamera,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AttachTile(
                icon: Icons.photo_library_rounded,
                label: s.fromGallery,
                onTap: _uploading ? null : _pickFile,
              ),
            ),
          ],
        ),
        if (_uploading) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                s.uploading,
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
            ],
          ),
        ],
        for (final file in _files) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(Icons.description_rounded, size: 21, color: c.success),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    file.name,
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
                  onTap: () => setState(() => _files.remove(file)),
                  child: Icon(Icons.close_rounded, size: 18, color: c.muted),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 15),
        PrimaryButton(
          label: s.sendSubmission,
          loading: _sending,
          onPressed: _send,
        ),
      ],
    );
  }
}

class _AttachTile extends StatelessWidget {
  const _AttachTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 27, color: c.primary),
            const SizedBox(height: 9),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
