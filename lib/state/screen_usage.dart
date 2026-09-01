import 'package:shared_preferences/shared_preferences.dart';

import '../theme/nav.dart';

/// ما يفتحه هذا المستخدم فعلاً، لا ما نظنّ أنه يفتحه.
///
/// قائمة الموبايل تحوي ثمانية وعشرين مدخلاً في مجموعتين — لفّة طويلة بلا طريقة
/// للبحث. الحل الشائع "ثبّت مفضّلتك" يطلب من المستخدم عملاً قبل أن ينتفع، وأكثر
/// الناس لا يفعلونه أبداً. فالترتيب يُبنى من الاستعمال نفسه: كل فتح شاشة يُعدّ،
/// وأكثر ستّ شاشات تظهر في الأعلى.
///
/// العدّ محليّ على الجهاز ولا يُرسل إلى أي مكان: هو تفضيل عرض لا سلوك يُراقَب.
class ScreenUsage {
  ScreenUsage._(this._prefs, this._counts);

  static const _key = 'screen_usage_v1';

  /// كم شاشة تظهر في "الأكثر استخداماً". ستّ تملأ صفّين ولا تزيح المجموعات.
  static const topCount = 6;

  /// أقل عدد فتحات قبل أن تُعتبر الشاشة معتادة. اثنتان تكفيان لتمييز ما يُستعمل
  /// عن ما فُتح مرة بالخطأ.
  static const _minOpens = 2;

  final SharedPreferences _prefs;
  final Map<String, int> _counts;

  static Future<ScreenUsage> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const <String>[];
    final counts = <String, int>{};
    for (final entry in raw) {
      final at = entry.lastIndexOf(':');
      if (at <= 0) continue;
      final n = int.tryParse(entry.substring(at + 1));
      if (n != null) counts[entry.substring(0, at)] = n;
    }
    return ScreenUsage._(prefs, counts);
  }

  void record(AppScreen screen) {
    final id = screen.name;
    _counts[id] = (_counts[id] ?? 0) + 1;
    // القائمة نفسها ليست وجهة، وعدّها يجعلها دائماً في الصدارة.
    _counts.remove(AppScreen.menu.name);
    _save();
  }

  /// أكثر الشاشات استخداماً، الأكثر أولاً.
  List<AppScreen> top({int limit = topCount}) {
    final entries = _counts.entries.where((e) => e.value >= _minOpens).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries
        .map((e) => screenFromName(e.key))
        .whereType<AppScreen>()
        .take(limit)
        .toList();
  }

  void clear() {
    _counts.clear();
    _save();
  }

  void _save() {
    _prefs.setStringList(
      _key,
      _counts.entries.map((e) => '${e.key}:${e.value}').toList(),
    );
  }
}

/// اسم القيمة إلى القيمة. `AppScreen.values.byName` يرمي على اسم مجهول، وهو ما
/// يحدث حين تُحذف شاشة بينما عدّادها ما زال محفوظاً على الجهاز.
AppScreen? screenFromName(String name) {
  for (final s in AppScreen.values) {
    if (s.name == name) return s;
  }
  return null;
}
