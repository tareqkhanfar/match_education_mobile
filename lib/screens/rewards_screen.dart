import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../api/rewards_api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';
import '../widgets/kit.dart';
import '../widgets/reward_avatar.dart';

/// التحفيز for everyone, as on the web's `app.rewards.tsx`:
///  • a pupil (or a guardian, for the child picked in the header) sees their
///    year — level, badges, streak, where the points came from — and the
///    section cup;
///  • staff see the cup, and reach one pupil's year from «الحصة الذكية».
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final family = app.role == Role.student || app.role == Role.parent;
    if (!family) return const RewardCupView();
    final ar = context.isArabic;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: _Segmented(
            labels: [
              app.role == Role.student
                  ? (ar ? 'إنجازاتي' : 'My achievements')
                  : (ar ? 'الإنجازات' : 'Achievements'),
              ar ? 'كأس الشعب' : 'Section cup',
            ],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ),
        Expanded(
          child: _tab == 0
              ? RewardProgressView(
                  key: ValueKey(app.viewedStudent),
                  student: app.role == Role.parent ? app.viewedStudent : null,
                )
              : const RewardCupView(),
        ),
      ],
    );
  }
}

const _tierColors = {
  'Bronze': Color(0xFFC27C3E),
  'Silver': Color(0xFF94A3B8),
  'Gold': Color(0xFFEAB308),
};

/// One pupil's year. [student] is null for a student reading their own.
class RewardProgressView extends StatefulWidget {
  const RewardProgressView({super.key, this.student});

  final String? student;

  @override
  State<RewardProgressView> createState() => _RewardProgressViewState();
}

class _RewardProgressViewState extends State<RewardProgressView> {
  late Future<RewardProgress> _future = _load();

  Future<RewardProgress> _load() =>
      context.read<Api>().rewardsProgress(student: widget.student);

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  String _t(String ar, String en) => context.isArabic ? ar : en;

  Future<void> _editAvatar(RewardProgress p) async {
    final saved = await showAppSheet<bool>(
      context,
      child: _AvatarEditor(
        progress: p,
        student: context.read<AppState>().role == Role.student
            ? null
            : p.studentId,
      ),
    );
    if (saved == true) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<RewardProgress>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: const [
              Skeleton(height: 220, radius: 20),
              SizedBox(height: 12),
              Skeleton(height: 160, radius: 20),
            ],
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final p = snap.data!;
        final lvl = p.level;
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            RewardAvatar(
                              seed: p.studentId,
                              spec: p.avatar,
                              size: 96,
                            ),
                            if (p.canEditAvatar)
                              PositionedDirectional(
                                end: -4,
                                bottom: -4,
                                child: Material(
                                  color: c.primary,
                                  shape: CircleBorder(
                                    side: BorderSide(color: c.card, width: 2),
                                  ),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _editAvatar(p),
                                    child: const Padding(
                                      padding: EdgeInsets.all(7),
                                      child: Icon(
                                        Icons.edit_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (p.sectionLabel.isNotEmpty)
                                Text(
                                  p.sectionLabel,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.muted,
                                  ),
                                ),
                              Text(
                                p.name,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: c.fg,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _Chip(
                                    icon: Icons.workspace_premium_rounded,
                                    text: _t(
                                      'المستوى ${lvl.level} · ${lvl.title}',
                                      'Level ${lvl.level} · ${lvl.title}',
                                    ),
                                    tone: Tone.primary,
                                  ),
                                  if (p.streakNow > 0)
                                    _Chip(
                                      icon: Icons.local_fire_department_rounded,
                                      text: _t(
                                        countAr(p.streakNow, 'day'),
                                        '${p.streakNow} days',
                                      ),
                                      tone: Tone.warm,
                                    ),
                                  _Chip(
                                    icon: Icons.military_tech_rounded,
                                    text: p.badgeCount == 0
                                        ? _t('لا أوسمة بعد', 'No badges yet')
                                        : _t(
                                            countAr(p.badgeCount, 'badge'),
                                            '${p.badgeCount} badges',
                                          ),
                                    tone: Tone.muted,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Num(
                          '${lvl.points}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: c.fg,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _t('نقطة', 'pts'),
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Text(
                            lvl.next != null
                                ? _t(
                                    'تبقّى ${lvl.next! - lvl.points} للمستوى ${lvl.level + 1} «${lvl.nextTitle ?? ''}»',
                                    '${lvl.next! - lvl.points} to level ${lvl.level + 1}',
                                  )
                                : _t(
                                    'أعلى مستوى هذا العام',
                                    'Top level this year',
                                  ),
                            style: TextStyle(fontSize: 11, color: c.muted),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Meter(
                      value: (lvl.progress.clamp(4, 100)) / 100,
                      color: c.primary,
                      height: 10,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _MiniStat(
                            label: _t('اليوم', 'Today'),
                            value: '${p.todayPoints}',
                          ),
                        ),
                        Expanded(
                          child: _MiniStat(
                            label: _t('هذا الأسبوع', 'This week'),
                            value: '${p.weekPoints}',
                          ),
                        ),
                        Expanded(
                          child: _MiniStat(
                            label: _t('أفضل سلسلة حضور', 'Best streak'),
                            value: '${p.streakBest}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _LevelPath(levels: p.levels, current: lvl.level),
                  ],
                ),
              ),
              if (p.cup != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.emoji_events_rounded, color: c.primary),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _t(
                            'شعبة ${p.cup!.label} في المركز ${p.cup!.rankInGrade} من ${p.cup!.of} بين شعب الصف هذا الأسبوع — متوسط ${fmtAvg(p.cup!.average)} للطالب',
                            '${p.cup!.label} is #${p.cup!.rankInGrade} of ${p.cup!.of} in the grade this week — ${fmtAvg(p.cup!.average)} per pupil',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.6,
                            color: c.fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t('الأوسمة', 'Badges'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Text(
                      _t(
                        'لكل وسام ثلاث درجات: برونزي، فضي، ذهبي',
                        'Each badge has bronze, silver and gold',
                      ),
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, box) {
                        final cols = box.maxWidth >= 520 ? 4 : 3;
                        return GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: cols,
                          mainAxisSpacing: 9,
                          crossAxisSpacing: 9,
                          childAspectRatio: 0.72,
                          children: [
                            for (final b in p.badges) _BadgeTile(badge: b),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (p.bySource.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('من أين جاءت النقاط', 'Where the points came from'),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final src in p.bySource) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                src.label,
                                style: TextStyle(fontSize: 12.5, color: c.fg),
                              ),
                            ),
                            Num(
                              '${src.points}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Meter(
                          value:
                              src.points /
                              (p.bySource.first.points == 0
                                  ? 1
                                  : p.bySource.first.points),
                          color: c.primary,
                          height: 7,
                        ),
                        const SizedBox(height: 9),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t('آخر النقاط', 'Latest points'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (p.recent.isEmpty)
                      Text(
                        _t('لا شيء بعد.', 'Nothing yet.'),
                        style: TextStyle(color: c.muted),
                      )
                    else
                      for (final r in p.recent)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: c.secondary,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  r.icon,
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.fg,
                                      ),
                                    ),
                                    Text(
                                      [
                                        r.date.replaceAll('-', '/'),
                                        r.by,
                                        r.note,
                                      ].where((x) => x.isNotEmpty).join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Num(
                                '+${r.points}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: c.success,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String fmtAvg(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, required this.tone});

  final IconData icon;
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.c.tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        Num(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: c.fg,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: c.muted),
        ),
      ],
    );
  }
}

class _LevelPath extends StatelessWidget {
  const _LevelPath({required this.levels, required this.current});

  final List<({int level, String title, int points})> levels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: levels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final l = levels[i];
          final done = l.level < current;
          final here = l.level == current;
          return SizedBox(
            width: 54,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? c.primary : c.card,
                    border: Border.all(
                      color: done || here ? c.primary : c.border,
                      width: here ? 3 : 2,
                    ),
                  ),
                  child: Num(
                    '${l.level}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: done ? Colors.white : (here ? c.primary : c.muted),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  l.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: here ? FontWeight.w800 : FontWeight.w500,
                    color: here ? c.fg : c.muted,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});

  final BadgeFamily badge;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    final ring = badge.best != null ? _tierColors[badge.best] : null;
    final next = badge.next;
    return GestureDetector(
      onTap: () => showAppSheet<void>(
        context,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: '${badge.icon}  ${badge.title}'),
            const SizedBox(height: 12),
            for (final t in badge.tiers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  t.earned
                      ? Icons.verified_rounded
                      : Icons.lock_outline_rounded,
                  color: t.earned ? _tierColors[t.tier] : c.muted,
                ),
                title: Text(
                  t.tierLabel,
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                ),
                subtitle: Text(
                  t.earned && t.earnedOn != null
                      ? '${t.description} — ${t.earnedOn!.replaceAll('-', '/')}'
                      : t.description,
                  style: TextStyle(color: c.muted),
                ),
              ),
          ],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ring?.withValues(alpha: 0.6) ?? c.border,
            width: ring != null ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ring?.withValues(alpha: 0.15) ?? c.secondary,
                border: ring != null
                    ? Border.all(color: ring, width: 2.5)
                    : null,
              ),
              child: Opacity(
                opacity: ring != null ? 1 : 0.35,
                child: Text(badge.icon, style: const TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              badge.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final t in badge.tiers)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.earned ? _tierColors[t.tier] : c.border,
                    ),
                  ),
              ],
            ),
            const Spacer(),
            if (next != null) ...[
              Meter(
                value: badge.progress / 100,
                color: _tierColors[next.tier] ?? c.primary,
                height: 5,
              ),
              const SizedBox(height: 3),
              Num(
                '${badge.value.clamp(0, next.threshold)}/${next.threshold}',
                style: TextStyle(fontSize: 10, color: c.muted),
              ),
            ] else
              Text(
                ar ? 'اكتمل الذهبي ✨' : 'Gold done ✨',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: _tierColors['Gold'],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AvatarEditor extends StatefulWidget {
  const _AvatarEditor({required this.progress, this.student});

  final RewardProgress progress;
  final String? student;

  @override
  State<_AvatarEditor> createState() => _AvatarEditorState();
}

class _AvatarEditorState extends State<_AvatarEditor> {
  late AvatarSpec _spec =
      widget.progress.avatar ?? defaultAvatar(widget.progress.studentId);
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<Api>().rewardsSaveAvatar(
        _spec,
        student: widget.student,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    final level = widget.progress.level.level;
    Widget part(String label, List<Widget> items) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 7, runSpacing: 7, children: items),
        ],
      ),
    );
    Widget swatch(Color color, bool on, VoidCallback tap) => GestureDetector(
      onTap: tap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: on ? c.fg : Colors.transparent, width: 2.5),
        ),
      ),
    );
    Widget tile(AvatarSpec spec, bool on, VoidCallback? tap, {int? lockedAt}) =>
        GestureDetector(
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: on ? c.primarySoft : c.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? c.primary : c.border, width: 2),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                RewardAvatar(seed: '', spec: spec, size: 42, bare: true),
                if (lockedAt != null)
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.card.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded, size: 13, color: c.muted),
                        Num(
                          '$lockedAt',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: ar ? 'شخصيتي' : 'My character'),
          const SizedBox(height: 10),
          Center(
            child: RewardAvatar(
              seed: widget.progress.studentId,
              spec: _spec,
              size: 120,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ar
                ? 'القطع المقفلة تُفتح كلما ارتفع المستوى.'
                : 'Locked pieces open as the level rises.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: c.muted),
          ),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  part(ar ? 'اللون' : 'Colour', [
                    for (var i = 0; i < avatarBodyColors.length; i++)
                      swatch(
                        avatarBodyColors[i],
                        _spec.body == i,
                        () => setState(() => _spec = _spec.copyWith(body: i)),
                      ),
                  ]),
                  part(ar ? 'العيون' : 'Eyes', [
                    for (var i = 0; i < 6; i++)
                      tile(
                        _spec.copyWith(eyes: i, acc: 'none'),
                        _spec.eyes == i,
                        () => setState(() => _spec = _spec.copyWith(eyes: i)),
                      ),
                  ]),
                  part(ar ? 'الفم' : 'Mouth', [
                    for (var i = 0; i < 6; i++)
                      tile(
                        _spec.copyWith(mouth: i, acc: 'none'),
                        _spec.mouth == i,
                        () => setState(() => _spec = _spec.copyWith(mouth: i)),
                      ),
                  ]),
                  part(ar ? 'الخلفية' : 'Background', [
                    for (var i = 0; i < avatarBackgrounds.length; i++)
                      swatch(
                        avatarBackgrounds[i],
                        _spec.bg == i,
                        () => setState(() => _spec = _spec.copyWith(bg: i)),
                      ),
                  ]),
                  part(ar ? 'الإكسسوار' : 'Accessory', [
                    for (final a in widget.progress.accessories)
                      tile(
                        _spec.copyWith(acc: a.key),
                        _spec.acc == a.key,
                        a.level > level
                            ? null
                            : () => setState(
                                () => _spec = _spec.copyWith(acc: a.key),
                              ),
                        lockedAt: a.level > level ? a.level : null,
                      ),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: ar ? 'حفظ' : 'Save',
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

/// «كأس الشعب»: sections ranked on the average their pupils earned.
class RewardCupView extends StatefulWidget {
  const RewardCupView({super.key});

  @override
  State<RewardCupView> createState() => _RewardCupViewState();
}

class _RewardCupViewState extends State<RewardCupView> {
  String _period = 'week';
  String? _program;
  DateTime _anchor = DateTime.now();
  late Future<RewardCup> _future = _load();

  String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<RewardCup> _load() => context.read<Api>().rewardsCup(
    period: _period,
    program: _program,
    anchor: _period == 'week' ? _iso(_anchor) : null,
  );

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final ar = context.isArabic;
    return FutureBuilder<RewardCup>(
      future: _future,
      builder: (context, snap) {
        final cup = snap.data;
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              _Segmented(
                labels: ar
                    ? const ['الأسبوع', 'الفصل', 'السنة']
                    : const ['Week', 'Term', 'Year'],
                index: const ['week', 'term', 'year'].indexOf(_period),
                onChanged: (i) {
                  _period = const ['week', 'term', 'year'][i];
                  _reload();
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (_period == 'week') ...[
                    IconButton(
                      tooltip: ar ? 'الأسبوع السابق' : 'Previous week',
                      icon: Icon(
                        ar
                            ? Icons.chevron_right_rounded
                            : Icons.chevron_left_rounded,
                      ),
                      onPressed: () {
                        _anchor = _anchor.subtract(const Duration(days: 7));
                        _reload();
                      },
                    ),
                    Expanded(
                      child: Num(
                        cup == null
                            ? '…'
                            : '${cup.from.replaceAll('-', '/')} — ${cup.to.replaceAll('-', '/')}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: ar ? 'الأسبوع التالي' : 'Next week',
                      icon: Icon(
                        ar
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                      ),
                      onPressed: () {
                        _anchor = _anchor.add(const Duration(days: 7));
                        _reload();
                      },
                    ),
                  ] else
                    const Spacer(),
                  if (cup != null && cup.programs.length > 1)
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await showAppSheet<String>(
                          context,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SheetHeader(title: ar ? 'الصف' : 'Grade'),
                              Flexible(
                                child: ListView(
                                  shrinkWrap: true,
                                  children: [
                                    ListTile(
                                      title: Text(
                                        ar ? 'كل الصفوف' : 'All grades',
                                      ),
                                      onTap: () =>
                                          Navigator.of(context).pop(''),
                                    ),
                                    for (final p in cup.programs)
                                      ListTile(
                                        title: Text(p.label),
                                        onTap: () =>
                                            Navigator.of(context).pop(p.id),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                        if (picked != null) {
                          _program = picked.isEmpty ? null : picked;
                          _reload();
                        }
                      },
                      icon: const Icon(Icons.filter_list_rounded, size: 18),
                      label: Text(
                        _program == null
                            ? (ar ? 'كل الصفوف' : 'All grades')
                            : cup.programs
                                      .where((p) => p.id == _program)
                                      .firstOrNull
                                      ?.label ??
                                  _program!,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (snap.connectionState == ConnectionState.waiting &&
                  cup == null)
                const Skeleton(height: 260, radius: 20)
              else if (snap.hasError)
                ErrorView(
                  error: snap.error,
                  title: s.errGeneric,
                  onRetry: _reload,
                )
              else if (cup == null || cup.sections.isEmpty)
                EmptyState(
                  icon: Icons.emoji_events_outlined,
                  title: ar ? 'لا توجد شعب بعد' : 'No sections yet',
                  subtitle: ar
                      ? 'يظهر هنا ترتيب الشعب حين تبدأ النقاط.'
                      : 'The ranking shows once points start.',
                )
              else ...[
                _Podium(rows: cup.sections.take(3).toList()),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      for (final r in cup.sections)
                        Container(
                          color: r.mine ? c.primarySoft : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 28,
                                child: Num(
                                  '${r.rank}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.label,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: c.fg,
                                      ),
                                    ),
                                    Text(
                                      ar
                                          ? '${r.programLabel} · الترتيب في الصف ${r.rankInGrade} · ${countAr(r.students, 'student')}'
                                          : '${r.programLabel} · \u2066#${r.rankInGrade}\u2069 in grade · ${r.students} ${r.students == 1 ? 'pupil' : 'pupils'}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Num(
                                    fmtAvg(r.average),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: c.fg,
                                    ),
                                  ),
                                  Text(
                                    ar ? 'للطالب' : 'per pupil',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: c.muted,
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
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.rows});

  final List<CupRow> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final order = [
      if (rows.length > 1) rows[1],
      if (rows.isNotEmpty) rows[0],
      if (rows.length > 2) rows[2],
    ];
    const heights = {1: 96.0, 2: 74.0, 3: 56.0};
    const medals = {1: '🥇', 2: '🥈', 3: '🥉'};
    const colors = {
      1: Color(0xFFEAB308),
      2: Color(0xFF94A3B8),
      3: Color(0xFFC27C3E),
    };
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final r in order)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Text(
                      medals[r.rank] ?? '🏅',
                      style: const TextStyle(fontSize: 24),
                    ),
                    Text(
                      r.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Num(
                      fmtAvg(r.average),
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: heights[r.rank] ?? 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors[r.rank] ?? c.secondary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(14),
                        ),
                      ),
                      child: Num(
                        '${r.rank}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? c.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: i == index ? Colors.white : c.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The pupil's year at a glance on the home screen. Nothing is drawn, and
/// nothing asked, while the school does not have the add-on.
class RewardsHomeCard extends StatefulWidget {
  const RewardsHomeCard({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  State<RewardsHomeCard> createState() => _RewardsHomeCardState();
}

class _RewardsHomeCardState extends State<RewardsHomeCard> {
  Future<RewardProgress>? _future;
  String? _for;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.watch<AppState>();
    final on = app.session?.rewards ?? false;
    final who = app.viewedStudent;
    if (!on || (app.role == Role.parent && who == null)) {
      _future = null;
      return;
    }
    if (_future == null || _for != who) {
      _for = who;
      _future = context.read<Api>().rewardsProgress(
        student: app.role == Role.parent ? who : null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _future;
    if (f == null) return const SizedBox.shrink();
    final c = context.c;
    final ar = context.isArabic;
    return FutureBuilder<RewardProgress>(
      future: f,
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        final lvl = p.level;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AppCard(
            onTap: widget.onOpen,
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                RewardAvatar(seed: p.studentId, spec: p.avatar, size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        children: [
                          Text(
                            ar
                                ? 'المستوى ${lvl.level} · ${lvl.title}'
                                : 'Level ${lvl.level} · ${lvl.title}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: c.primary,
                            ),
                          ),
                          if (p.streakNow > 0)
                            Text(
                              '🔥 ${ar ? countAr(p.streakNow, 'day') : '${p.streakNow} days'}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: c.warmFg,
                              ),
                            ),
                          Text(
                            '🏅 ${p.badgeCount == 0 ? (ar ? 'لا أوسمة بعد' : 'No badges yet') : (ar ? countAr(p.badgeCount, 'badge') : '${p.badgeCount} badges')}',
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Meter(
                        value: lvl.progress.clamp(4, 100) / 100,
                        color: c.primary,
                        height: 7,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        lvl.next != null
                            ? (ar
                                  ? '${lvl.points} نقطة — تبقّى ${lvl.next! - lvl.points} للمستوى ${lvl.level + 1}'
                                  : '${lvl.points} pts — ${lvl.next! - lvl.points} to level ${lvl.level + 1}')
                            : (ar
                                  ? '${lvl.points} نقطة — أعلى مستوى'
                                  : '${lvl.points} pts — top level'),
                        style: TextStyle(fontSize: 10.5, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Icon(
                  ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                  color: c.muted,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
