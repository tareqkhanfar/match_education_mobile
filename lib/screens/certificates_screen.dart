import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import '../state/app_state.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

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
    return context.read<Api>().availableDocuments(student: app.viewedStudent);
  }

  /// الوثائق تُطبع من الخادم كـ PDF، فتُفتح في المتصفّح بجلسة المستخدم.
  Future<void> _open(String kind, String student) async {
    final s = Strings.of(context);
    final api = context.read<Api>();
    final url = api.client.fileUrl(
      '/api/method/match_schools.api.certificates.$kind'
      '?student=${Uri.encodeComponent(student)}',
    );
    final uri = Uri.tryParse(url);
    if (uri == null) {
      showAppToast(context, s.invalidLink);
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showAppToast(context, s.cannotOpenDocument);
  }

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
          if (docs.isEmpty) {
            return EmptyState(
              icon: Icons.workspace_premium_rounded,
              title: s.noDocuments,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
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
