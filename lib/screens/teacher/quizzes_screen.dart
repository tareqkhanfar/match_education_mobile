import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show stripHtml;
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/period_sheet.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// الاختبارات الإلكترونية للمعلّم: ينشئها، ويتابع نتائج شعبه، ويصحّح
/// الإجابات القصيرة التي لا يقرّرها النظام.
class TeacherQuizzesScreen extends StatefulWidget {
  const TeacherQuizzesScreen({super.key});

  @override
  State<TeacherQuizzesScreen> createState() => _TeacherQuizzesScreenState();
}

class _TeacherQuizzesScreenState extends State<TeacherQuizzesScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<Api>().teacherQuizzes();

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          final header = <Widget>[
            const ReadOnlyPeriodBanner(),
            PrimaryButton(
              label: L('اختبار جديد', 'New quiz').of(context),
              icon: Icons.add_rounded,
              onPressed: writable
                  ? () async {
                      final saved = await pushPage<bool>(
                        context,
                        const QuizBuilderScreen(),
                      );
                      if (saved == true && mounted) _reload();
                    }
                  : null,
            ),
            const SizedBox(height: 12),
          ];
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [...header, const Skeleton(height: 110, radius: 18)],
            );
          }
          if (snap.hasError) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                ...header,
                ErrorView(
                  error: snap.error,
                  title: L(
                    'تعذّر تحميل الاختبارات',
                    'Could not load quizzes',
                  ).of(context),
                  onRetry: _reload,
                ),
              ],
            );
          }
          final items = snap.data ?? const [];
          final published = items
              .where((q) => q.str('status') == 'Published')
              .length;
          final attempts = items.fold<int>(
            0,
            (n, q) => n + q.integer('submissions'),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              ...header,
              StatRow(
                tiles: [
                  StatTile(
                    value: '${items.length}',
                    label: L('الاختبارات', 'Quizzes').of(context),
                  ),
                  StatTile(
                    value: '$published',
                    label: L('منشورة', 'Published').of(context),
                    tone: Tone.success,
                  ),
                  StatTile(
                    value: '$attempts',
                    label: L('المحاولات', 'Attempts').of(context),
                    tone: Tone.info,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                EmptyState(
                  icon: Icons.quiz_rounded,
                  title: L('لا اختبارات بعد', 'No quizzes yet').of(context),
                  subtitle: L(
                    'أنشئ اختباراً قصيراً ويُصحَّح تلقائياً عند تسليم الطلاب.',
                    'Create a short quiz; it marks itself when pupils submit.',
                  ).of(context),
                ),
              for (final q in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    onTap: () => pushPage<void>(
                      context,
                      QuizResultsScreen(
                        quizId: q.str('id'),
                        title: q.str('title'),
                      ),
                    ),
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
                                    q.str('title'),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.fg,
                                    ),
                                  ),
                                  Text(
                                    '${q.str('course')} · ${q.str('student_group')}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Pill(
                              q.str('status_label', q.str('status')),
                              tone: q.str('status') == 'Published'
                                  ? Tone.success
                                  : q.str('status') == 'Closed'
                                  ? Tone.muted
                                  : Tone.info,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Pill(
                              '${q.integer('questions')} ${L('سؤال', 'questions').of(context)}',
                              tone: Tone.muted,
                            ),
                            Pill(
                              '${fmtNum(q.dblOr('total_marks'))} ${L('علامة', 'marks').of(context)}',
                              tone: Tone.muted,
                            ),
                            Pill(
                              '${q.integer('time_limit')} ${L('دقيقة', 'min').of(context)}',
                              tone: Tone.muted,
                            ),
                            Pill(
                              '${q.integer('submissions')} ${L('محاولة', 'attempts').of(context)}',
                              tone: Tone.info,
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (writable)
                              TextButton.icon(
                                onPressed: () async {
                                  final saved = await pushPage<bool>(
                                    context,
                                    QuizBuilderScreen(quizId: q.str('id')),
                                  );
                                  if (saved == true && mounted) _reload();
                                },
                                icon: const Icon(Icons.edit_rounded, size: 17),
                                label: Text(L('تعديل', 'Edit').of(context)),
                              ),
                            TextButton.icon(
                              onPressed: () => pushPage<void>(
                                context,
                                QuizResultsScreen(
                                  quizId: q.str('id'),
                                  title: q.str('title'),
                                ),
                              ),
                              icon: const Icon(
                                Icons.insights_rounded,
                                size: 17,
                              ),
                              label: Text(
                                L('النتائج والتحليل', 'Results').of(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

int _qSeq = 0;

class _Q {
  _Q({
    this.text = '',
    this.type = 'Multiple Choice',
    this.marks = '1',
    this.a = '',
    this.b = '',
    this.c = '',
    this.d = '',
    this.correct = 'A',
    this.explanation = '',
  }) : id = ++_qSeq;
  final int id;
  String text;
  String type;
  String marks;
  String a;
  String b;
  String c;
  String d;
  String correct;
  String explanation;
}

const _types = <String, L>{
  'Multiple Choice': L('اختيار من متعدد', 'Multiple choice'),
  'True/False': L('صح أو خطأ', 'True / false'),
  'Short Answer': L('إجابة قصيرة', 'Short answer'),
};

/// بناء اختبار أو تعديله — نفس حقول الويب وصيغته: صح/خطأ خياران «صح»
/// و«خطأ» والإجابة A أو B، والإجابة القصيرة نصّ يُقارن ويُراجع يدوياً.
class QuizBuilderScreen extends StatefulWidget {
  const QuizBuilderScreen({super.key, this.quizId});

  final String? quizId;

  @override
  State<QuizBuilderScreen> createState() => _QuizBuilderScreenState();
}

class _QuizBuilderScreenState extends State<QuizBuilderScreen> {
  late Future<void> _future = _load();
  List<Map<String, dynamic>> _classes = const [];
  final _title = TextEditingController();
  final _minutes = TextEditingController(text: '20');
  final _attempts = TextEditingController(text: '1');
  final _pass = TextEditingController(text: '50');
  final _instructions = TextEditingController();
  String? _group;
  String? _course;
  DateTime? _opens;
  DateTime? _closes;
  String _showAnswers = 'Immediately';
  bool _shuffle = false;
  final List<_Q> _questions = [_Q()];
  bool _saving = false;

  bool get _editing => widget.quizId != null;

  @override
  void dispose() {
    for (final c in [_title, _minutes, _attempts, _pass, _instructions]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = context.read<Api>();
    _classes = await api.teacherClasses();
    if (_editing) {
      final q = await api.quizDetail(widget.quizId!);
      _title.text = q.str('title');
      _group = q.strOr('student_group');
      _course = q.strOr('course');
      _minutes.text = '${q.integer('time_limit', 20)}';
      _attempts.text = '${q.integer('attempts_allowed', 1)}';
      _pass.text = fmtNum(q.dblOr('pass_mark') ?? 50);
      _instructions.text = stripHtml(q.str('instructions'));
      _opens = DateTime.tryParse(q.str('opens_on').replaceFirst(' ', 'T'));
      _closes = DateTime.tryParse(q.str('closes_on').replaceFirst(' ', 'T'));
      _showAnswers = q.str('show_answers_after', 'Immediately');
      _shuffle = q.flag('shuffle');
      _questions
        ..clear()
        ..addAll([
          for (final x in q.objs('questions'))
            _Q(
              text: x.str('question_text'),
              type: _types.containsKey(x.str('question_type'))
                  ? x.str('question_type')
                  : 'Multiple Choice',
              marks: fmtNum(x.dblOr('marks') ?? 1),
              a: x.str('option_a'),
              b: x.str('option_b'),
              c: x.str('option_c'),
              d: x.str('option_d'),
              correct: x.str('correct_answer', 'A'),
              explanation: x.str('explanation'),
            ),
        ]);
      if (_questions.isEmpty) _questions.add(_Q());
    } else {
      final first = _classes.firstOrNull;
      _group = first?.str('name');
      _course = first?.strs('taught_subjects').firstOrNull;
    }
    if (mounted) setState(() {});
  }

  List<String> get _subjects => _classes
      .where((r) => r.str('name') == _group)
      .expand((r) => r.strs('taught_subjects'))
      .toList();

  double get _total =>
      _questions.fold(0, (s, q) => s + (parseNumber(q.marks) ?? 0));

  String _stamp(DateTime d) =>
      '${isoDate(d)} ${isoTime(TimeOfDay.fromDateTime(d))}';

  Future<void> _pickDateTime(bool opens) async {
    final now = DateTime.now();
    final current = opens ? _opens : _closes;
    final d = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? now),
    );
    if (t == null) return;
    setState(() {
      final v = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      if (opens) {
        _opens = v;
      } else {
        _closes = v;
      }
    });
  }

  Future<void> _save(bool publish) async {
    if (_title.text.trim().isEmpty || _course == null || _group == null) {
      showAppToast(
        context,
        L(
          'العنوان والمادة والشعبة مطلوبة',
          'Title, subject and section are required',
        ).of(context),
      );
      return;
    }
    final valid = _questions
        .where((q) => q.text.trim().isNotEmpty && q.correct.trim().isNotEmpty)
        .toList();
    if (valid.isEmpty) {
      showAppToast(
        context,
        L(
          'أضف سؤالاً واحداً على الأقل مع إجابته الصحيحة',
          'Add at least one question with its answer',
        ).of(context),
      );
      return;
    }
    if (_opens != null && _closes != null && !_closes!.isAfter(_opens!)) {
      showAppToast(
        context,
        L(
          'موعد الإغلاق يجب أن يكون بعد موعد الفتح',
          'Closing must come after opening',
        ).of(context),
      );
      return;
    }
    final payload = <String, dynamic>{
      'id': ?widget.quizId,
      'title': _title.text.trim(),
      'course': _course,
      'student_group': _group,
      'time_limit_minutes': int.tryParse(_minutes.text.trim()) ?? 20,
      'attempts_allowed': int.tryParse(_attempts.text.trim()) ?? 1,
      'pass_mark': parseNumber(_pass.text) ?? 50,
      'opens_on': _opens == null ? '' : _stamp(_opens!),
      'closes_on': _closes == null ? '' : _stamp(_closes!),
      'show_answers_after': _showAnswers,
      'shuffle_questions': _shuffle ? 1 : 0,
      'status': publish ? 'Published' : 'Draft',
      'instructions': textToHtml(_instructions.text),
      'questions': [
        for (final q in valid)
          {
            'question_text': q.text.trim(),
            'question_type': q.type,
            'marks': parseNumber(q.marks) ?? 1,
            'option_a': q.type == 'True/False'
                ? 'صح'
                : (q.type == 'Short Answer' ? '' : q.a.trim()),
            'option_b': q.type == 'True/False'
                ? 'خطأ'
                : (q.type == 'Short Answer' ? '' : q.b.trim()),
            'option_c': q.type == 'Multiple Choice' ? q.c.trim() : '',
            'option_d': q.type == 'Multiple Choice' ? q.d.trim() : '',
            'correct_answer': q.correct.trim(),
            'explanation': q.explanation.trim(),
          },
      ],
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveQuiz(payload),
      success: publish
          ? L('تم نشر الاختبار للطلاب', 'Quiz published').of(context)
          : L('تم حفظ الاختبار كمسودة', 'Saved as draft').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: _editing
          ? L('تعديل الاختبار', 'Edit quiz').of(context)
          : L('اختبار جديد', 'New quiz').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : () => _save(false),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(L('حفظ مسودة', 'Save draft').of(context)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: L('نشر للطلاب', 'Publish').of(context),
                icon: Icons.send_rounded,
                loading: _saving,
                onPressed: () => _save(true),
              ),
            ),
          ],
        ),
      ),
      body: FutureBuilder<void>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              FieldLabel(
                L('عنوان الاختبار', 'Title').of(context),
                required: true,
              ),
              AppTextField(controller: _title),
              FieldLabel(L('الشعبة', 'Section').of(context), required: true),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in _classes)
                    ChoiceChip(
                      label: Text(r.str('student_group_name', r.str('name'))),
                      selected: _group == r.str('name'),
                      onSelected: (_) => setState(() {
                        _group = r.str('name');
                        if (!_subjects.contains(_course)) {
                          _course = _subjects.firstOrNull;
                        }
                      }),
                    ),
                ],
              ),
              FieldLabel(L('المادة', 'Subject').of(context), required: true),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in _subjects)
                    ChoiceChip(
                      label: Text(s),
                      selected: _course == s,
                      onSelected: (_) => setState(() => _course = s),
                    ),
                ],
              ),
              Row(
                children: [
                  for (final (label, ctl) in [
                    (L('المدة (دقيقة)', 'Minutes'), _minutes),
                    (L('المحاولات', 'Attempts'), _attempts),
                    (L('علامة النجاح ٪', 'Pass %'), _pass),
                  ]) ...[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FieldLabel(label.of(context)),
                          AppTextField(
                            controller: ctl,
                            number: true,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    if (label.ar != 'علامة النجاح ٪') const SizedBox(width: 8),
                  ],
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(L('يُفتح في', 'Opens').of(context)),
                        PickerBox(
                          icon: Icons.lock_open_rounded,
                          text: _opens == null
                              ? L('فوراً', 'Now').of(context)
                              : _stamp(_opens!).substring(0, 16),
                          placeholder: _opens == null,
                          onTap: () => _pickDateTime(true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(L('يُغلق في', 'Closes').of(context)),
                        PickerBox(
                          icon: Icons.lock_clock_rounded,
                          text: _closes == null
                              ? L('بلا موعد', 'No deadline').of(context)
                              : _stamp(_closes!).substring(0, 16),
                          placeholder: _closes == null,
                          onTap: () => _pickDateTime(false),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              FieldLabel(
                L('إظهار الإجابات الصحيحة', 'Show correct answers').of(context),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final (k, l) in [
                    ('Immediately', L('فور التسليم', 'On submit')),
                    ('After Close', L('بعد الإغلاق', 'After closing')),
                    ('Never', L('أبداً', 'Never')),
                  ])
                    ChoiceChip(
                      label: Text(l.of(context)),
                      selected: _showAnswers == k,
                      onSelected: (_) => setState(() => _showAnswers = k),
                    ),
                ],
              ),
              SwitchRow(
                title: L('خلط ترتيب الأسئلة', 'Shuffle questions').of(context),
                value: _shuffle,
                onChanged: (v) => setState(() => _shuffle = v),
              ),
              FieldLabel(
                L('تعليمات (اختياري)', 'Instructions (optional)').of(context),
              ),
              AppTextField(controller: _instructions, lines: 3),
              SectionLabel(
                '${L('الأسئلة', 'Questions').of(context)} (${_questions.length})',
                trailing: Pill(
                  '${L('المجموع', 'Total').of(context)} ${fmtNum(_total)}',
                  tone: Tone.info,
                ),
              ),
              for (final (i, q) in _questions.indexed) _question(i, q),
              OutlinedButton.icon(
                onPressed: () => setState(() => _questions.add(_Q())),
                icon: Icon(Icons.add_rounded, color: c.primary),
                label: Text(L('إضافة سؤال', 'Add question').of(context)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _question(int i, _Q q) {
    final c = context.c;
    final keys = q.type == 'True/False'
        ? const ['A', 'B']
        : const ['A', 'B', 'C', 'D'];
    return Padding(
      key: ValueKey('q-${q.id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        radius: 16,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '${i + 1}.',
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final t in _types.entries)
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            t.value.of(context),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: q.type == t.key,
                          onSelected: (_) => setState(() {
                            q.type = t.key;
                            q.correct = t.key == 'Short Answer' ? '' : 'A';
                          }),
                        ),
                    ],
                  ),
                ),
                if (_questions.length > 1)
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                    onPressed: () => setState(() => _questions.remove(q)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            AppTextField(
              initialValue: q.text,
              lines: 2,
              hint: L('نص السؤال', 'Question').of(context),
              onChanged: (v) => q.text = v,
            ),
            const SizedBox(height: 8),
            if (q.type == 'Short Answer')
              AppTextField(
                initialValue: q.correct,
                hint: L(
                  'الإجابة الصحيحة (تُقارن تلقائياً، ويمكن مراجعتها)',
                  'Correct answer (checked automatically, reviewable)',
                ).of(context),
                onChanged: (v) => setState(() => q.correct = v),
              )
            else
              for (final k in keys)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: L(
                          'الإجابة الصحيحة',
                          'Correct answer',
                        ).of(context),
                        icon: Icon(
                          q.correct == k
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_off_rounded,
                          color: q.correct == k ? c.success : c.muted,
                        ),
                        onPressed: () => setState(() => q.correct = k),
                      ),
                      Expanded(
                        child: q.type == 'True/False'
                            ? Text(
                                k == 'A'
                                    ? L('صح', 'True').of(context)
                                    : L('خطأ', 'False').of(context),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.fg,
                                ),
                              )
                            : AppTextField(
                                initialValue: switch (k) {
                                  'A' => q.a,
                                  'B' => q.b,
                                  'C' => q.c,
                                  _ => q.d,
                                },
                                dense: true,
                                hint: '${L('الخيار', 'Option').of(context)} $k',
                                onChanged: (v) => switch (k) {
                                  'A' => q.a = v,
                                  'B' => q.b = v,
                                  'C' => q.c = v,
                                  _ => q.d = v,
                                },
                              ),
                      ),
                    ],
                  ),
                ),
            Row(
              children: [
                SizedBox(
                  width: 110,
                  child: AppTextField(
                    initialValue: q.marks,
                    number: true,
                    dense: true,
                    textAlign: TextAlign.center,
                    suffix: L('علامة', 'marks').of(context),
                    onChanged: (v) => setState(() => q.marks = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTextField(
                    initialValue: q.explanation,
                    dense: true,
                    hint: L(
                      'شرح الإجابة (اختياري)',
                      'Explanation (optional)',
                    ).of(context),
                    onChanged: (v) => q.explanation = v,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// نتائج الاختبار: ملخص الشعبة، نسبة الإجابة الصحيحة لكل سؤال، والمحاولات
/// — ومنها مراجعة الإجابات القصيرة وتعديل علاماتها.
class QuizResultsScreen extends StatefulWidget {
  const QuizResultsScreen({
    super.key,
    required this.quizId,
    required this.title,
  });

  final String quizId;
  final String title;

  @override
  State<QuizResultsScreen> createState() => _QuizResultsScreenState();
}

class _QuizResultsScreenState extends State<QuizResultsScreen> {
  late Future<Map<String, dynamic>> _future = context.read<Api>().quizResults(
    widget.quizId,
  );

  void _reload() => setState(() {
    _future = context.read<Api>().quizResults(widget.quizId);
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.title,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L(
                'تعذّر تحميل النتائج',
                'Could not load results',
              ).of(context),
              onRetry: _reload,
            );
          }
          final data = snap.data ?? const {};
          final summary = data.obj('summary');
          final attempts = data.objs('attempts');
          final notSat = data.objs('not_sat');
          final questions = data.objs('questions');
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill(
                    '${L('قدّموا', 'Sat').of(context)} ${summary.integer('sat')}/${summary.integer('roster')}',
                    tone: Tone.info,
                  ),
                  if (summary.dblOr('average') != null)
                    Pill(
                      '${L('المعدل', 'Average').of(context)} ${fmtNum(summary.dblOr('average'))}%',
                      tone: Tone.primary,
                    ),
                  Pill(
                    '${L('نجح', 'Passed').of(context)} ${summary.integer('passed')}',
                    tone: Tone.success,
                  ),
                  if (summary.integer('needs_review') > 0)
                    Pill(
                      '${L('بانتظار التصحيح', 'To review').of(context)} ${summary.integer('needs_review')}',
                      tone: Tone.warm,
                    ),
                ],
              ),
              if (questions.isNotEmpty) ...[
                SectionLabel(
                  L(
                    'نسبة الإجابة الصحيحة لكل سؤال',
                    'Correct answers per question',
                  ).of(context),
                ),
                for (final q in questions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      radius: 14,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${q.integer('idx')}. ${q.str('text')}',
                            style: TextStyle(fontSize: 12.5, color: c.fg),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Meter(
                                  value: q.dbl('percent') / 100,
                                  color: q.dbl('percent') >= 70
                                      ? c.success
                                      : q.dbl('percent') >= 40
                                      ? c.warm
                                      : c.danger,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Num(
                                '${fmtNum(q.dblOr('percent'))}%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              SectionLabel(L('المحاولات', 'Attempts').of(context)),
              if (attempts.isEmpty)
                EmptyState(
                  icon: Icons.hourglass_empty_rounded,
                  title: L(
                    'لم يقدّم أحد بعد',
                    'Nobody has sat it yet',
                  ).of(context),
                ),
              for (final a in attempts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    radius: 14,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    onTap: () async {
                      final changed = await pushPage<bool>(
                        context,
                        _AttemptScreen(attemptId: a.str('id')),
                      );
                      if (changed == true && mounted) _reload();
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.str('student_name'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 5,
                                children: [
                                  Pill(
                                    a.str('status_label'),
                                    tone: a.flag('needs_review')
                                        ? Tone.warm
                                        : Tone.success,
                                  ),
                                  if (a.flag('needs_review'))
                                    Pill(
                                      L(
                                        'يحتاج تصحيح',
                                        'Needs review',
                                      ).of(context),
                                      tone: Tone.warm,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Num(
                              '${fmtNum(a.dblOr('score'))}/${fmtNum(a.dblOr('total'))}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            Num(
                              '${fmtNum(a.dblOr('percentage'))}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: a.flag('passed') ? c.success : c.danger,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (notSat.isNotEmpty) ...[
                SectionLabel(
                  '${L('لم يقدّموا', 'Did not sit').of(context)} (${notSat.length})',
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in notSat)
                      Pill(
                        n.str('student_name', n.str('name')),
                        tone: Tone.muted,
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

/// إجابات محاولة، مع تعديل علامة الأسئلة التي يراجعها المعلّم.
class _AttemptScreen extends StatefulWidget {
  const _AttemptScreen({required this.attemptId});

  final String attemptId;

  @override
  State<_AttemptScreen> createState() => _AttemptScreenState();
}

class _AttemptScreenState extends State<_AttemptScreen> {
  late final Future<Map<String, dynamic>> _future = _load();

  /// المحاولة، ومعها خيارات كل سؤال لتُعرض الإجابة بنصّها لا بحرفها.
  Future<Map<String, dynamic>> _load() async {
    final api = context.read<Api>();
    final attempt = await api.quizAttempt(widget.attemptId);
    try {
      final quiz = await api.quizDetail(attempt.str('quiz'));
      attempt['_questions'] = quiz.objs('questions');
    } catch (_) {
      // بلا الخيارات تُعرض الحروف كما هي.
    }
    return attempt;
  }

  String _answerText(Map<String, dynamic> data, int idx, String raw) {
    if (raw.isEmpty) return '—';
    final q = data
        .objs('_questions')
        .where((x) => x.integer('idx') == idx)
        .firstOrNull;
    final type = q?.str('question_type') ?? '';
    final ar = Strings.of(context).isArabic;
    if (type == 'True/False') {
      final upper = raw.toUpperCase();
      if (upper == 'A' || upper == 'TRUE') return ar ? 'صح' : 'True';
      if (upper == 'B' || upper == 'FALSE') return ar ? 'خطأ' : 'False';
    }
    if (q != null && type == 'Multiple Choice') {
      final option = q.strOr('option_${raw.toLowerCase()}');
      // النص وحده: حرف لاتيني بجانب نص عربي يقلب ترتيب العرض.
      if (option != null) return option;
    }
    return raw;
  }

  final Map<int, String> _marks = {};
  bool _saving = false;

  Future<void> _save() async {
    final marks = [
      for (final e in _marks.entries)
        if (parseNumber(e.value) != null)
          {'idx': e.key, 'marks_awarded': parseNumber(e.value)},
    ];
    if (marks.isEmpty) return;
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.reviewAttempt(widget.attemptId, marks),
      success: L('تم تعديل العلامة', 'Marks updated').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        final data = snap.data ?? const <String, dynamic>{};
        return TeacherPage(
          title: data.str('student_name', L('المحاولة', 'Attempt').of(context)),
          bottom: _marks.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                  child: PrimaryButton(
                    label: L('حفظ التصحيح', 'Save review').of(context),
                    icon: Icons.save_rounded,
                    loading: _saving,
                    onPressed: writable ? _save : null,
                  ),
                ),
          body: () {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ErrorView(
                error: snap.error,
                title: L('تعذّر التحميل', 'Could not load').of(context),
              );
            }
            final answers = data.objs('answers');
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Row(
                  children: [
                    Pill(
                      '${fmtNum(data.dblOr('score'))}/${fmtNum(data.dblOr('total'))}',
                      tone: Tone.primary,
                    ),
                    const SizedBox(width: 6),
                    Pill(
                      '${fmtNum(data.dblOr('percentage'))}%',
                      tone: data.flag('passed') ? Tone.success : Tone.danger,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final a in answers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      radius: 14,
                      padding: const EdgeInsets.all(12),
                      borderColor: a.flag('is_correct') ? c.success : c.danger,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${a.integer('idx')}. ${a.str('question')}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${L('إجابة الطالب', 'Answer').of(context)}: ${_answerText(data, a.integer('idx'), a.str('given'))}',
                            style: TextStyle(fontSize: 12.5, color: c.fg),
                          ),
                          Text(
                            '${L('الإجابة الصحيحة', 'Correct').of(context)}: ${_answerText(data, a.integer('idx'), a.str('correct_answer'))}',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                L('العلامة', 'Marks').of(context),
                                style: TextStyle(fontSize: 12, color: c.muted),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 110,
                                child: AppTextField(
                                  initialValue: fmtNum(a.dblOr('marks')),
                                  enabled: writable,
                                  number: true,
                                  dense: true,
                                  textAlign: TextAlign.center,
                                  suffix: '/${fmtNum(a.dblOr('possible'))}',
                                  onChanged: (v) => setState(
                                    () => _marks[a.integer('idx')] = v,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }(),
        );
      },
    );
  }
}
