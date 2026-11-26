import 'dart:convert';

import 'package:flutter/painting.dart';

import '../models/json.dart';
import 'api.dart';

/// التحفيز — the paid rewards add-on. The contract is the web's
/// `src/lib/api/rewards.ts` over `match_schools/api/rewards.py`.
///
/// Points come from what the school already records plus a teacher's taps in
/// class, and never go down. The cup ranks sections, never pupils.
extension RewardsApi on Api {
  /// «الحصة الذكية» for one section; without [group] the server opens the
  /// teacher's current lesson (or their first section).
  Future<ClassBoard> rewardsBoard({String? group}) async => ClassBoard.fromJson(
    asMap(
      await client.get<dynamic>('rewards.board', {'student_group': ?group}),
    ),
  );

  Future<AwardResult> rewardsAward({
    required String group,
    required List<String> students,
    required String skill,
    String? course,
  }) async => AwardResult.fromJson(
    asMap(
      await client.post<dynamic>('rewards.award', {
        'student_group': group,
        'students': jsonEncode(students),
        'skill': skill,
        'course': ?course,
      }),
    ),
  );

  Future<void> rewardsUndo(List<String> entries) =>
      client.post<dynamic>('rewards.undo', {'entries': jsonEncode(entries)});

  /// A pupil's year. A student gets their own; a guardian passes the child.
  Future<RewardProgress> rewardsProgress({String? student}) async =>
      RewardProgress.fromJson(
        asMap(
          await client.get<dynamic>('rewards.progress', {'student': ?student}),
        ),
      );

  Future<RewardCup> rewardsCup({
    String period = 'week',
    String? program,
    String? anchor,
  }) async => RewardCup.fromJson(
    asMap(
      await client.get<dynamic>('rewards.cup', {
        'period': period,
        'program': ?program,
        'anchor': ?anchor,
      }),
    ),
  );

  Future<AvatarSpec> rewardsSaveAvatar(
    AvatarSpec spec, {
    String? student,
  }) async {
    final data = asMap(
      await client.post<dynamic>('rewards.save_avatar', {
        'avatar': jsonEncode(spec.toJson()),
        'student': ?student,
      }),
    );
    return AvatarSpec.maybe(data['avatar']) ?? spec;
  }
}

/// The parts of a pupil's character (see widgets/reward_avatar.dart).
class AvatarSpec {
  const AvatarSpec({
    required this.body,
    required this.eyes,
    required this.mouth,
    required this.bg,
    this.acc = 'none',
  });

  static AvatarSpec? maybe(Object? raw) {
    final j = raw is String
        ? (() {
            try {
              return asMap(jsonDecode(raw));
            } catch (_) {
              return <String, dynamic>{};
            }
          })()
        : asMap(raw);
    if (j.isEmpty) return null;
    return AvatarSpec(
      body: j.integer('body'),
      eyes: j.integer('eyes'),
      mouth: j.integer('mouth'),
      bg: j.integer('bg'),
      acc: j.str('acc', 'none'),
    );
  }

  final int body;
  final int eyes;
  final int mouth;
  final int bg;
  final String acc;

  AvatarSpec copyWith({
    int? body,
    int? eyes,
    int? mouth,
    int? bg,
    String? acc,
  }) => AvatarSpec(
    body: body ?? this.body,
    eyes: eyes ?? this.eyes,
    mouth: mouth ?? this.mouth,
    bg: bg ?? this.bg,
    acc: acc ?? this.acc,
  );

  Map<String, dynamic> toJson() => {
    'body': body,
    'eyes': eyes,
    'mouth': mouth,
    'bg': bg,
    'acc': acc,
  };

  @override
  bool operator ==(Object other) =>
      other is AvatarSpec &&
      other.body == body &&
      other.eyes == eyes &&
      other.mouth == mouth &&
      other.bg == bg &&
      other.acc == acc;

  @override
  int get hashCode => Object.hash(body, eyes, mouth, bg, acc);
}

Color _hex(String value, Color fallback) {
  final v = value.replaceFirst('#', '');
  final n = int.tryParse(v.length == 6 ? 'ff$v' : v, radix: 16);
  return n == null ? fallback : Color(n);
}

class RewardSkill {
  const RewardSkill({
    required this.code,
    required this.title,
    required this.icon,
    required this.color,
    required this.points,
  });

  factory RewardSkill.fromJson(Map<String, dynamic> j) => RewardSkill(
    code: j.str('code'),
    title: j.str('title'),
    icon: j.str('icon', '⭐'),
    color: _hex(j.str('color'), const Color(0xFF2563EB)),
    points: j.integer('points', 1),
  );

  final String code;
  final String title;
  final String icon;
  final Color color;
  final int points;
}

class BoardStudent {
  const BoardStudent({
    required this.id,
    required this.name,
    required this.firstName,
    this.image,
    this.avatar,
    this.today = 0,
    this.year = 0,
    this.level = 1,
    this.lastEncouraged,
    this.forgotten = false,
  });

  factory BoardStudent.fromJson(Map<String, dynamic> j) => BoardStudent(
    id: j.str('id'),
    name: j.str('name'),
    firstName: j.str('firstName', j.str('name')),
    image: j.strOr('image'),
    avatar: AvatarSpec.maybe(j['avatar']),
    today: j.integer('today'),
    year: j.integer('year'),
    level: j.integer('level', 1),
    lastEncouraged: j.strOr('lastEncouraged'),
    forgotten: j.flag('forgotten'),
  );

  final String id;
  final String name;
  final String firstName;
  final String? image;
  final AvatarSpec? avatar;
  final int today;
  final int year;
  final int level;
  final String? lastEncouraged;
  final bool forgotten;
}

class BoardSection {
  const BoardSection({
    required this.id,
    required this.label,
    this.program = '',
    this.students = 0,
    this.current = false,
  });

  factory BoardSection.fromJson(Map<String, dynamic> j) => BoardSection(
    id: j.str('id'),
    label: j.str('label', j.str('id')),
    program: j.str('program'),
    students: j.integer('students'),
    current: j.flag('current'),
  );

  final String id;
  final String label;
  final String program;
  final int students;
  final bool current;
}

class RecentTap {
  const RecentTap({
    required this.id,
    required this.student,
    required this.studentName,
    required this.skill,
    required this.icon,
    required this.points,
    required this.by,
    required this.at,
    required this.canUndo,
  });

  factory RecentTap.fromJson(Map<String, dynamic> j) => RecentTap(
    id: j.str('id'),
    student: j.str('student'),
    studentName: j.str('studentName'),
    skill: j.str('skill'),
    icon: j.str('icon', '⭐'),
    points: j.integer('points'),
    by: j.str('by'),
    at: j.str('at'),
    canUndo: j.flag('canUndo'),
  );

  final String id;
  final String student;
  final String studentName;
  final String skill;
  final String icon;
  final int points;
  final String by;
  final String at;
  final bool canUndo;
}

class ClassLesson {
  const ClassLesson({
    required this.group,
    required this.course,
    required this.courseName,
    required this.from,
    required this.to,
  });

  static ClassLesson? maybe(Object? raw) {
    final j = asMap(raw);
    if (j.isEmpty) return null;
    return ClassLesson(
      group: j.str('group'),
      course: j.str('course'),
      courseName: j.str('courseName', j.str('course')),
      from: j.str('from'),
      to: j.str('to'),
    );
  }

  final String group;
  final String course;
  final String courseName;
  final String from;
  final String to;
}

class ClassBoard {
  const ClassBoard({
    required this.sections,
    required this.students,
    required this.recent,
    required this.skills,
    this.lesson,
    this.groupId,
    this.groupLabel = '',
    this.today = 0,
    this.week = 0,
    this.cap = 15,
    this.forgottenDays = 14,
  });

  factory ClassBoard.fromJson(Map<String, dynamic> j) {
    final group = j.obj('group');
    final totals = j.obj('totals');
    return ClassBoard(
      sections: j.objs('sections').map(BoardSection.fromJson).toList(),
      students: j.objs('students').map(BoardStudent.fromJson).toList(),
      recent: j.objs('recent').map(RecentTap.fromJson).toList(),
      skills: j.objs('skills').map(RewardSkill.fromJson).toList(),
      lesson: ClassLesson.maybe(j['lesson']),
      groupId: group.strOr('id'),
      groupLabel: group.str('label', group.str('id')),
      today: totals.integer('today'),
      week: totals.integer('week'),
      cap: j.integer('cap', 15),
      forgottenDays: j.integer('forgottenDays', 14),
    );
  }

  final List<BoardSection> sections;
  final List<BoardStudent> students;
  final List<RecentTap> recent;
  final List<RewardSkill> skills;
  final ClassLesson? lesson;
  final String? groupId;
  final String groupLabel;
  final int today;
  final int week;
  final int cap;
  final int forgottenDays;

  /// The teacher is in this section's lesson right now.
  bool get lessonHere => lesson != null && lesson!.group == groupId;
}

class AwardResult {
  const AwardResult({required this.awarded, required this.skipped});

  factory AwardResult.fromJson(Map<String, dynamic> j) => AwardResult(
    awarded: [
      for (final a in j.objs('awarded'))
        (
          entry: a.str('entry'),
          student: a.str('student'),
          points: a.integer('points'),
          year: a.integer('year'),
          level: a.integer('level', 1),
        ),
    ],
    skipped: [for (final s in j.objs('skipped')) s.str('student')],
  );

  final List<({String entry, String student, int points, int year, int level})>
  awarded;
  final List<String> skipped;
}

class RewardLevel {
  const RewardLevel({
    required this.level,
    required this.title,
    required this.points,
    required this.floor,
    this.next,
    this.nextTitle,
    this.progress = 0,
  });

  factory RewardLevel.fromJson(Map<String, dynamic> j) => RewardLevel(
    level: j.integer('level', 1),
    title: j.str('title'),
    points: j.integer('points'),
    floor: j.integer('floor'),
    next: j.intOr('next'),
    nextTitle: j.strOr('nextTitle'),
    progress: j.integer('progress'),
  );

  final int level;
  final String title;
  final int points;
  final int floor;
  final int? next;
  final String? nextTitle;

  /// 0..100 towards the next level.
  final int progress;
}

class BadgeTier {
  const BadgeTier({
    required this.code,
    required this.tier,
    required this.tierLabel,
    required this.threshold,
    required this.description,
    required this.earned,
    this.earnedOn,
  });

  static BadgeTier? maybe(Object? raw) {
    final j = asMap(raw);
    return j.isEmpty ? null : BadgeTier.fromJson(j);
  }

  factory BadgeTier.fromJson(Map<String, dynamic> j) => BadgeTier(
    code: j.str('code'),
    tier: j.str('tier', 'Bronze'),
    tierLabel: j.str('tierLabel'),
    threshold: j.integer('threshold'),
    description: j.str('description'),
    earned: j.flag('earned'),
    earnedOn: j.strOr('earnedOn'),
  );

  final String code;

  /// Bronze / Silver / Gold.
  final String tier;
  final String tierLabel;
  final int threshold;
  final String description;
  final bool earned;
  final String? earnedOn;
}

class BadgeFamily {
  const BadgeFamily({
    required this.family,
    required this.title,
    required this.icon,
    required this.tiers,
    required this.value,
    this.best,
    this.next,
    this.progress = 0,
  });

  factory BadgeFamily.fromJson(Map<String, dynamic> j) => BadgeFamily(
    family: j.str('family'),
    title: j.str('title'),
    icon: j.str('icon', '🏅'),
    tiers: j.objs('tiers').map(BadgeTier.fromJson).toList(),
    value: j.integer('value'),
    best: j.strOr('best'),
    next: BadgeTier.maybe(j['next']),
    progress: j.integer('progress'),
  );

  final String family;
  final String title;
  final String icon;
  final List<BadgeTier> tiers;
  final int value;
  final String? best;
  final BadgeTier? next;
  final int progress;
}

class CupRow {
  const CupRow({
    required this.id,
    required this.label,
    this.program = '',
    this.programLabel = '',
    this.students = 0,
    this.points = 0,
    this.average = 0,
    this.rank = 0,
    this.rankInGrade = 0,
    this.mine = false,
    this.of = 0,
  });

  static CupRow? maybe(Object? raw) {
    final j = asMap(raw);
    return j.isEmpty ? null : CupRow.fromJson(j);
  }

  factory CupRow.fromJson(Map<String, dynamic> j) => CupRow(
    id: j.str('id'),
    label: j.str('label', j.str('id')),
    program: j.str('program'),
    programLabel: j.str('programLabel', j.str('program')),
    students: j.integer('students'),
    points: j.integer('points'),
    average: j.dbl('average'),
    rank: j.integer('rank'),
    rankInGrade: j.integer('rankInGrade'),
    mine: j.flag('mine'),
    of: j.integer('of'),
  );

  final String id;
  final String label;
  final String program;
  final String programLabel;
  final int students;
  final int points;
  final double average;
  final int rank;
  final int rankInGrade;
  final bool mine;

  /// Sections in the grade (on a pupil's own cup line).
  final int of;
}

class AccessoryDef {
  const AccessoryDef(this.key, this.level, this.title);

  factory AccessoryDef.fromJson(Map<String, dynamic> j) =>
      AccessoryDef(j.str('key'), j.integer('level', 1), j.str('title'));

  final String key;
  final int level;
  final String title;
}

class RewardHistoryRow {
  const RewardHistoryRow({
    required this.id,
    required this.date,
    required this.points,
    required this.label,
    required this.icon,
    this.by = '',
    this.note = '',
  });

  factory RewardHistoryRow.fromJson(Map<String, dynamic> j) => RewardHistoryRow(
    id: j.str('id'),
    date: j.str('date'),
    points: j.integer('points'),
    label: j.str('label'),
    icon: j.str('icon', '⭐'),
    by: j.str('by'),
    note: j.str('note'),
  );

  final String id;
  final String date;
  final int points;
  final String label;
  final String icon;
  final String by;
  final String note;
}

class RewardProgress {
  const RewardProgress({
    required this.studentId,
    required this.name,
    required this.firstName,
    required this.sectionLabel,
    required this.level,
    required this.levels,
    required this.yearPoints,
    required this.weekPoints,
    required this.todayPoints,
    required this.bySource,
    required this.badges,
    required this.badgeCount,
    required this.streakNow,
    required this.streakBest,
    required this.recent,
    required this.accessories,
    this.avatar,
    this.canEditAvatar = false,
    this.cup,
  });

  factory RewardProgress.fromJson(Map<String, dynamic> j) {
    final st = j.obj('student');
    final pts = j.obj('points');
    final streak = j.obj('streak');
    return RewardProgress(
      studentId: st.str('id'),
      name: st.str('name'),
      firstName: st.str('firstName', st.str('name')),
      sectionLabel: st.str('sectionLabel'),
      avatar: AvatarSpec.maybe(j['avatar']),
      canEditAvatar: j.flag('canEditAvatar'),
      level: RewardLevel.fromJson(j.obj('level')),
      levels: [
        for (final l in j.objs('levels'))
          (
            level: l.integer('level'),
            title: l.str('title'),
            points: l.integer('points'),
          ),
      ],
      yearPoints: pts.integer('year'),
      weekPoints: pts.integer('week'),
      todayPoints: pts.integer('today'),
      bySource: [
        for (final s in j.objs('bySource'))
          (label: s.str('label', s.str('source')), points: s.integer('points')),
      ],
      badges: j.objs('badges').map(BadgeFamily.fromJson).toList(),
      badgeCount: j.integer('badgeCount'),
      streakNow: streak.integer('current'),
      streakBest: streak.integer('best'),
      recent: j.objs('recent').map(RewardHistoryRow.fromJson).toList(),
      cup: CupRow.maybe(j['cup']),
      accessories: j.objs('accessories').map(AccessoryDef.fromJson).toList(),
    );
  }

  final String studentId;
  final String name;
  final String firstName;
  final String sectionLabel;
  final AvatarSpec? avatar;
  final bool canEditAvatar;
  final RewardLevel level;
  final List<({int level, String title, int points})> levels;
  final int yearPoints;
  final int weekPoints;
  final int todayPoints;
  final List<({String label, int points})> bySource;
  final List<BadgeFamily> badges;
  final int badgeCount;
  final int streakNow;
  final int streakBest;
  final List<RewardHistoryRow> recent;
  final CupRow? cup;
  final List<AccessoryDef> accessories;
}

class RewardCup {
  const RewardCup({
    required this.period,
    required this.from,
    required this.to,
    required this.programs,
    required this.sections,
  });

  factory RewardCup.fromJson(Map<String, dynamic> j) => RewardCup(
    period: j.str('period', 'week'),
    from: j.str('from'),
    to: j.str('to'),
    programs: [
      for (final p in j.objs('programs'))
        (id: p.str('id'), label: p.str('label', p.str('id'))),
    ],
    sections: j.objs('sections').map(CupRow.fromJson).toList(),
  );

  final String period;
  final String from;
  final String to;
  final List<({String id, String label})> programs;
  final List<CupRow> sections;
}

/// An Arabic count that agrees with its number — the rule of `count_ar` in
/// match_schools/rewards.py and `countAr` in the web.
String countAr(int n, String noun) {
  const nouns = {
    'day': ['يوم واحد', 'يومان', 'أيام', 'يوماً', 'يوم'],
    'student': ['طالب واحد', 'طالبان', 'طلاب', 'طالباً', 'طالب'],
    'point': ['نقطة واحدة', 'نقطتان', 'نقاط', 'نقطة', 'نقطة'],
    'badge': ['وسام واحد', 'وسامان', 'أوسمة', 'وساماً', 'وسام'],
  };
  final f = nouns[noun]!;
  if (n == 1) return f[0];
  if (n == 2) return f[1];
  final tail = n % 100;
  if (tail >= 3 && tail <= 10) return '$n ${f[2]}';
  if (n >= 100 && tail <= 2) return '$n ${f[4]}';
  return '$n ${f[3]}';
}
