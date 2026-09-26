import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/json.dart';

void main() {
  test('grades sort from first to Tawjihi', () {
    expect(
      sortGrades([
        'توجيهي علمي',
        'الصف التاسع',
        'الصف الثاني عشر',
        'الصف الثاني',
        'الصف الحادي عشر',
        'الصف الأول',
        'KG2',
      ]),
      [
        'KG2',
        'الصف الأول',
        'الصف الثاني',
        'الصف التاسع',
        'الصف الحادي عشر',
        'الصف الثاني عشر',
        'توجيهي علمي',
      ],
    );
  });
}
