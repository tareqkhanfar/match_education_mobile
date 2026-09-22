import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// جدول الامتحانات.
///
/// `exams.schedule` يقسّمها إلى قادمة وسابقة ويرسل ألوان الأنواع جاهزة،
/// فنعرضها كما قرّرها الباك اند بدل اختراع تصنيف خاص بالموبايل.
class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .examSchedule();
  int _tab = 0;

  void _reload() => setState(() {
    _future = context.read<Api>().examSchedule();
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tabs = [s.upcomingExams, s.pastExams];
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
                    onTap: () => setState(() => _tab = i),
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
          child: RefreshIndicator(
            onRefresh: () async => _reload(),
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(height: 11),
                    itemBuilder: (_, _) =>
                        const Skeleton(height: 92, radius: 17),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadExams,
                    onRetry: _reload,
                  );
                }

                final data = snapshot.data ?? const <String, dynamic>{};
                final rows =
                    ((_tab == 0 ? data['upcoming'] : data['past']) as List?)
                        ?.cast<Map<String, dynamic>>() ??
                    const [];
                // ألوان الأنواع كما حدّدها الباك اند.
                final types = <String, String>{
                  for (final t
                      in ((data['types'] as List?) ?? const [])
                          .cast<Map<String, dynamic>>())
                    (t['code'] ?? '') as String: (t['colour'] ?? '') as String,
                };

                if (rows.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                    children: [
                      const SizedBox(height: 40),
                      EmptyState(
                        icon: Icons.event_note_rounded,
                        title: _tab == 0 ? s.noUpcomingExams : s.noPastExams,
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 11),
                  itemBuilder: (context, i) =>
                      _ExamCard(exam: rows[i], typeColours: types),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.exam, required this.typeColours});

  final Map<String, dynamic> exam;
  final Map<String, String> typeColours;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final type = (exam['type'] ?? exam['assessment_type'] ?? '') as String;
    final hex = typeColours[type];
    final accent = _parseHex(hex) ?? c.primary;

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // شريط بلون نوع الامتحان — يميّز النهائي عن القصير بلمحة.
          Container(
            width: 4,
            height: 46,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (exam['title'] ?? exam['course'] ?? '') as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 5,
                  children: [
                    if ((exam['date'] as String?)?.isNotEmpty ?? false)
                      _Fact(icon: Icons.event_rounded, text: _when(exam)),
                    if ((exam['room_name'] ?? exam['room']) != null)
                      _Fact(
                        icon: Icons.meeting_room_rounded,
                        text: (exam['room_name'] ?? exam['room']) as String,
                      ),
                    if ((exam['examiner_name'] ?? exam['examiner']) != null)
                      _Fact(
                        icon: Icons.person_rounded,
                        text:
                            (exam['examiner_name'] ?? exam['examiner'])
                                as String,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _when(Map<String, dynamic> e) {
    final date = (e['date'] ?? '') as String;
    final from = (e['from_time'] ?? '') as String;
    if (from.isEmpty) return date;
    final short = from.length >= 5 ? from.substring(0, 5) : from;
    return '$date · $short';
  }

  /// `#rrggbb` من الباك اند إلى لون؛ null إن كان غير صالح.
  static Color? _parseHex(String? hex) {
    if (hex == null || hex.length != 7 || !hex.startsWith('#')) return null;
    final v = int.tryParse(hex.substring(1), radix: 16);
    return v == null ? null : Color(0xFF000000 | v);
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c.muted),
        const SizedBox(width: 5),
        Num(text, style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    );
  }
}
