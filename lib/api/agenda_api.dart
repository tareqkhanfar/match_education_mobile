import '../models/json.dart';
import 'api.dart';

/// الأجندة — تقويم المدرسة أحداثاً لكل منها نوع، والنوع يحمل الأثر: عطلة
/// تُغلق اليوم، رحلة تُعلّق حصص الفئة، فترة امتحانات، اجتماع للطاقم فقط.
/// العقد منسوخ من `src/lib/api/agenda.ts` في الويب و`match_schools/api/agenda.py`.
extension AgendaApi on Api {
  /// الأنواع والفئات، وللمكتب الصفوف والشعب التي يمكن أن يُخصَّص لها الحدث.
  Future<AgendaOptions> agendaOptions() async => AgendaOptions.fromJson(
    asMap(await client.get<dynamic>('agenda.options')),
  );

  /// ما يراه هذا الشخص بين تاريخين: أحداثه، والعطل الأسبوعية، والعطل
  /// المسجّلة خارج الأجندة.
  Future<List<AgendaEvent>> agendaEvents({
    required String from,
    required String to,
  }) async {
    final data = asMap(
      await client.get<dynamic>('agenda.events', {
        'date_from': from,
        'date_to': to,
      }),
    );
    return data.objs('events').map(AgendaEvent.fromJson).toList();
  }

  Future<Map<String, dynamic>> saveAgendaEvent(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('agenda.save_event', {'payload': payload}),
  );

  /// يُحذف الحدث، ومعه أيام العطلة التي أضافها لقائمة العطل.
  Future<Map<String, dynamic>> deleteAgendaEvent(String id) async =>
      asMap(await client.post<dynamic>('agenda.delete_event', {'event': id}));
}

/// نوع حدث وأثره على يوم المدرسة (MS Agenda Type).
class AgendaType {
  const AgendaType({
    required this.key,
    required this.label,
    required this.color,
    this.icon = 'calendar',
    this.isActive = true,
    this.closesSchool = false,
    this.noLessons = false,
    this.examPeriod = false,
    this.staffOnly = false,
    this.notify = false,
  });

  factory AgendaType.fromJson(Map<String, dynamic> j) => AgendaType(
    key: j.str('key'),
    label: j.str('label', j.str('key')),
    color: j.str('color', 'gray'),
    icon: j.str('icon', 'calendar'),
    isActive: j.containsKey('isActive') ? j.flag('isActive') : true,
    closesSchool: j.flag('closes_school'),
    noLessons: j.flag('no_lessons'),
    examPeriod: j.flag('exam_period'),
    staffOnly: j.flag('staff_only'),
    notify: j.flag('notify'),
  );

  final String key;
  final String label;
  final String color;
  final String icon;
  final bool isActive;

  /// عطلة: لا حضور ولا حصص ولا امتحانات (تُزامَن مع قائمة العطل).
  final bool closesSchool;

  /// تُعلَّق حصص الفئة المعنية.
  final bool noLessons;
  final bool examPeriod;
  final bool staffOnly;

  /// يرنّ هاتف الفئة عند الإضافة.
  final bool notify;
}

class AgendaChoice {
  const AgendaChoice(this.id, this.label, {this.program = ''});
  final String id;
  final String label;

  /// للشعب: الصف الذي تتبعه.
  final String program;
}

class AgendaOptions {
  const AgendaOptions({
    this.types = const [],
    this.audiences = const [],
    this.canEdit = false,
    this.programs = const [],
    this.groups = const [],
  });

  factory AgendaOptions.fromJson(Map<String, dynamic> j) => AgendaOptions(
    types: j.objs('types').map(AgendaType.fromJson).toList(),
    audiences: [
      for (final a in j.objs('audiences'))
        AgendaChoice(a.str('key'), a.str('label', a.str('key'))),
    ],
    canEdit: j.flag('canEdit'),
    programs: [
      for (final p in j.objs('programs'))
        AgendaChoice(p.str('id'), p.str('label', p.str('id'))),
    ],
    groups: [
      for (final g in j.objs('groups'))
        AgendaChoice(
          g.str('id'),
          g.str('label', g.str('id')),
          program: g.str('program'),
        ),
    ],
  );

  final List<AgendaType> types;
  final List<AgendaChoice> audiences;
  final bool canEdit;
  final List<AgendaChoice> programs;
  final List<AgendaChoice> groups;

  AgendaType? type(String key) {
    for (final t in types) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// حالات الحدث كما يحفظها الخادم.
const agendaConfirmed = 'مؤكد';
const agendaTentative = 'مبدئي';
const agendaCancelled = 'ملغى';

/// شيء على الأجندة: حدث، أو عطلة أسبوعية، أو عطلة سُجّلت خارج الأجندة.
class AgendaEvent {
  const AgendaEvent({
    required this.id,
    this.source = 'event',
    required this.title,
    this.type = '',
    this.typeLabel = '',
    this.color = 'gray',
    this.status = agendaConfirmed,
    required this.from,
    required this.to,
    this.allDay = true,
    this.fromTime = '',
    this.toTime = '',
    this.audience = 'school',
    this.audienceLabel = '',
    this.groups = const [],
    this.programs = const [],
    this.location = '',
    this.description = '',
    this.noLessons = false,
    this.closesSchool = false,
    this.examPeriod = false,
    this.staffOnly = false,
  });

  factory AgendaEvent.fromJson(Map<String, dynamic> j) {
    final from = j.str('from');
    return AgendaEvent(
      id: j.str('id'),
      source: j.str('source', 'event'),
      title: j.str('title'),
      type: j.str('type'),
      typeLabel: j.str('typeLabel', j.str('type')),
      color: j.str('color', 'gray'),
      status: j.str('status', agendaConfirmed),
      from: from,
      to: j.str('to', from),
      allDay: j.containsKey('allDay') ? j.flag('allDay') : true,
      fromTime: j.str('fromTime'),
      toTime: j.str('toTime'),
      audience: j.str('audience', 'school'),
      audienceLabel: j.str('audienceLabel'),
      groups: j.strs('groups'),
      programs: j.strs('programs'),
      location: j.str('location'),
      description: j.str('description'),
      noLessons: j.flag('noLessons'),
      closesSchool: j.flag('closesSchool'),
      examPeriod: j.flag('examPeriod'),
      staffOnly: j.flag('staffOnly'),
    );
  }

  final String id;

  /// event · weekly · holiday.
  final String source;
  final String title;
  final String type;
  final String typeLabel;
  final String color;
  final String status;
  final String from;
  final String to;
  final bool allDay;
  final String fromTime;
  final String toTime;
  final String audience;
  final String audienceLabel;
  final List<String> groups;
  final List<String> programs;
  final String location;
  final String description;
  final bool noLessons;
  final bool closesSchool;
  final bool examPeriod;
  final bool staffOnly;

  bool get isEvent => source == 'event';
  bool get isWeekly => source == 'weekly';
  bool get tentative => status == agendaTentative;

  /// يوم البداية ويوم النهاية، بلا انزياح منطقة زمنية.
  DateTime? get start => _day(from);
  DateTime? get end => _day(to.isEmpty ? from : to) ?? start;

  /// الأيام التي يغطيها (بحدّ أقصى كحدّ الخادم).
  List<DateTime> get days {
    final a = start;
    final b = end;
    if (a == null || b == null) return const [];
    final out = <DateTime>[];
    var d = a;
    for (var i = 0; i < 130 && !d.isAfter(b); i++) {
      out.add(d);
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return out;
  }

  static DateTime? _day(String iso) {
    final p = iso.split('-');
    if (p.length < 3) return null;
    final y = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    final d = int.tryParse(p[2].length > 2 ? p[2].substring(0, 2) : p[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}
