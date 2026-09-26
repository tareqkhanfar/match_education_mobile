import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/json.dart';

void main() {
  test('dates, years and times are isolated; words are left alone', () {
    const lri = '\u2066', pdi = '\u2069';
    expect(
      'توجيهي علمي · 2026-2027 (الفصل الاول)'.bidi,
      'توجيهي علمي · ${lri}2026-2027$pdi (الفصل الاول)',
    );
    expect('2026-09-02 · 08:00'.bidi, '${lri}2026-09-02$pdi · ${lri}08:00$pdi');
    expect('12 طالباً'.bidi, '12 طالباً');
    expect('ACC-PAY-2026-00049'.bidi, 'ACC-PAY-2026-00049');
    // Already isolated: not wrapped twice.
    expect('${lri}2026-09-02$pdi'.bidi, '${lri}2026-09-02$pdi');
  });
}
