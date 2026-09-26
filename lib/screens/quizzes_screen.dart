import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../models/json.dart';

/// Online quizzes. The prototype leads with an open quiz in a primary-outlined
/// card and lists the rest below; here the lead card appears only when a quiz
/// really is open.
class QuizzesScreen extends StatefulWidget {
  const QuizzesScreen({super.key});

  @override
  State<QuizzesScreen> createState() => _QuizzesScreenState();
}

class _QuizzesScreenState extends State<QuizzesScreen> {
  late Future<List<QuizRow>> _future;
  String? _loadedFor;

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

  Future<List<QuizRow>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().listQuizzes(student: app.viewedStudent);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<QuizRow>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 13),
            itemBuilder: (_, _) => const Skeleton(height: 72, radius: 17),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadQuizzes,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final quizzes = snapshot.data ?? const <QuizRow>[];
        if (quizzes.isEmpty) {
          return EmptyState(icon: Icons.quiz_rounded, title: s.noQuizzes);
        }

        final open = quizzes
            .where((q) => q.status.toLowerCase() == 'open')
            .toList();
        final rest = quizzes
            .where((q) => q.status.toLowerCase() != 'open')
            .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            for (final quiz in open) ...[
              _OpenQuizCard(quiz: quiz),
              const SizedBox(height: 13),
            ],
            for (final quiz in rest) ...[
              _QuizRowCard(quiz: quiz),
              const SizedBox(height: 13),
            ],
          ],
        );
      },
    );
  }
}

class _OpenQuizCard extends StatelessWidget {
  const _OpenQuizCard({required this.quiz});

  final QuizRow quiz;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.quizOpenNow,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: c.primary,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            [quiz.subject, quiz.title].where((v) => v.isNotEmpty).join(' — '),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (quiz.questions > 0) s.questionsCount(quiz.questions),
              if (quiz.minutes > 0) s.minutesCount(quiz.minutes),
            ].join(' · ').bidi,
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 13),
          PrimaryButton(
            label: s.startQuiz,
            // Sitting a quiz needs a full question-by-question runner, which
            // is beyond this screen's scope.
            onPressed: () => showAppToast(context, kNextPhaseMessage),
          ),
        ],
      ),
    );
  }
}

class _QuizRowCard extends StatelessWidget {
  const _QuizRowCard({required this.quiz});

  final QuizRow quiz;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final scored = quiz.score != null && quiz.maxScore != null;
    final ratio = scored
        ? quiz.score! / (quiz.maxScore == 0 ? 1 : quiz.maxScore!)
        : 0.0;
    final tone = scored
        ? (ratio >= 0.9
              ? Tone.success
              : ratio >= 0.75
              ? Tone.primary
              : ratio >= 0.6
              ? Tone.warm
              : Tone.danger)
        : Tone.info;
    final label = scored
        ? '${quiz.score!.round()}/${quiz.maxScore!.round()}'
        : switch (quiz.status.toLowerCase()) {
            'scheduled' =>
              quiz.dueDate != null
                  ? '${s.scheduled} ${quiz.dueDate}'
                  : s.scheduled,
            'closed' => s.closedQuiz,
            'submitted' => s.submittedOne,
            _ => quiz.status.isEmpty ? s.comingUp : quiz.status,
          };

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.secondary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.quiz_rounded, size: 20, color: c.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  [
                    quiz.subject,
                    quiz.title,
                  ].where((v) => v.isNotEmpty).join(' — '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (quiz.questions > 0) s.questionsCount(quiz.questions),
                    if (quiz.minutes > 0) s.minutesCount(quiz.minutes),
                  ].join(' · ').bidi,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pill(label, tone: tone),
        ],
      ),
    );
  }
}
