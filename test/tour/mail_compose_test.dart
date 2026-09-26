// Composing mail: an audience plus a named person, a copy to guardians,
// who it will reach before sending, and a scheduled send pulled back.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/mail_compose_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('audience, a named person, preview and send ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      server.onPost['mail.preview_recipients'] = (_) => {
        'recipients': [
          {
            'user': 'g1260009@match-edu.ps',
            'name': 'سامر خليل النجار',
            'kind': 'guardian',
            'copy': 'to',
            'enabled': true,
          },
          {
            'user': 'secretary@match-edu.ps',
            'name': 'سكرتارية المدرسة',
            'kind': 'staff',
            'copy': 'to',
            'enabled': true,
          },
        ],
        'total': 2,
        'groups': [
          {'kind': 'guardian', 'label': 'أولياء أمور', 'count': 1},
          {'kind': 'staff', 'label': 'موظفون', 'count': 1},
        ],
        'disabled': 0,
      };
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const MailComposeScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);

      await tester.tap(find.text('أولياء أمور صفوفي'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'سكر');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سكرتارية المدرسة').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(ar ? 'نسخة لأولياء الأمور' : 'Copy the guardians'),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(ar ? 'من سيصله؟' : 'Who will get it?'));
      await tester.pumpAndSettle();
      expect(find.text(ar ? '2 مستلماً' : '2 recipients'), findsOneWidget);
      await shoot(tester, 'mail-preview-$lang');
      final asked = server.posts.last.body['payload'] as Map;
      expect(asked['audience'], 'my_class_guardians');
      expect(asked['to'], ['secretary@match-edu.ps']);
      expect(asked['copy_guardians'], 1);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(fields.evaluate().length - 2), 'اجتماع');
      await tester.enterText(fields.last, 'الاجتماع يوم الخميس');
      await tester.pumpAndSettle();
      await shoot(tester, 'mail-compose-$lang');
      await tester.tap(find.text(ar ? 'إرسال' : 'Send'));
      await tester.pumpAndSettle();
      final sent = server.posts.last;
      expect(sent.method, 'mail.save_message');
      final p = sent.body['payload'] as Map;
      expect(p['subject'], 'اجتماع');
      expect(p['body'], '<p>الاجتماع يوم الخميس</p>');
      expect(p['is_draft'], 0);
      expect(p['to'], ['secretary@match-edu.ps']);
      expect(p['copy_guardians'], 1);
      expect(p.containsKey('scheduled_for'), isFalse);
    });
  }
}
