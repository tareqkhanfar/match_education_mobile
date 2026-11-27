import '../models/json.dart';
import 'api.dart';

/// مرشّحات تقارير القيادة — نفس الحقول في كل تقرير، وكل تقرير يتجاهل ما لا
/// ينطبق عليه (العلامات تتبع الفصل كله، فالتاريخ لا يغيّرها).
///
/// منسوخة من `ReportFilters` في `src/lib/api/reports.ts` على الويب.
class LeadershipFilters {
  const LeadershipFilters({
    this.dateFrom,
    this.dateTo,
    this.program,
    this.studentGroup,
    this.teacher,
  });

  final String? dateFrom;
  final String? dateTo;
  final String? program;
  final String? studentGroup;
  final String? teacher;

  /// الحقول المضبوطة فقط، كما يرسلها الويب.
  Map<String, String> toParams() => {
    if (dateFrom?.isNotEmpty ?? false) 'date_from': dateFrom!,
    if (dateTo?.isNotEmpty ?? false) 'date_to': dateTo!,
    if (program?.isNotEmpty ?? false) 'program': program!,
    if (studentGroup?.isNotEmpty ?? false) 'student_group': studentGroup!,
    if (teacher?.isNotEmpty ?? false) 'teacher': teacher!,
  };

  /// المرشّحات التي يستعملها [report] فقط — مرشّح لا يستعمله التقرير
  /// يُحذف بدل أن يُتجاهل بصمت.
  LeadershipFilters forReport(LeadershipReport report) => LeadershipFilters(
    dateFrom: report.usesDates ? dateFrom : null,
    dateTo: report.usesDates ? dateTo : null,
    program: report.usesSection ? program : null,
    studentGroup: report.usesSection ? studentGroup : null,
    teacher: report.usesTeacher ? teacher : null,
  );

  /// مفتاح ثابت للتخزين المؤقت في الشاشة.
  String get key {
    final p = toParams();
    final keys = p.keys.toList()..sort();
    return keys.map((k) => '$k=${p[k]}').join('&');
  }

  @override
  bool operator ==(Object other) =>
      other is LeadershipFilters && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// التقارير الستة كما يسمّيها الخادم (`leadership_reports.<method>`).
enum LeadershipReport {
  followUp('teacher_follow_up'),
  prep('weekly_preparation'),
  marks('marks_completion'),
  activity('teacher_activity'),
  duty('duty_cover'),
  attendance('attendance_compliance'),
  logs('class_log_compliance'),
  sections('section_overview'),
  performance('subject_performance'),
  atRisk('students_at_risk');

  const LeadershipReport(this.method);
  final String method;

  /// أيّ المرشّحات يستعملها التقرير — الويب يُخفي الباقي ولا يرسله.
  bool get usesTeacher =>
      this == marks ||
      this == activity ||
      this == duty ||
      this == logs ||
      this == followUp ||
      this == prep ||
      this == performance;
  bool get usesSection =>
      this == marks ||
      this == attendance ||
      this == logs ||
      this == sections ||
      this == followUp ||
      this == prep ||
      this == performance ||
      this == atRisk;
  bool get usesDates => this != marks;
}

/// تقارير القيادة — ما يقرؤه نائب المدير والإدارة: إدخال العلامات، ونشاط
/// المعلمين، والمناوبات والإشغالات، وأخذ الحضور، وسجل الحصص، والشعب.
/// كلها قراءة فقط. الخادم: `match_schools/api/leadership_reports.py`.
extension LeadershipReportsApi on Api {
  Future<Map<String, dynamic>> _lead(
    String method, [
    Map<String, String> params = const {},
  ]) async =>
      asMap(await client.get<dynamic>('leadership_reports.$method', params));

  /// المعلمون والشعب والصفوف للمرشّحات، مع فترة التقرير الافتراضية
  /// (`dateFrom`/`dateTo`: الفصل الحالي حتى اليوم).
  Future<Map<String, dynamic>> leadershipOptions() => _lead('options');

  /// أي تقرير من الستة بالمرشّحات التي تنطبق عليه.
  Future<Map<String, dynamic>> leadershipReport(
    LeadershipReport report, [
    LeadershipFilters filters = const LeadershipFilters(),
  ]) => _lead(report.method, filters.forReport(report).toParams());

  Future<Map<String, dynamic>> marksCompletion([
    LeadershipFilters f = const LeadershipFilters(),
  ]) => leadershipReport(LeadershipReport.marks, f);

  Future<Map<String, dynamic>> teacherActivity([
    LeadershipFilters f = const LeadershipFilters(),
  ]) => leadershipReport(LeadershipReport.activity, f);

  Future<Map<String, dynamic>> dutyCover([
    LeadershipFilters f = const LeadershipFilters(),
  ]) => leadershipReport(LeadershipReport.duty, f);

  Future<Map<String, dynamic>> attendanceCompliance([
    LeadershipFilters f = const LeadershipFilters(),
  ]) => leadershipReport(LeadershipReport.attendance, f);

  Future<Map<String, dynamic>> classLogCompliance([
    LeadershipFilters f = const LeadershipFilters(),
  ]) => leadershipReport(LeadershipReport.logs, f);

  Future<Map<String, dynamic>> sectionOverview([
    LeadershipFilters f = const LeadershipFilters(),
  ]) => leadershipReport(LeadershipReport.sections, f);

  /// ملخص لوحة القيادة: نسبة إدخال العلامات، والالتزام بأخذ الحضور، وأبعد
  /// ثلاثة في كلٍّ منهما.
  Future<Map<String, dynamic>> leadershipSummary({
    String? dateFrom,
    String? dateTo,
  }) => _lead(
    'summary',
    LeadershipFilters(dateFrom: dateFrom, dateTo: dateTo).toParams(),
  );
}
