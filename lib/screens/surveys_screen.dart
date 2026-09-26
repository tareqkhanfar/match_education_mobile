import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';
import '../state/app_state.dart';
import 'staff/survey_admin.dart';

/// الاستبيانات: قائمة ثم نموذج إجابة يدعم أنواع الأسئلة التي يرسلها
/// `surveys.get_survey` — تقييم بالنجوم، اختيار، نعم/لا، ونص.
class SurveysScreen extends StatefulWidget {
  const SurveysScreen({super.key});

  @override
  State<SurveysScreen> createState() => _SurveysScreenState();
}

class _SurveysScreenState extends State<SurveysScreen> {
  late Future<List<SurveyRow>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<SurveyRow>> _load() => context.read<Api>().listSurveys();

  Future<void> _open(SurveyRow s) async {
    final done = await showAppSheet<bool>(
      context,
      child: _SurveySheet(survey: s),
    );
    if (done == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<List<SurveyRow>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, _) => const Skeleton(height: 104, radius: 18),
            );
          }
          if (snapshot.hasError) {
            final e = snapshot.error;
            return ErrorView(
              error: e,
              title: s.cannotLoadSurveys,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final rows = snapshot.data ?? const <SurveyRow>[];
          // The office manages surveys here as on the web: every card opens
          // its actions, and a new one is a tap away.
          final office = isBackOffice(context.watch<AppState>().role);
          void reload() => setState(() {
            _future = _load();
          });
          final list = rows.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 60),
                    EmptyState(icon: Icons.poll_rounded, title: s.noSurveys),
                  ],
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, office ? 92 : 22),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _SurveyCard(
                    survey: rows[i],
                    onOpen: office
                        ? () => surveyOfficeActions(
                            context,
                            rows[i],
                            onChanged: reload,
                          )
                        : () => _open(rows[i]),
                    office: office,
                  ),
                );
          if (!office) return list;
          return Stack(
            children: [
              Positioned.fill(child: list),
              Positioned(
                bottom: 18,
                left: 18,
                child: FilledButton.icon(
                  onPressed: () async {
                    final saved = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => const SurveyFormScreen(),
                      ),
                    );
                    if (saved == true) reload();
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(L('استبيان جديد', 'New survey').of(context)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SurveyCard extends StatelessWidget {
  const _SurveyCard({
    required this.survey,
    required this.onOpen,
    this.office = false,
  });

  final SurveyRow survey;
  final VoidCallback onOpen;
  final bool office;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tone = survey.answered
        ? Tone.success
        : (survey.open ? Tone.primary : Tone.muted);
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.all(15),
      // استبيان مفتوح ولم يُجب عليه هو ما نريد لفت النظر إليه.
      borderColor: survey.open && !survey.answered ? c.primary : null,
      onTap: office || (survey.open && !survey.answered) ? onOpen : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  survey.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Pill(
                survey.answered ? s.answered : survey.statusLabel,
                tone: tone,
              ),
            ],
          ),
          if (survey.intro != null && survey.intro!.trim().isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              stripHtml(survey.intro!),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
            ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              if (survey.audienceLabel.isNotEmpty) ...[
                Icon(Icons.groups_rounded, size: 14, color: c.muted),
                const SizedBox(width: 5),
                Text(
                  survey.audienceLabel,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
              if (survey.anonymous) ...[
                const SizedBox(width: 12),
                Icon(Icons.visibility_off_rounded, size: 14, color: c.muted),
                const SizedBox(width: 5),
                Text(
                  s.anonymous,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
              if (survey.closesOn != null && survey.closesOn!.isNotEmpty) ...[
                const Spacer(),
                Num(
                  s.closesOn(survey.closesOn!),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ],
          ),
          if (survey.open && !survey.answered) ...[
            const SizedBox(height: 13),
            PrimaryButton(label: s.startSurvey, onPressed: onOpen),
          ],
        ],
      ),
    );
  }
}

/// نموذج الإجابة.
class _SurveySheet extends StatefulWidget {
  const _SurveySheet({required this.survey});

  final SurveyRow survey;

  @override
  State<_SurveySheet> createState() => _SurveySheetState();
}

class _SurveySheetState extends State<_SurveySheet> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .getSurvey(widget.survey.id);

  /// الإجابات مفهرسة بـ `idx` كما يتوقّعها الباك اند.
  final Map<String, dynamic> _answers = {};
  bool _sending = false;

  Future<void> _submit(List<Map<String, dynamic>> questions) async {
    final s = Strings.of(context);
    if (_sending) return;
    // لا نرسل إجابة ناقصة لسؤال إلزامي.
    for (final q in questions) {
      final key = '${q['idx']}';
      final required = q['required'] == true;
      final v = _answers[key];
      if (required && (v == null || (v is String && v.trim().isEmpty))) {
        showAppToast(context, s.answerQuestion(q['idx'] as int));
        return;
      }
    }
    setState(() => _sending = true);
    try {
      await context.read<Api>().submitSurvey(widget.survey.id, _answers);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.thanksAnswerSent);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: widget.survey.title),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 34),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  final e = snapshot.error;
                  return ErrorView(error: e, title: s.cannotLoadQuestions);
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final questions = ((data['questions'] as List?) ?? const [])
                    .cast<Map<String, dynamic>>();
                if (questions.isEmpty) {
                  return EmptyState(
                    icon: Icons.quiz_rounded,
                    title: s.noQuestions,
                  );
                }
                return ListView(
                  shrinkWrap: true,
                  children: [
                    for (final q in questions) ...[
                      _Question(
                        question: q,
                        value: _answers['${q['idx']}'],
                        onChanged: (v) =>
                            setState(() => _answers['${q['idx']}'] = v),
                      ),
                      const SizedBox(height: 18),
                    ],
                    PrimaryButton(
                      label: s.send,
                      loading: _sending,
                      onPressed: () => _submit(questions),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.question,
    required this.value,
    required this.onChanged,
  });

  final Map<String, dynamic> question;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final type = (question['question_type'] as String? ?? '').toLowerCase();
    final options = ((question['options'] as List?) ?? const []).cast<String>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                '${question['idx']}. ${question['question_text'] ?? ''}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            ),
            if (question['required'] == true)
              Text('*', style: TextStyle(fontSize: 15, color: c.danger)),
          ],
        ),
        const SizedBox(height: 10),
        switch (type) {
          'rating' => _Rating(
            max: (question['scale_max'] as num?)?.toInt() ?? 5,
            value: (value as num?)?.toInt() ?? 0,
            onChanged: onChanged,
          ),
          'yesno' || 'boolean' => _Choices(
            options: [s.yes, s.no],
            value: value as String?,
            onChanged: onChanged,
          ),
          'choice' || 'select' || 'single' => _Choices(
            options: options,
            value: value as String?,
            onChanged: onChanged,
          ),
          _ => _FreeText(value: value as String?, onChanged: onChanged),
        },
      ],
    );
  }
}

class _Rating extends StatelessWidget {
  const _Rating({
    required this.max,
    required this.value,
    required this.onChanged,
  });

  final int max;
  final int value;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        for (var i = 1; i <= max; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(
                i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 32,
                color: i <= value ? c.warm : c.muted,
              ),
            ),
          ),
      ],
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<String> options;
  final String? value;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (options.isEmpty) {
      return _FreeText(value: value, onChanged: onChanged);
    }
    return Column(
      children: [
        for (final o in options) ...[
          GestureDetector(
            onTap: () => onChanged(o),
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: o == value ? c.primarySoft : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: o == value ? c.primary : c.border),
              ),
              child: Row(
                children: [
                  Icon(
                    o == value
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 19,
                    color: o == value ? c.primary : c.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      o,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: o == value ? c.primary : c.fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FreeText extends StatefulWidget {
  const _FreeText({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<Object?> onChanged;

  @override
  State<_FreeText> createState() => _FreeTextState();
}

class _FreeTextState extends State<_FreeText> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: c.border),
      ),
      child: TextField(
        controller: _controller,
        minLines: 2,
        maxLines: 5,
        onChanged: widget.onChanged,
        style: TextStyle(fontSize: 13, height: 1.6, color: c.fg),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: s.writeAnswer,
          hintStyle: TextStyle(fontSize: 13, color: c.muted),
        ),
      ),
    );
  }
}
