import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../state/app_state.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/server_file.dart';
import '../widgets/bidi_text.dart';
import '../widgets/student_picker.dart';
import '../models/models.dart' show isBackOffice;

/// الشهادات والوثائق: شهادة قيد، كشف علامات، حسن سيرة وسلوك…
///
/// `certificates.available_documents` يقرّر ما يحقّ لهذا الطالب استخراجه
/// ويشرح سبب المنع عند عدم التوفّر، فنعرض ذلك كما هو.
class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key});

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  late Future<Map<String, dynamic>> _future;
  String? _loadedFor;

  /// The office issues documents for any pupil: picked here, not from a
  /// family's child switcher.
  PickedStudent? _picked;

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

  Future<Map<String, dynamic>> _load() {
    final app = context.read<AppState>();
    final office = isBackOffice(app.role);
    if (office && _picked == null) {
      return Future.value(const <String, dynamic>{'documents': []});
    }
    return context.read<Api>().availableDocuments(
      student: office ? _picked!.id : app.viewedStudent,
    );
  }

  Future<void> _pick() async {
    final p = await pickStudent(
      context,
      title: L('وثائق لأي طالب؟', 'Documents for which pupil?').of(context),
    );
    if (p == null || !mounted) return;
    setState(() {
      _picked = p;
      _future = _load();
    });
  }

  Widget _pickerCard() => AppCard(
    radius: 16,
    padding: const EdgeInsets.all(13),
    onTap: _pick,
    child: Row(
      children: [
        Icon(Icons.person_search_rounded, color: context.c.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _picked == null
                ? L('اختر الطالب', 'Choose the pupil').of(context)
                : '${_picked!.name}${_picked!.grade.isEmpty ? '' : ' · ${_picked!.grade}'}',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: context.c.fg,
            ),
          ),
        ),
        Icon(Icons.swap_horiz_rounded, color: context.c.muted),
      ],
    ),
  );

  /// الوثائق يولّدها الخادم PDF لجلسة المستخدم. كانت تُفتح في المتصفّح،
  /// والمتصفّح لا يحمل جلسة التطبيق فيعود بصفحة الدخول بدل الوثيقة.
  Future<void> _open(String kind, String student) => downloadAndOpen(
    context,
    'certificates.$kind',
    {'student': student},
    fallbackName: '$kind-$student.pdf',
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, _) => const Skeleton(height: 88, radius: 17),
            );
          }
          if (snapshot.hasError) {
            final e = snapshot.error;
            return ErrorView(
              error: e,
              title: s.cannotLoadDocuments,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final data = snapshot.data ?? const <String, dynamic>{};
          final student = data['student'] as String? ?? '';
          final docs = ((data['documents'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
          final office = isBackOffice(context.read<AppState>().role);
          if (docs.isEmpty) {
            if (office) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                children: [
                  _pickerCard(),
                  const SizedBox(height: 40),
                  EmptyState(
                    icon: Icons.workspace_premium_rounded,
                    title: L(
                      'اختر طالباً لإصدار وثائقه',
                      'Choose a pupil to issue their documents',
                    ).of(context),
                  ),
                ],
              );
            }
            return EmptyState(
              icon: Icons.workspace_premium_rounded,
              title: s.noDocuments,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              if (office) ...[_pickerCard(), const SizedBox(height: 12)],
              if ((data['student_name'] as String?)?.isNotEmpty ?? false) ...[
                Text(
                  data['student_name'] as String,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: context.c.fg,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              for (final d in docs) ...[
                _DocCard(
                  doc: d,
                  onOpen: student.isEmpty
                      ? null
                      : () => _open(d['kind'] as String? ?? '', student),
                ),
                const SizedBox(height: 11),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc, required this.onOpen});

  final Map<String, dynamic> doc;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final available = doc['available'] == true;
    final reason = doc['reason'] as String?;
    final (bg, fg) = c.tone(available ? Tone.primary : Tone.muted);

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      onTap: available ? onOpen : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  doc['label'] as String? ?? '',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                if ((doc['description'] as String?)?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 5),
                  Text(
                    doc['description'] as String,
                    style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
                  ),
                ],
                // سبب المنع أهم من إخفاء الوثيقة بصمت.
                if (!available && (reason?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 14, color: c.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          reason!,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (available)
            Icon(Icons.download_rounded, size: 19, color: c.primary),
        ],
      ),
    );
  }

  IconData get _icon => switch (doc['kind'] as String? ?? '') {
    'transcript' => Icons.receipt_long_rounded,
    'conduct' => Icons.verified_user_rounded,
    'graduation' => Icons.school_rounded,
    _ => Icons.workspace_premium_rounded,
  };
}
