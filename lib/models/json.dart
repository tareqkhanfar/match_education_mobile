/// قراءة آمنة لحمولات الخادم.
///
/// الخادم يعيد المنطقيات أحياناً `0/1` وأحياناً `true/false`، والأرقام
/// أحياناً نصوصاً، والحقول الفارغة `null`. التحويل المباشر (`as String`)
/// ينهار على أي من هذه، فكل شاشات المعلّم تقرأ عبر هذه الدوال.
library;

Map<String, dynamic> asMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Map<String, dynamic>> asMaps(Object? value) => value is List
    ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

List<String> asStrings(Object? value) => value is List
    ? value.where((e) => e != null).map((e) => e.toString()).toList()
    : const <String>[];

double? asDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

int? asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    return int.tryParse(value.trim()) ?? double.tryParse(value.trim())?.round();
  }
  return null;
}

bool asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final v = value.trim().toLowerCase();
    return v == '1' || v == 'true' || v == 'yes';
  }
  return false;
}

String? asStr(Object? value) {
  if (value == null) return null;
  final s = value.toString();
  return s.isEmpty ? null : s;
}

extension JsonRead on Map<String, dynamic> {
  /// نص، أو [fallback] إن غاب أو كان فارغاً.
  String str(String key, [String fallback = '']) =>
      asStr(this[key]) ?? fallback;

  /// نص اختياري: `null` إن غاب أو كان فارغاً.
  String? strOr(String key) => asStr(this[key]);

  double dbl(String key, [double fallback = 0]) =>
      asDouble(this[key]) ?? fallback;
  double? dblOr(String key) => asDouble(this[key]);
  int integer(String key, [int fallback = 0]) => asInt(this[key]) ?? fallback;
  int? intOr(String key) => asInt(this[key]);
  bool flag(String key) => asBool(this[key]);
  Map<String, dynamic> obj(String key) => asMap(this[key]);
  List<Map<String, dynamic>> objs(String key) => asMaps(this[key]);
  List<String> strs(String key) => asStrings(this[key]);
}

/// رقم للعرض: بلا كسور زائدة (`18` لا `18.0`، و`8.5` كما هي).
String fmtNum(num? value, {int digits = 2}) {
  if (value == null) return '—';
  if (value == value.roundToDouble()) return value.round().toString();
  final s = value.toStringAsFixed(digits);
  return s.contains('.')
      ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : s;
}

const _gradeWords = [
  'الأول',
  'الثاني',
  'الثالث',
  'الرابع',
  'الخامس',
  'السادس',
  'السابع',
  'الثامن',
  'التاسع',
  'العاشر',
  'الحادي عشر',
  'الثاني عشر',
];

/// ترتيب الصف في السلّم الدراسي («الصف الثالث» ← 3، «توجيهي» ← 13)؛ ما لا
/// يُعرف يأتي آخراً. الخادم يرتّب الصفوف أبجدياً فيأتي «التاسع» قبل «الثاني».
int gradeRank(String grade) {
  final g = grade.replaceFirst('الصف ', '').trim();
  if (g.startsWith('توجيهي')) return 13;
  // الروضة قبل الأول: KG1 ← -9، KG2 ← -8.
  final kg = RegExp(
    r'^(?:KG|روضة|بستان)\s*(\d*)',
    caseSensitive: false,
  ).firstMatch(g);
  if (kg != null) return -10 + (int.tryParse(kg.group(1)!) ?? 0);
  // «الثاني عشر» قبل «الثاني»: نطابق الأطول أولاً.
  for (var i = _gradeWords.length - 1; i >= 0; i--) {
    if (g == _gradeWords[i] || g.startsWith('${_gradeWords[i]} ')) {
      if (i < 10 && g.contains('عشر')) continue;
      return i + 1;
    }
  }
  final n = RegExp(r'\d+').firstMatch(g);
  return n != null ? int.parse(n.group(0)!) : 99;
}

/// الصفوف مرتّبة من الأول إلى التوجيهي.
List<String> sortGrades(Iterable<String> grades) => [...grades]
  ..sort((a, b) {
    final r = gradeRank(a).compareTo(gradeRank(b));
    return r != 0 ? r : a.compareTo(b);
  });

// لا يبدأ المقطع بعد حرف لاتيني أو رقم أو شرطة، فالمعرّفات مثل
// «ACC-PAY-2026-00049» تبقى كما هي.
final _mixedRun = RegExp('(?<![\u2066\\w-])\\d+(?:[-/:.]\\d+)+(?!\\w)');

extension BidiText on String {
  /// نصّ عربي فيه تواريخ أو سنوات أو أوقات: Flutter يقلب «2026-09-02» إلى
  /// «02-09-2026» داخل سطر عربي، فيُعزل كل مقطع رقمي موصول باتجاه LTR.
  String get bidi => replaceAllMapped(_mixedRun, (m) => '\u2066${m[0]}\u2069');
}
