import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import '../widgets/bidi_text.dart';

extension StudentQuizApi on Api {
  /// اختبارات صفّ الطالب مع محاولاته: `my_attempts`, `attempts_left`, `best`.
  Future<List<Map<String, dynamic>>> studentQuizzes({String? student}) async =>
      asMap(
        await client.get<dynamic>('quizzes.list_quizzes', {
          'student': ?student,
        }),
      ).objs('items');

  /// ورقة الاختبار بلا إجابات: `{attempt, title, instructions, time_limit,
  /// total_marks, questions: [{idx, question_text, question_type, marks,
  /// options: [{key, text}]}]}`. تستأنف محاولة لم تُسلَّم بدل استهلاك جديدة.
  Future<Map<String, dynamic>> startQuizAttempt(String quiz) async => asMap(
    await client.post<dynamic>('quizzes.start_attempt', {'quiz': quiz}),
  );

  /// `{score, total, percentage, passed, needs_review, correct, questions,
  /// answers_revealed, answers}`.
  Future<Map<String, dynamic>> submitQuizAttempt(
    String attempt,
    List<Map<String, dynamic>> answers,
  ) async => asMap(
    await client.post<dynamic>('quizzes.submit_attempt', {
      'attempt': attempt,
      'answers': answers,
    }),
  );
}

/// الاختبارات الإلكترونية للطالب ووليّ أمره: المتاح منها، وأفضل نتيجة، والدخول
/// إلى قاعة الاختبار (للطالب وحده).
class QuizzesScreen extends StatefulWidget {
  const QuizzesScreen({super.key});

  @override
  State<QuizzesScreen> createState() => _QuizzesScreenState();
}

class _QuizzesScreenState extends State<QuizzesScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  String? _loadedFor;
  String? _starting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student || _loadedFor == null) {
      _loadedFor = student ?? '';
      _future = _load();
    }
  }

  Future<List<Map<String, dynamic>>> _load() => context
      .read<Api>()
      .studentQuizzes(student: context.read<AppState>().viewedStudent);

  Future<void> _start(Map<String, dynamic> q) async {
    if (_starting != null) return;
    setState(() => _starting = q.str('id'));
    final api = context.read<Api>();
    final paper = await runAction(
      context,
      () => api.startQuizAttempt(q.str('id')),
    );
    if (!mounted) return;
    setState(() => _starting = null);
    if (paper == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => QuizRoomScreen(paper: paper),
      ),
    );
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final role = context.watch<AppState>().role;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(height: 13),
            itemBuilder: (_, _) => const Skeleton(height: 120, radius: 18),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: s.cannotLoadQuizzes,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }
        final quizzes = snap.data!;
        if (quizzes.isEmpty) {
          return EmptyState(icon: Icons.quiz_rounded, title: s.noQuizzes);
        }
        // المتاح الآن أولاً.
        final sorted = [
          ...quizzes.where((q) => q.flag('open')),
          ...quizzes.where((q) => !q.flag('open')),
        ];
        return RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _future = _load();
            });
            await _future;
          },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: sorted.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _QuizCard(
              quiz: sorted[i],
              canSit: role == Role.student,
              starting: _starting == sorted[i].str('id'),
              onStart: () => _start(sorted[i]),
            ),
          ),
        );
      },
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.quiz,
    required this.canSit,
    required this.starting,
    required this.onStart,
  });

  final Map<String, dynamic> quiz;
  final bool canSit;
  final bool starting;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final q = quiz;
    final open = q.flag('open');
    final attempts = q.objs('my_attempts');
    final last = attempts.isEmpty ? null : attempts.last;
    final best = q.dblOr('best');
    final left = q.integer('attempts_left');
    final passMark = q.dbl('pass_mark');
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: open ? c.primarySoft : c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: open ? c.primary : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  q.str('title'),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              Pill(
                open
                    ? L('متاح', 'Open').of(context)
                    : (s.isArabic
                          ? q.str('status_label')
                          : L('مغلق', 'Closed').of(context)),
                tone: open ? Tone.success : Tone.muted,
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            [
              q.str('course'),
              s.questionsCount(q.integer('questions')),
              L(
                '${fmtNum(q.dbl('total_marks'))} علامة',
                '${fmtNum(q.dbl('total_marks'))} marks',
              ).of(context),
              if (q.integer('time_limit') > 0)
                s.minutesCount(q.integer('time_limit')),
            ].where((x) => x.isNotEmpty).join(' · ').bidi,
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          if (q.str('closes_on').isNotEmpty)
            Text(
              L(
                'يغلق ${ltr(shortStamp(q.str('closes_on')))}',
                'Closes ${shortStamp(q.str('closes_on'))}',
              ).of(context),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          if (best != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  L('أفضل نتيجة', 'Best result').of(context),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
                const Spacer(),
                Num(
                  '${fmtNum(best)}%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: best >= passMark ? c.success : c.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Meter(
              value: (best / 100).clamp(0, 1).toDouble(),
              color: best >= passMark ? c.success : c.danger,
            ),
          ],
          if (last != null) ...[
            const SizedBox(height: 6),
            Text(
              L(
                '${last.str('status_label')} · المحاولة ${last.integer('attempt')} من ${q.integer('attempts_allowed')}',
                'Attempt ${last.integer('attempt')} of ${q.integer('attempts_allowed')}',
              ).of(context),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
          const SizedBox(height: 12),
          if (!canSit)
            Text(
              L(
                'الاختبارات يحلّها الطالب من حسابه.',
                'Pupils sit quizzes from their own account.',
              ).of(context),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.muted),
            )
          else
            PrimaryButton(
              label: !open
                  ? L('الاختبار مغلق', 'Quiz closed').of(context)
                  : left == 0
                  ? L('استنفدت المحاولات', 'No attempts left').of(context)
                  : attempts.isEmpty
                  ? s.startQuiz
                  : L(
                      'محاولة جديدة ($left متبقية)',
                      'New attempt ($left left)',
                    ).of(context),
              icon: Icons.play_arrow_rounded,
              loading: starting,
              onPressed: open && left > 0 && !starting ? onStart : null,
            ),
        ],
      ),
    );
  }
}

/// قاعة الاختبار: سؤال في كل مرة مع عدّاد تنازلي، وتنقّل بين الأسئلة، وتسليم
/// تلقائي حين ينتهي الوقت، ثم النتيجة.
class QuizRoomScreen extends StatefulWidget {
  const QuizRoomScreen({super.key, required this.paper});

  final Map<String, dynamic> paper;

  @override
  State<QuizRoomScreen> createState() => _QuizRoomScreenState();
}

class _QuizRoomScreenState extends State<QuizRoomScreen> {
  late final List<Map<String, dynamic>> _questions = widget.paper.objs(
    'questions',
  );
  final Map<int, String> _answers = {};
  final Map<int, TextEditingController> _texts = {};
  int _current = 0;
  late int _remaining = widget.paper.integer('time_limit') * 60;
  Timer? _timer;
  bool _sending = false;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    if (_remaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _result != null) return;
        setState(() => _remaining--);
        if (_remaining <= 0) {
          _timer?.cancel();
          _send(auto: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final t in _texts.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _send({bool auto = false}) async {
    if (_sending || _result != null) return;
    if (!auto) {
      final missing =
          _questions.length -
          _answers.values.where((a) => a.trim().isNotEmpty).length;
      final ok = await confirmAction(
        context,
        title: L('تسليم الاختبار؟', 'Hand in the quiz?').of(context),
        body: missing > 0
            ? L(
                'لم تُجب عن $missing سؤال. لا يمكن التعديل بعد التسليم.',
                '$missing unanswered. You cannot change answers after.',
              ).of(context)
            : L(
                'لا يمكن التعديل بعد التسليم.',
                'You cannot change answers after.',
              ).of(context),
        confirm: L('تسليم', 'Hand in').of(context),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _sending = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.submitQuizAttempt(widget.paper.str('attempt'), [
        for (final q in _questions)
          {'idx': q.integer('idx'), 'answer': _answers[q.integer('idx')] ?? ''},
      ]),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (res != null) {
        _result = res;
        _timer?.cancel();
      }
    });
  }

  Future<bool> _leave() async {
    if (_result != null) return true;
    return confirmAction(
      context,
      title: L('الخروج من الاختبار؟', 'Leave the quiz?').of(context),
      body: L(
        'لن تُسلَّم إجاباتك الآن، ويبقى الوقت يُحسب. يمكنك العودة لاستئناف المحاولة نفسها.',
        'Nothing is handed in; the clock keeps running. You can resume this attempt.',
      ).of(context),
      confirm: L('خروج', 'Leave').of(context),
      danger: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final result = _result;
    return PopScope(
      canPop: result != null,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _leave() && context.mounted) Navigator.of(context).pop();
      },
      child: TeacherPage(
        title: widget.paper.str('title'),
        actions: [
          if (result == null && widget.paper.integer('time_limit') > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _remaining <= 60 ? c.danger : c.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Num(
                    '${_remaining ~/ 60}:${(_remaining % 60).toString().padLeft(2, '0')}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: _remaining <= 60 ? Colors.white : c.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
        bottom: result != null
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: PrimaryButton(
                  label: L('إغلاق', 'Close').of(context),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _current >= _questions.length - 1
                            ? null
                            : () => setState(() => _current++),
                        child: Text(
                          L('السؤال التالي', 'Next question').of(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        label: L('تسليم', 'Hand in').of(context),
                        loading: _sending,
                        onPressed: _sending ? null : () => _send(),
                      ),
                    ),
                  ],
                ),
              ),
        body: result != null ? _resultView(result) : _question(),
      ),
    );
  }

  Widget _question() {
    final c = context.c;
    if (_questions.isEmpty) {
      return EmptyState(
        icon: Icons.quiz_rounded,
        title: L('لا أسئلة', 'No questions').of(context),
      );
    }
    final q = _questions[_current];
    final idx = q.integer('idx');
    final answered = _answers.values.where((a) => a.trim().isNotEmpty).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Text(
              L(
                'السؤال ${_current + 1} من ${_questions.length}',
                'Question ${_current + 1} of ${_questions.length}',
              ).of(context),
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            const Spacer(),
            Pill(
              L(
                '${fmtNum(q.dbl('marks'))} علامة',
                '${fmtNum(q.dbl('marks'))} marks',
              ).of(context),
              tone: Tone.muted,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Meter(
          value: _questions.isEmpty ? 0 : answered / _questions.length,
          color: c.primary,
        ),
        if (_current == 0 &&
            stripHtml(widget.paper.str('instructions')).trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.warmSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              stripHtml(widget.paper.str('instructions')).trim(),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.warmFg),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          q.str('question_text'),
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        const SizedBox(height: 14),
        if (q.objs('options').isNotEmpty)
          for (final o in q.objs('options'))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: _answers[idx] == o.str('key') ? c.primarySoft : c.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: _answers[idx] == o.str('key') ? c.primary : c.border,
                  ),
                ),
                child: RadioListTile<String>(
                  value: o.str('key'),
                  // ignore: deprecated_member_use
                  groupValue: _answers[idx],
                  // ignore: deprecated_member_use
                  onChanged: (v) => setState(() => _answers[idx] = v ?? ''),
                  title: Text(
                    o.str('text'),
                    style: TextStyle(fontSize: 14, color: c.fg),
                  ),
                ),
              ),
            )
        else
          AppTextField(
            controller: _texts.putIfAbsent(
              idx,
              () => TextEditingController(text: _answers[idx] ?? ''),
            ),
            hint: L('اكتب إجابتك…', 'Your answer…').of(context),
            onChanged: (v) => _answers[idx] = v,
          ),
        const SizedBox(height: 16),
        // التنقّل بين الأسئلة للعودة إلى سؤال.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, x) in _questions.indexed)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _current = i),
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == _current
                        ? c.primary
                        : (_answers[x.integer('idx')]?.trim().isNotEmpty ??
                              false)
                        ? c.tone(Tone.success).$1
                        : c.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Num(
                    '${i + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: i == _current ? Colors.white : c.fg,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _resultView(Map<String, dynamic> r) {
    final c = context.c;
    final passed = r.flag('passed');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: [
        Icon(
          passed ? Icons.emoji_events_rounded : Icons.flag_rounded,
          size: 56,
          color: passed ? c.success : c.warm,
        ),
        const SizedBox(height: 8),
        Center(
          child: Num(
            '${fmtNum(r.dbl('score'))} / ${fmtNum(r.dbl('total'))}',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: c.fg,
            ),
          ),
        ),
        Center(
          child: Text(
            L(
              '${fmtNum(r.dbl('percentage'))}% · إجابات صحيحة ${r.integer('correct')} من ${r.integer('questions')}',
              '${fmtNum(r.dbl('percentage'))}% · ${r.integer('correct')} of ${r.integer('questions')} right',
            ).of(context),
            style: TextStyle(fontSize: 13, color: c.muted),
          ),
        ),
        if (r.flag('needs_review')) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.warmSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              L(
                'بعض إجاباتك تحتاج مراجعة المعلم — قد ترتفع علامتك بعد التصحيح.',
                'Some answers await your teacher — your mark may go up.',
              ).of(context),
              style: TextStyle(fontSize: 12.5, color: c.warmFg),
            ),
          ),
        ],
        if (r.flag('answers_revealed'))
          for (final a in r.objs('answers'))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          a.flag('is_correct')
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 18,
                          color: a.flag('is_correct') ? c.success : c.danger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            a.str('question'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      L(
                        'إجابتك: ${_answerText(a.integer('idx'), a.str('given'))}'
                            '${a.flag('is_correct') ? '' : ' · الصحيحة: ${_answerText(a.integer('idx'), a.str('correct_answer'))}'}',
                        'Yours: ${_answerText(a.integer('idx'), a.str('given'))}'
                            '${a.flag('is_correct') ? '' : ' · correct: ${_answerText(a.integer('idx'), a.str('correct_answer'))}'}',
                      ).of(context),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                    if (a.str('explanation').isNotEmpty)
                      Text(
                        a.str('explanation'),
                        style: TextStyle(fontSize: 12, color: c.fg),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  /// الحرف («B») يُعرض بنصّ الخيار («خطأ»).
  String _answerText(int idx, String raw) {
    if (raw.isEmpty) return '—';
    final q = _questions.where((x) => x.integer('idx') == idx).firstOrNull;
    final o = q?.objs('options').where((o) => o.str('key') == raw).firstOrNull;
    return o?.str('text') ?? raw;
  }
}
