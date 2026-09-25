import 'json.dart';

/// الفترة الدراسية التي يعمل فيها المستخدم، كما يعيدها
/// `academic_context.get_context`.
///
/// الاختيار محفوظ على الخادم لكل مستخدم، فالويب والهاتف يتبعانه معاً. فصلٌ
/// مغلق يُقرأ ولا يُعدَّل — والخادم يرفض الكتابة فيه أصلاً، فالشاشات تعرض
/// السبب بدل أن تترك المعلّم يكتب ثم يُرفض.
class PeriodContext {
  PeriodContext({
    required this.academicYear,
    required this.academicTerm,
    required this.years,
    required this.terms,
    required this.canWrite,
    required this.readOnlyReason,
    required this.today,
    required this.todayIsHoliday,
    required this.todayHolidayReason,
  });

  factory PeriodContext.fromJson(Map<String, dynamic> json) => PeriodContext(
    academicYear: json.strOr('academicYear'),
    academicTerm: json.strOr('academicTerm'),
    years: json.objs('years').map(PeriodYear.fromJson).toList(),
    terms: json.objs('terms').map(PeriodTerm.fromJson).toList(),
    // غياب الحقل يعني خادماً أقدم لا يعرف الإغلاق: نسمح ولا نمنع.
    canWrite: json.containsKey('canWrite') ? json.flag('canWrite') : true,
    readOnlyReason: json.str('readOnlyReason'),
    today: json.strOr('today'),
    todayIsHoliday: json.flag('todayIsHoliday'),
    todayHolidayReason: json.str('todayHolidayReason'),
  );

  final String? academicYear;
  final String? academicTerm;
  final List<PeriodYear> years;
  final List<PeriodTerm> terms;
  final bool canWrite;
  final String readOnlyReason;
  final String? today;
  final bool todayIsHoliday;
  final String todayHolidayReason;

  PeriodTerm? get currentTerm {
    for (final t in terms) {
      if (t.name == academicTerm) return t;
    }
    return null;
  }

  /// "2026-2027 · الفصل الاول" — ما يظهر تحت اسم المستخدم.
  String get label => [
    academicYear,
    currentTerm?.label ?? academicTerm,
  ].whereType<String>().where((v) => v.isNotEmpty).join(' · ');

  List<PeriodTerm> termsOf(String year) =>
      terms.where((t) => t.academicYear == year).toList();
}

class PeriodYear {
  PeriodYear({required this.name, required this.closed, this.from, this.to});

  factory PeriodYear.fromJson(Map<String, dynamic> json) => PeriodYear(
    name: json.str('name'),
    closed: json.flag('closed'),
    from: json.strOr('from'),
    to: json.strOr('to'),
  );

  final String name;
  final bool closed;
  final String? from;
  final String? to;
}

class PeriodTerm {
  PeriodTerm({
    required this.name,
    required this.label,
    required this.academicYear,
    required this.closed,
    this.from,
    this.to,
  });

  factory PeriodTerm.fromJson(Map<String, dynamic> json) => PeriodTerm(
    name: json.str('name'),
    label: json.str('label', json.str('name')),
    academicYear: json.str('academicYear'),
    closed: json.flag('closed'),
    from: json.strOr('from'),
    to: json.strOr('to'),
  );

  final String name;
  final String label;
  final String academicYear;
  final bool closed;
  final String? from;
  final String? to;
}
