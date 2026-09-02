import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// ملف المستخدم الحالي، بأي دور كان.
///
/// الخادم يعيد `linked` مختلفاً بحسب الدور — بيانات طالب، أو معلّم، أو ولي
/// أمر — فالشاشة تُبنى مما وصل لا من قوائم حقول ثابتة لكل دور. هذا يجعل
/// إضافة حقل على الخادم تظهر هنا دون تعديل.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<Map<String, dynamic>> _future;
  bool _loaded = false;

  // التحميل يقرأ نصوص الواجهة، فلا يجوز قبل اكتمال initState.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _future = context.read<Api>().myProfile();
  }

  void _reload() =>
      setState(() => _future = context.read<Api>().myProfile());

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: const [
                Skeleton(height: 120, radius: 20),
                SizedBox(height: 14),
                Skeleton(height: 190, radius: 18),
              ],
            );
          }
          if (snap.hasError) {
            final e = snap.error;
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 30, 18, 22),
              children: [
                ErrorView(
                  error: e,
                  title: s.cannotLoadPage,
                  onRetry: _reload,
                ),
              ],
            );
          }

          final d = snap.data ?? const <String, dynamic>{};
          final p = (d['profile'] as Map<String, dynamic>?) ?? const {};
          final linked = p['linked'] as Map<String, dynamic>?;

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              _Head(profile: p),
              const SizedBox(height: 16),
              _Facts(
                title: s.personalDetails,
                rows: [
                  (s.fieldEmail, p['email']),
                  (s.fieldPhone, p['phone']),
                  (s.lastLogin, _shortDate(p['last_login'])),
                ],
              ),
              if (linked != null) ...[
                const SizedBox(height: 14),
                _Facts(
                  title: switch (linked['type']) {
                    'student' => s.studentDetails,
                    'instructor' => s.teacherDetails,
                    _ => s.guardianDetails,
                  },
                  rows: _linkedRows(s, linked),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// الحقول تختلف بالدور، فتُبنى من نوع السجل المرتبط.
  List<(String, Object?)> _linkedRows(Strings s, Map<String, dynamic> l) =>
      switch (l['type']) {
        'student' => [
          (s.fieldNumber, l['id']),
          (s.fieldBirthDate, _shortDate(l['date_of_birth'])),
          (s.fieldGender, l['gender']),
          (s.fieldBloodGroup, l['blood_group']),
          (s.fieldProgram, l['program']),
          (s.fieldBatch, l['batch']),
          (s.fieldAcademicYear, l['academic_year']),
        ],
        'instructor' => [
          (s.fieldNumber, l['id']),
          (s.fieldDepartment, l['department']),
          (s.fieldGroupsCount, l['groups']),
        ],
        _ => [
          (s.fieldNumber, l['id']),
          (s.fieldEmail, l['email']),
          (s.fieldPhone, l['phone']),
          (s.fieldOccupation, l['occupation']),
          (s.fieldChildren, l['children']),
        ],
      };

  /// التواريخ تصل بدقّة الثانية؛ اليوم وحده هو المفيد هنا.
  String? _shortDate(Object? v) {
    final t = (v as String?)?.trim();
    if (t == null || t.isEmpty) return null;
    return t.length >= 16 ? t.substring(0, 16) : t;
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.profile});

  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final app = context.watch<AppState>();
    final name = (profile['full_name'] as String?) ?? '';
    return AppCard(
      padding: const EdgeInsets.all(17),
      child: Column(
        children: [
          Avatar(
            initials: app.session?.initials ?? '',
            image: (profile['image'] as String?) ?? app.session?.image,
            size: 74,
            fontSize: 24,
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 6),
          Pill(
            (profile['persona_label'] as String?) ?? '',
            tone: Tone.primary,
          ),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.title, required this.rows});

  final String title;
  final List<(String, Object?)> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // حقلٌ فارغ لا يُعرض: سطرٌ عنوانه «فصيلة الدم» وقيمته شرطة لا يفيد أحداً.
    final shown = rows
        .where((r) => r.$2 != null && '${r.$2}'.trim().isNotEmpty)
        .toList();
    if (shown.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 3, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: c.muted,
            ),
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, color: c.border, indent: 15),
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          shown[i].$1,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Num(
                          '${shown[i].$2}',
                          textAlign: TextAlign.end,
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
              ],
            ],
          ),
        ),
      ],
    );
  }
}
