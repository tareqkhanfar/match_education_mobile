import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/theme/nav.dart';

void main() {
  final data = <String, dynamic>{
    'everything': false,
    'blocks': [
      {
        'id': 'b1',
        'title': 'إغلاق العلامات',
        'message': 'بعد الاجتماع',
        'everything': false,
        'pages': ['/app/record', '/app/exams'],
        'endsOn': '',
      },
    ],
  };

  test('a blocked page closes the screens that show it', () {
    expect(blockOfScreen(data, AppScreen.grades)?['id'], 'b1');
    expect(blockOfScreen(data, AppScreen.marksRecord)?['id'], 'b1');
    expect(blockOfScreen(data, AppScreen.exams)?['id'], 'b1');
    expect(blockOfScreen(data, AppScreen.attendance), isNull);
  });

  test('home, alerts and settings are never closed — even by a whole-site block', () {
    final all = <String, dynamic>{
      'blocks': [
        {'id': 'b2', 'title': 'كامل', 'everything': true, 'pages': <String>[]},
      ],
    };
    expect(blockOfScreen(all, AppScreen.home), isNull);
    expect(blockOfScreen(all, AppScreen.alerts), isNull);
    expect(blockOfScreen(all, AppScreen.settings), isNull);
    expect(blockOfScreen(all, AppScreen.schedule)?['id'], 'b2');
    expect(blockOfScreen(null, AppScreen.schedule), isNull);
  });
}
