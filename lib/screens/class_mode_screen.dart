import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../api/rewards_api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';
import '../widgets/kit.dart';
import '../widgets/reward_avatar.dart';
import '../widgets/teacher_kit.dart';
import 'rewards_screen.dart';

/// «الحصة الذكية» — the classroom screen of التحفيز, as on the web
/// (`app.class-mode.tsx`).
///
/// Opens on the section the teacher is teaching now (the weekly timetable
/// says which). Tap a pupil, tap a skill: the points land with a bounce and a
/// buzz, and the snackbar offers to take them back. Several pupils, or the
/// whole class, share one tap.
///
/// Only encouragement lives here. A concern is a private behaviour note,
/// never something the class watches go up.
class ClassModeScreen extends StatefulWidget {
  const ClassModeScreen({super.key});

  @override
  State<ClassModeScreen> createState() => _ClassModeScreenState();
}

class _ClassModeScreenState extends State<ClassModeScreen> {
  String? _group;
  late Future<ClassBoard> _future = _load();
  ClassBoard? _board;
  bool _multi = false;
  final Set<String> _selected = {};
  final Map<String, int> _bump = {};
  final List<({int id, String student, String text, Color color})> _floats = [];
  int _floatId = 0;
  bool _busy = false;

  Future<ClassBoard> _load() async {
    final board = await context.read<Api>().rewardsBoard(group: _group);
    _board = board;
    _group ??= board.groupId;
    return board;
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {
      // The board stays as it was; the FutureBuilder shows the failure only
      // when there is nothing to show instead.
    }
  }

  String _t(String ar, String en) => context.isArabic ? ar : en;

  void _celebrate(List<String> ids, RewardSkill skill) {
    HapticFeedback.mediumImpact();
    final now = DateTime.now().millisecondsSinceEpoch;
    final added = [
      for (final id in ids)
        (
          id: ++_floatId,
          student: id,
          text: '\u2066+${skill.points}\u2069 ${skill.icon}',
          color: skill.color,
        ),
    ];
    setState(() {
      _floats.addAll(added);
      for (final id in ids) {
        _bump[id] = now;
      }
    });
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      setState(
        () => _floats.removeWhere((f) => added.any((a) => a.id == f.id)),
      );
    });
  }

  Future<void> _give(List<String> students, RewardSkill skill) async {
    final board = _board;
    if (board?.groupId == null || _busy) return;
    _celebrate(students, skill);
    setState(() => _busy = true);
    final api = context.read<Api>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await api.rewardsAward(
        group: board!.groupId!,
        students: students,
        skill: skill.code,
        course: board.lessonHere ? board.lesson!.course : null,
      );
      if (!mounted) return;
      final names = {for (final s in board.students) s.id: s.firstName};
      final leveled = [
        for (final a in res.awarded)
          if (a.level >
              (board.students
                      .where((s) => s.id == a.student)
                      .firstOrNull
                      ?.level ??
                  a.level))
            names[a.student] ?? '',
      ];
      if (leveled.isNotEmpty) HapticFeedback.heavyImpact();
      final who = res.awarded.length == 1
          ? (names[res.awarded.first.student] ?? '')
          : (context.isArabic
                ? countAr(res.awarded.length, 'student')
                : '${res.awarded.length} pupils');
      var line = '\u2066+${skill.points}\u2069 «${skill.title}» — $who';
      if (leveled.isNotEmpty) {
        line += _t(
          ' · 🎉 مستوى جديد: ${leveled.join('، ')}',
          ' · 🎉 New level: ${leveled.join(', ')}',
        );
      }
      if (res.skipped.isNotEmpty) {
        line += _t(
          ' · ${countAr(res.skipped.length, 'student')} بلغ حدّ اليوم',
          ' · ${res.skipped.length} reached today\'s limit',
        );
      }
      final entries = [for (final a in res.awarded) a.entry];
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xEB140E2D),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            duration: const Duration(seconds: 4),
            content: Text(
              line,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            action: entries.isEmpty
                ? null
                : SnackBarAction(
                    label: _t('تراجع', 'Undo'),
                    textColor: context.c.warm,
                    onPressed: () => _undo(entries),
                  ),
          ),
        );
      setState(() {
        _selected.clear();
        _multi = false;
      });
      await _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
      await _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undo(List<String> entries) async {
    try {
      await context.read<Api>().rewardsUndo(entries);
      if (!mounted) return;
      showAppToast(context, _t('تم التراجع', 'Undone'));
      await _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  Future<void> _pickSkill(List<String> students) async {
    final board = _board;
    if (board == null || students.isEmpty) return;
    final one = students.length == 1
        ? board.students.where((s) => s.id == students.first).firstOrNull
        : null;
    final skill = await showAppSheet<RewardSkill>(
      context,
      child: _SkillSheet(
        skills: board.skills,
        one: one,
        count: students.length,
      ),
    );
    if (skill != null) await _give(students, skill);
  }

  Future<void> _pickSection() async {
    final board = _board;
    if (board == null) return;
    final picked = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: _t('اختر الشعبة', 'Pick a section')),
          const SizedBox(height: 12),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final s in board.sections)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      s.label,
                      style: TextStyle(
                        fontWeight: s.id == board.groupId
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: context.c.fg,
                      ),
                    ),
                    subtitle: s.current
                        ? Text(
                            _t('حصتك الآن', 'Your lesson now'),
                            style: TextStyle(color: context.c.success),
                          )
                        : null,
                    trailing: s.id == board.groupId
                        ? Icon(Icons.check_rounded, color: context.c.primary)
                        : null,
                    onTap: () => Navigator.of(context).pop(s.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked != null && picked != _group) {
      _group = picked;
      _selected.clear();
      _multi = false;
      await _reload();
    }
  }

  void _openPupil(BoardStudent s) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeacherPage(
          title: s.firstName,
          body: RewardProgressView(student: s.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return FutureBuilder<ClassBoard>(
      future: _future,
      builder: (context, snap) {
        final board = snap.data ?? _board;
        if (board == null) {
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: s.errGeneric,
              onRetry: _reload,
            );
          }
          return GridView.count(
            padding: const EdgeInsets.all(18),
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (var i = 0; i < 9; i++)
                const Skeleton(height: 110, radius: 18),
            ],
          );
        }
        if (board.sections.isEmpty) {
          return ListView(
            children: [
              const SizedBox(height: 60),
              EmptyState(
                icon: Icons.groups_outlined,
                title: _t('لا توجد شعب مرتبطة بك', 'No sections linked to you'),
                subtitle: _t(
                  'تظهر هنا الشعب التي تدرّسها في الفصل الحالي.',
                  'Sections you teach this term appear here.',
                ),
              ),
            ],
          );
        }
        final forgotten = board.students.where((p) => p.forgotten).toList();
        final width = MediaQuery.sizeOf(context).width;
        final cols = width >= 900 ? 6 : (width >= 600 ? 4 : 3);
        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: _reload,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                    sliver: SliverList.list(
                      children: [
                        _SectionBar(board: board, onPick: _pickSection, t: _t),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _ActionChip(
                                icon: _multi
                                    ? Icons.close_rounded
                                    : Icons.checklist_rounded,
                                label: _multi
                                    ? _t('إلغاء التحديد', 'Cancel')
                                    : _t('تحديد عدة طلاب', 'Pick several'),
                                active: _multi,
                                onTap: () => setState(() {
                                  _multi = !_multi;
                                  _selected.clear();
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ActionChip(
                                icon: Icons.groups_rounded,
                                label: _t('الصف كله', 'Whole class'),
                                filled: true,
                                onTap: board.students.isEmpty
                                    ? null
                                    : () => _pickSkill([
                                        for (final p in board.students) p.id,
                                      ]),
                              ),
                            ),
                          ],
                        ),
                        if (forgotten.isNotEmpty &&
                            forgotten.length < board.students.length) ...[
                          const SizedBox(height: 10),
                          _ForgottenBanner(
                            pupils: forgotten,
                            days: board.forgottenDays,
                            onTap: (p) => _pickSkill([p.id]),
                            t: _t,
                          ),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    sliver: SliverGrid.count(
                      crossAxisCount: cols,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                      children: [
                        for (final p in board.students)
                          _PupilCard(
                            pupil: p,
                            selected: _selected.contains(p.id),
                            bump: _bump[p.id],
                            floats: [
                              for (final f in _floats)
                                if (f.student == p.id) f,
                            ],
                            onTap: () {
                              if (_multi) {
                                setState(() {
                                  _selected.contains(p.id)
                                      ? _selected.remove(p.id)
                                      : _selected.add(p.id);
                                });
                              } else {
                                _pickSkill([p.id]);
                              }
                            },
                            onLongPress: () => _openPupil(p),
                            t: _t,
                          ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                    sliver: SliverList.list(
                      children: [
                        _RecentCard(
                          recent: board.recent,
                          onUndo: (r) => _undo([r.id]),
                          t: _t,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 15,
                              color: c.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _t(
                                  'التشجيع علني والملاحظة خاصة: الملاحظات السلوكية تُسجَّل من شاشة السلوك ولا تظهر هنا. اضغط مطوّلاً على طالب لعرض إنجازاته.',
                                  'Praise is public, concerns are private: behaviour notes are kept in Behaviour, never here. Long-press a pupil to see their achievements.',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.6,
                                  color: c.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_multi && _selected.isNotEmpty)
              Positioned(
                left: 18,
                right: 18,
                bottom: 16,
                child: Material(
                  color: c.card,
                  elevation: 10,
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.isArabic
                                ? 'المحدد: ${countAr(_selected.length, 'student')}'
                                : '${_selected.length} selected',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => _pickSkill(_selected.toList()),
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 18,
                          ),
                          label: Text(_t('تشجيعهم', 'Encourage')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SectionBar extends StatelessWidget {
  const _SectionBar({
    required this.board,
    required this.onPick,
    required this.t,
  });

  final ClassBoard board;
  final VoidCallback onPick;
  final String Function(String, String) t;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final lesson = board.lessonHere ? board.lesson : null;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: board.sections.length > 1 ? onPick : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.class_rounded, color: c.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  board.groupLabel,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              if (board.sections.length > 1)
                Icon(Icons.unfold_more_rounded, color: c.muted),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            lesson != null
                ? t(
                    'الآن: ${lesson.courseName} · ${lesson.from}–${lesson.to}',
                    'Now: ${lesson.courseName} · ${lesson.from}–${lesson.to}',
                  )
                : t(
                    'لا توجد لك حصة في هذه الشعبة الآن',
                    'No lesson of yours here right now',
                  ),
            style: TextStyle(
              fontSize: 11.5,
              color: lesson != null ? c.success : c.muted,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: t('تشجيع اليوم', 'Praise today'),
                  value: board.today,
                ),
              ),
              Container(width: 1, height: 28, color: c.border),
              Expanded(
                child: _Stat(
                  label: t('نقاط الشعبة هذا الأسبوع', 'Section this week'),
                  value: board.week,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        Num(
          '$value',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: c.fg,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 10.5, color: c.muted)),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bg = filled ? c.primary : (active ? c.primarySoft : c.card);
    final fg = filled ? Colors.white : (active ? c.primary : c.fg);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: filled ? c.primary : c.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ForgottenBanner extends StatelessWidget {
  const _ForgottenBanner({
    required this.pupils,
    required this.days,
    required this.onTap,
    required this.t,
  });

  final List<BoardStudent> pupils;
  final int days;
  final ValueChanged<BoardStudent> onTap;
  final String Function(String, String) t;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.warmSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.warm.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 17, color: c.warmFg),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t(
                    'لم يحصلوا على تشجيع منذ ${countAr(days, 'day')}:',
                    'Not encouraged for $days days:',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: c.warmFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in pupils.take(10))
                GestureDetector(
                  onTap: () => onTap(p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      p.firstName,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                ),
              if (pupils.length > 10)
                Text(
                  t(
                    'و${pupils.length - 10} آخرون',
                    '+${pupils.length - 10} more',
                  ),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PupilCard extends StatelessWidget {
  const _PupilCard({
    required this.pupil,
    required this.selected,
    required this.bump,
    required this.floats,
    required this.onTap,
    required this.onLongPress,
    required this.t,
  });

  final BoardStudent pupil;
  final bool selected;
  final int? bump;
  final List<({int id, String student, String text, Color color})> floats;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final String Function(String, String) t;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: selected ? c.primarySoft : c.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? c.primary : c.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      key: ValueKey(bump),
                      tween: Tween(begin: bump == null ? 1 : 1.18, end: 1),
                      duration: const Duration(milliseconds: 480),
                      curve: Curves.elasticOut,
                      builder: (_, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: RewardAvatar(
                        seed: pupil.id,
                        spec: pupil.avatar,
                        size: 62,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      pupil.firstName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Text(
                      t('المستوى ${pupil.level}', 'Level ${pupil.level}'),
                      style: TextStyle(fontSize: 10, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (pupil.forgotten)
                PositionedDirectional(
                  start: 8,
                  top: 8,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: c.warm,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (pupil.today > 0)
                PositionedDirectional(
                  end: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.success,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Num(
                      '+${pupil.today}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              for (final f in floats)
                Positioned.fill(
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(f.id),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 1200),
                      curve: Curves.easeOut,
                      builder: (_, v, child) => Align(
                        alignment: Alignment(0, -0.2 - v * 1.1),
                        child: Opacity(
                          opacity: (1 - v).clamp(0, 1),
                          child: child,
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: f.color,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          f.text,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({
    required this.recent,
    required this.onUndo,
    required this.t,
  });

  final List<RecentTap> recent;
  final ValueChanged<RecentTap> onUndo;
  final String Function(String, String) t;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('آخر التشجيعات اليوم', "Today's praise"),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            Text(
              t(
                'لا شيء بعد — اضغط على أي طالب لتبدأ.',
                'Nothing yet — tap any pupil to begin.',
              ),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            )
          else
            for (final r in recent)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(r.icon, style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${r.studentName} · ${r.skill}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            '${r.at} · ${r.by}',
                            style: TextStyle(fontSize: 10.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    Num(
                      '+${r.points}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: c.success,
                      ),
                    ),
                    if (r.canUndo)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: t('تراجع', 'Undo'),
                        icon: Icon(
                          Icons.undo_rounded,
                          size: 18,
                          color: c.muted,
                        ),
                        onPressed: () => onUndo(r),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _SkillSheet extends StatelessWidget {
  const _SkillSheet({
    required this.skills,
    required this.one,
    required this.count,
  });

  final List<RewardSkill> skills;
  final BoardStudent? one;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    final title = one != null
        ? (ar ? 'تشجيع ${one!.firstName}' : 'Encourage ${one!.firstName}')
        : (ar
              ? 'تشجيع ${countAr(count, 'student')}'
              : 'Encourage $count pupils');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (one != null) ...[
              RewardAvatar(seed: one!.id, spec: one!.avatar, size: 44),
              const SizedBox(width: 10),
            ],
            Expanded(child: SheetHeader(title: title)),
          ],
        ),
        if (one != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              ar
                  ? 'المستوى ${one!.level} · ${countAr(one!.year, 'point')} هذا العام'
                  : 'Level ${one!.level} · ${one!.year} points this year',
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ),
        const SizedBox(height: 14),
        if (skills.isEmpty)
          Text(
            ar
                ? 'لا توجد مهارات مفعّلة — يضيفها المدير من إعداد التحفيز.'
                : 'No skills enabled — the principal adds them in the rewards setup.',
            style: TextStyle(color: c.muted),
          )
        else
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            childAspectRatio: 0.98,
            children: [
              for (final sk in skills)
                Material(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).pop(sk),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: sk.color.withValues(alpha: 0.45),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(sk.icon, style: const TextStyle(fontSize: 28)),
                          const SizedBox(height: 4),
                          Text(
                            sk.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: sk.color,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Num(
                              '+${sk.points}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
