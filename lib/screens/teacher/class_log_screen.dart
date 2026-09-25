import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show Role, stripHtml;
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/attach_picker.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/server_file.dart';
import '../../widgets/teacher_kit.dart';
import '../exams_screen.dart' show examDay;

/// دفتر الحصص للطاقم: حصص اليوم أولاً، وأيّها وُثّق، ثم السجلات.
///
/// نقطة الدخول هي اليوم لا النموذج — معلّم أنهى الحصة الثالثة يرى الحصة
/// الثالثة فيضغطها، لا نموذجاً فارغاً يسأله أيّ حصة يقصد (كما في الويب).
class TeacherClassLogScreen extends StatefulWidget {
  const TeacherClassLogScreen({super.key});

  @override
  State<TeacherClassLogScreen> createState() => _TeacherClassLogScreenState();
}

class _Data {
  const _Data(this.classes, this.slots, this.logs);
  final List<Map<String, dynamic>> classes;
  final Map<String, dynamic> slots;
  final List<Map<String, dynamic>> logs;
}

class _TeacherClassLogScreenState extends State<TeacherClassLogScreen> {
  String? _group;
  DateTime _day = DateTime.now();
  late Future<_Data> _future = _load();

  Future<_Data> _load() async {
    final api = context.read<Api>();
    final classes = api.teacherClasses();
    final slots = api.daySlots(studentGroup: _group, date: isoDate(_day));
    final logs = api.staffClassLogs(studentGroup: _group);
    return _Data(await classes, await slots, await logs);
  }

  void _reload() => setState(() {
    _future = _load();
  });

  void _shiftDay(int days) {
    _day = _day.add(Duration(days: days));
    _reload();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (d == null || !mounted) return;
    _day = d;
    _reload();
  }

  /// هل كتب المستخدم هذا السجل؟ المعلّم لا يعدّل إلا ما كتبه (الخادم يرفض).
  bool _mine(Map<String, dynamic> log) {
    final app = context.read<AppState>();
    if (app.role != Role.teacher) return true;
    final me = app.session?.user ?? '';
    final by = log.str('created_by');
    return by.isEmpty || by == me || by == app.session?.email;
  }

  Future<void> _open({
    Map<String, dynamic>? log,
    Map<String, dynamic>? slot,
  }) async {
    final saved = await pushPage<bool>(
      context,
      ClassLogFormScreen(
        log: log,
        slot: slot?.strOr('slot'),
        studentGroup: slot?.strOr('student_group') ?? _group,
        course: slot?.strOr('course'),
        date: isoDate(_day),
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _openSlot(_Data d, Map<String, dynamic> slot) async {
    final id = slot.strOr('log');
    if (id == null) return _open(slot: slot);
    // موثّقة: تُفتح للتعديل لا لسجل ثانٍ للحصة نفسها.
    final api = context.read<Api>();
    final known = d.logs.where((l) => l.str('id') == id).firstOrNull;
    final log = known ?? await runAction(context, () => api.staffClassLog(id));
    if (log == null || !mounted) return;
    if (!_mine(log)) {
      showAppToast(
        context,
        L(
          'هذه الحصة وثّقها غيرك.',
          'Someone else recorded this lesson.',
        ).of(context),
      );
      return;
    }
    await _open(log: log);
  }

  Future<void> _delete(Map<String, dynamic> log) async {
    final ok = await confirmAction(
      context,
      title: L('حذف سجل الحصة؟', 'Delete this lesson record?').of(context),
      body:
          '${log.str('date')} — ${log.str('topic', L('بلا موضوع', 'No topic').of(context))}',
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(context, () async {
      await api.deleteClassLog(log.str('id'));
      return true;
    }, success: L('تم حذف السجل.', 'Record deleted.').of(context));
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future.then((_) {}, onError: (_) {});
      },
      child: FutureBuilder<_Data>(
        future: _future,
        builder: (context, snap) {
          const pad = EdgeInsets.fromLTRB(18, 0, 18, 24);
          final header = <Widget>[
            const ReadOnlyPeriodBanner(),
            PrimaryButton(
              label: L('تسجيل حصة', 'Record a lesson').of(context),
              icon: Icons.edit_note_rounded,
              onPressed: writable ? () => _open() : null,
            ),
            const SizedBox(height: 12),
            _DayBar(
              day: _day,
              onPrev: () => _shiftDay(-1),
              onNext: () => _shiftDay(1),
              onPick: _pickDay,
            ),
          ];
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: pad,
              children: [
                ...header,
                const SizedBox(height: 12),
                const Skeleton(height: 150, radius: 18),
                const SizedBox(height: 12),
                const Skeleton(height: 110, radius: 18),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              padding: pad,
              children: [
                ...header,
                ErrorView(
                  error: snap.error,
                  title: L(
                    'تعذّر تحميل دفتر الحصص',
                    'Could not load the lesson log',
                  ).of(context),
                  onRetry: _reload,
                ),
              ],
            );
          }
          final d = snap.data!;
          final slots = d.slots.objs('slots');
          final logged = slots.where((s) => s.flag('logged')).length;
          return ListView(
            padding: pad,
            children: [
              ...header,
              if (d.classes.length > 1) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text(L('كل الشُعب', 'All sections').of(context)),
                        selected: _group == null,
                        onSelected: (_) {
                          _group = null;
                          _reload();
                        },
                      ),
                      for (final g in d.classes) ...[
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: Text(
                            g.str('student_group_name', g.str('name')),
                          ),
                          selected: _group == g.str('name'),
                          onSelected: (_) {
                            _group = g.str('name');
                            _reload();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              SectionLabel(
                L('حصص اليوم', 'Lessons that day').of(context),
                trailing: slots.isEmpty
                    ? null
                    : Pill(
                        L(
                          '$logged من ${slots.length} موثّقة',
                          '$logged of ${slots.length} recorded',
                        ).of(context),
                        tone: logged == slots.length ? Tone.success : Tone.warm,
                      ),
              ),
              if (slots.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    L(
                      'لا حصص في هذا اليوم.',
                      'No lessons on this day.',
                    ).of(context),
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ),
              for (final s in slots)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SlotTile(
                    slot: s,
                    onTap: writable ? () => _openSlot(d, s) : null,
                  ),
                ),
              SectionLabel(
                L('السجلات', 'Records').of(context),
                trailing: Pill('${d.logs.length}', tone: Tone.muted),
              ),
              if (d.logs.isEmpty)
                EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: L('لا توجد سجلات', 'No records yet').of(context),
                  subtitle: L(
                    'سجّل ما جرى في الحصة ليصل إلى الطلاب وأولياء الأمور.',
                    'Record what happened so pupils and families see it.',
                  ).of(context),
                ),
              for (final log in d.logs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _LogCard(
                    log: log,
                    onEdit: writable && _mine(log)
                        ? () => _open(log: log)
                        : null,
                    onDelete: writable && _mine(log)
                        ? () => _delete(log)
                        : null,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final DateTime day;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: L('اليوم السابق', 'Previous day').of(context),
            onPressed: onPrev,
            icon: Icon(
              rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
              color: c.muted,
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onPick,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.event_rounded, size: 17, color: c.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        examDay(context, isoDate(day)),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: L('اليوم التالي', 'Next day').of(context),
            onPressed: onNext,
            icon: Icon(
              rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              color: c.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot, this.onTap});

  final Map<String, dynamic> slot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = slot.flag('logged');
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      borderColor: done ? c.success.withValues(alpha: .4) : null,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: done ? c.tone(Tone.success).$1 : c.bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.edit_note_rounded,
              size: 20,
              color: done ? c.success : c.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.str('course', L('حصة', 'Lesson').of(context)),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                Text(
                  '${slot.str('group_name', slot.str('student_group'))} · '
                  '‎${slot.str('from_time')}–${slot.str('to_time')}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          if (done)
            Pill(L('موثّقة', 'Recorded').of(context), tone: Tone.success)
          else if (onTap != null)
            Pill(L('وثّقها', 'Record').of(context), tone: Tone.primary),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log, this.onEdit, this.onDelete});

  final Map<String, dynamic> log;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = stripHtml(log.str('what_was_done'));
    final homework = stripHtml(log.str('homework'));
    final notes = log.str('notes').trim();
    final files = log.objs('attachments');
    final meta = [
      log.str('date'),
      if (log.str('from_time').isNotEmpty)
        '‎${log.str('from_time')}–${log.str('to_time')}',
      log.str('group_name', log.str('student_group')),
    ].where((v) => v.isNotEmpty).join(' · ');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      log.str('topic', L('حصة', 'Lesson').of(context)),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (log.str('course').isNotEmpty)
                          Pill(log.str('course'), tone: Tone.primary),
                        if (!log.flag('is_published'))
                          Pill(
                            L('غير منشور', 'Not published').of(context),
                            tone: Tone.warm,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      meta,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: L('تعديل', 'Edit').of(context),
                  onPressed: onEdit,
                  icon: Icon(Icons.edit_rounded, size: 19, color: c.muted),
                ),
              if (onDelete != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: L('حذف', 'Delete').of(context),
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: c.danger,
                  ),
                ),
            ],
          ),
          if (done.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              done,
              style: TextStyle(fontSize: 13, height: 1.6, color: c.fg),
            ),
          ],
          if (homework.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Boxed(
              label: L('الواجب المطلوب', 'Homework set').of(context),
              body: homework,
              tone: Tone.warm,
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Boxed(
              label: L(
                'ملاحظات داخلية (لا تظهر للأهالي)',
                'Internal notes (families do not see these)',
              ).of(context),
              body: notes,
              tone: Tone.muted,
            ),
          ],
          if (files.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in files)
                  ActionChip(
                    avatar: Icon(
                      Icons.attach_file_rounded,
                      size: 16,
                      color: c.primary,
                    ),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        f.str('file_name', f.str('file_url').split('/').last),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    onPressed: () => openServerFile(
                      context,
                      f.strOr('file_url'),
                      name: f.strOr('file_name'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Boxed extends StatelessWidget {
  const _Boxed({required this.label, required this.body, required this.tone});

  final String label;
  final String body;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: TextStyle(fontSize: 12.5, height: 1.6, color: c.fg),
          ),
        ],
      ),
    );
  }
}

/// توثيق حصة أو تعديل توثيقها.
///
/// قصير عن قصد: ما شُرح، ما طُلب، وما يُرفق. معلّم يكتب هذا في آخر الحصة
/// لديه دقيقة، والنموذج الذي يطلب أكثر يُملأ أسبوعاً ثم يُهجر.
class ClassLogFormScreen extends StatefulWidget {
  const ClassLogFormScreen({
    super.key,
    this.log,
    this.slot,
    this.studentGroup,
    this.course,
    this.date,
  });

  /// السجل المعدَّل كما جاء من الخادم، أو `null` لتوثيق جديد.
  final Map<String, dynamic>? log;

  /// حصة الجدول (`MS Timetable Slot`) إن فُتح من حصص اليوم.
  final String? slot;
  final String? studentGroup;
  final String? course;
  final String? date;

  @override
  State<ClassLogFormScreen> createState() => _ClassLogFormScreenState();
}

class _ClassLogFormScreenState extends State<ClassLogFormScreen> {
  late final _log = widget.log;
  late String? _group = _log?.strOr('student_group') ?? widget.studentGroup;
  late String? _course = _log?.strOr('course') ?? widget.course;
  late String _date = _todayOrEarlier(_log?.strOr('date') ?? widget.date);
  late final _topic = TextEditingController(text: _log?.str('topic') ?? '');
  late final _doneText = stripHtml(_log?.str('what_was_done') ?? '');
  late final _homeworkText = stripHtml(_log?.str('homework') ?? '');
  late final _done = TextEditingController(text: _doneText);
  late final _homework = TextEditingController(text: _homeworkText);
  late final _notes = TextEditingController(text: _log?.str('notes') ?? '');
  late bool _published = _log == null || _log.flag('is_published');
  late final List<UploadedFile> _files = [
    for (final f in _log?.objs('attachments') ?? const <Map<String, dynamic>>[])
      UploadedFile.fromJson(f),
  ];

  List<Map<String, dynamic>> _classes = const [];
  final Map<String, List<String>> _subjects = {};
  bool _loading = true;
  bool _uploading = false;
  bool _saving = false;

  /// سجلّ حصة لم تحدث بعد يرفضه الخادم — فالتاريخ لا يتجاوز اليوم.
  static String _todayOrEarlier(String? iso) {
    final today = isoDate(DateTime.now());
    if (iso == null || iso.compareTo(today) > 0) return today;
    return iso;
  }

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  @override
  void dispose() {
    _topic.dispose();
    _done.dispose();
    _homework.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    final api = context.read<Api>();
    try {
      final rows = await api.teacherClasses();
      for (final r in rows) {
        final taught = r.strs('taught_subjects');
        if (taught.isNotEmpty) _subjects[r.str('name')] = taught;
      }
      if (!mounted) return;
      setState(() {
        _classes = rows;
        _loading = false;
        if (_group == null && rows.length == 1) _group = rows.first.str('name');
      });
      await _loadSubjects();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSubjects() async {
    final g = _group;
    if (g == null || _subjects.containsKey(g)) {
      _defaultCourse();
      return;
    }
    try {
      final rows = await context.read<Api>().subjectsOf(g);
      _subjects[g] = [for (final r in rows) r.str('id', r.str('name'))];
    } catch (_) {
      _subjects[g] = const [];
    }
    if (mounted) setState(_defaultCourse);
  }

  void _defaultCourse() {
    final list = _subjects[_group] ?? const <String>[];
    if (_course == null && list.length == 1) _course = list.first;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    setState(() => _date = isoDate(d));
  }

  Future<void> _attach() async {
    final api = context.read<Api>();
    final picked = await pickAttachments(context);
    if (picked.isEmpty || !mounted) return;
    if (_files.length + picked.length > 10) {
      showAppToast(
        context,
        L('الحد الأقصى 10 ملفات.', 'At most 10 files.').of(context),
      );
      return;
    }
    setState(() => _uploading = true);
    final done = await uploadPicked(context, picked, api.uploadClassLogFile);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _files.addAll(done);
    });
  }

  /// النص كما كُتب إلى HTML — إلا إن لم يُلمس فيُعاد الأصل كما كتبه الويب.
  String _html(TextEditingController ctl, String original, String key) {
    if (_log != null && ctl.text.trim() == original.trim()) {
      return _log.str(key);
    }
    return ctl.text.trim().isEmpty ? '' : textToHtml(ctl.text);
  }

  Future<void> _save() async {
    if (_group == null) {
      showAppToast(
        context,
        L(
          'الشعبة والتاريخ مطلوبان.',
          'Section and date are required.',
        ).of(context),
      );
      return;
    }
    final payload = <String, dynamic>{
      if (_log != null) 'log': _log.str('id'),
      if (_log == null && widget.slot != null) 'timetable_slot': widget.slot,
      'student_group': _group,
      'course': _course ?? '',
      'date': _date,
      'topic': _topic.text.trim(),
      'what_was_done': _html(_done, _doneText, 'what_was_done'),
      'homework': _html(_homework, _homeworkText, 'homework'),
      'notes': _notes.text.trim(),
      'is_published': _published ? 1 : 0,
      'attachments': [for (final f in _files) f.toJson()],
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveClassLog(payload),
      success: L('تم حفظ سجل الحصة.', 'Lesson record saved.').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final subjects = _subjects[_group] ?? const <String>[];
    return TeacherPage(
      title: _log == null
          ? L('توثيق ما جرى في الحصة', 'Record a lesson').of(context)
          : L('تعديل سجل الحصة', 'Edit lesson record').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: (_saving || _uploading) ? null : _save,
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                FieldLabel(L('الشعبة', 'Section').of(context), required: true),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final g in _classes)
                      ChoiceChip(
                        label: Text(g.str('student_group_name', g.str('name'))),
                        selected: _group == g.str('name'),
                        onSelected: (_) {
                          setState(() {
                            _group = g.str('name');
                            if (!(_subjects[_group]?.contains(_course) ??
                                true)) {
                              _course = null;
                            }
                          });
                          _loadSubjects();
                        },
                      ),
                  ],
                ),
                FieldLabel(L('المادة', 'Subject').of(context)),
                if (_group != null && subjects.isEmpty && _course == null)
                  Text(
                    L(
                      'اختر الشعبة أولاً.',
                      'Pick the section first.',
                    ).of(context),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in {...subjects, ?_course})
                      ChoiceChip(
                        label: Text(s),
                        selected: _course == s,
                        onSelected: (_) => setState(() => _course = s),
                      ),
                  ],
                ),
                FieldLabel(L('التاريخ', 'Date').of(context), required: true),
                PickerBox(
                  icon: Icons.event_rounded,
                  text: examDay(context, _date),
                  onTap: _pickDate,
                ),
                FieldLabel(L('موضوع الحصة', 'Topic').of(context)),
                AppTextField(
                  controller: _topic,
                  hint: L(
                    'مثال: جمع الكسور المتشابهة',
                    'e.g. Adding like fractions',
                  ).of(context),
                ),
                FieldLabel(L('ما تم إنجازه', 'What was done').of(context)),
                AppTextField(
                  controller: _done,
                  lines: 4,
                  hint: L(
                    'شرحنا… حللنا التمارين… ناقشنا…',
                    'We explained… solved… discussed…',
                  ).of(context),
                ),
                FieldLabel(L('الواجب المطلوب', 'Homework set').of(context)),
                AppTextField(
                  controller: _homework,
                  lines: 3,
                  hint: L(
                    'التمارين ٦-١٠ صفحة ٤٢',
                    'Exercises 6–10, page 42',
                  ).of(context),
                ),
                FieldLabel(
                  L(
                    'ملاحظات داخلية (لا تظهر للأهالي)',
                    'Internal notes (families do not see these)',
                  ).of(context),
                ),
                AppTextField(controller: _notes, lines: 2),
                SectionLabel(
                  '${L('المرفقات', 'Attachments').of(context)} (${_files.length})',
                  trailing: TextButton.icon(
                    onPressed: _uploading ? null : _attach,
                    icon: _uploading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(L('إرفاق', 'Attach').of(context)),
                  ),
                ),
                AttachmentChips(
                  files: _files,
                  onRemove: (f) => setState(() => _files.remove(f)),
                ),
                const SizedBox(height: 8),
                SwitchRow(
                  title: L(
                    'ظاهر للطلاب وأولياء الأمور',
                    'Visible to pupils and families',
                  ).of(context),
                  subtitle: L(
                    'الطالب الغائب وولي الأمر يعرفان ما جرى دون الاعتماد على ذاكرة أحد.',
                    'An absent pupil and their family know what happened.',
                  ).of(context),
                  value: _published,
                  onChanged: (v) => setState(() => _published = v),
                ),
              ],
            ),
    );
  }
}
