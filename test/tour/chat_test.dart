// Messages: a new message to people, sections and subjects at once; a
// conversation with its files and a reply; the office reviewing a thread.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/conversation_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _thread = 'K12-MSG-2026-00367';
const _key = 'messaging.conversation?thread=$_thread';

Map<String, dynamic> _withIncoming({bool observing = false}) {
  final conv = teacherLive[_key] as Map<String, dynamic>;
  final first = (conv['messages'] as List).first as Map<String, dynamic>;
  return {
    ...teacherLive,
    _key: {
      ...conv,
      'subject': 'واجب الرياضيات',
      'observing': observing,
      'messages': [
        first,
        {
          'id': 'K12-MSG-2026-00400',
          'sender': 'student12@match-edu.ps',
          'sender_name': 'أحمد العبد الله 12',
          'recipient': 'teacher@match-edu.ps',
          'body': '<p>أرسلت الحل، هل وصل؟</p>',
          'sent_on': '2026-08-06 09:12:44.1',
          'outgoing': false,
          'read': true,
          'files': [
            {'file_url': '/private/files/hal.pdf', 'file_name': 'hal.pdf'},
          ],
        },
      ],
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';
    testWidgets('a message to a section and a colleague ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer();
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const ComposeMessageScreen(), locale: lang),
      );
      await tester.pumpAndSettle();
      expect(server.misses, isEmpty);
      // Nothing picked: nothing is sent.
      await tester.tap(find.text(ar ? 'إرسال' : 'Send'));
      await tester.pumpAndSettle();
      expect(server.posts, isEmpty);
      expect(
        find.text(ar ? 'اختر المستلم أولاً' : 'Choose a recipient first'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text(ar ? 'شُعب' : 'Sections'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الصف الأول - ب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'أشخاص' : 'People'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سكرتارية المدرسة'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputChip, 'الصف الأول - ب'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).at(1),
        'اجتماع أولياء الأمور',
      );
      await tester.enterText(
        find.byType(TextField).at(2),
        'الاجتماع يوم الخميس',
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'chat-compose-$lang');
      await tester.tap(find.text(ar ? 'إرسال (2)' : 'Send (2)'));
      await tester.pumpAndSettle();
      expect(server.posts.single.method, 'messaging.send');
      expect(server.posts.single.body, {
        'body': 'الاجتماع يوم الخميس',
        'recipients': ['secretary@match-edu.ps'],
        'groups': ['الصف الأول - ب'],
        'subject': 'اجتماع أولياء الأمور',
      });
    });

    testWidgets('a conversation, its file, and a reply ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer(fixtures: _withIncoming());
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const ConversationScreen(thread: _thread, title: 'x'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('أحمد العبد الله 12'), findsWidgets);
      expect(find.text('أرسلت الحل، هل وصل؟'), findsOneWidget);
      expect(find.text('hal.pdf'), findsOneWidget);
      expect(find.text('2026-08-06 09:12'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'نعم وصل');
      await tester.pumpAndSettle();
      await shoot(tester, 'chat-thread-$lang');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(server.posts.single.body, {
        'body': 'نعم وصل',
        'recipients': ['student12@match-edu.ps'],
        'thread': _thread,
      });
    });

    testWidgets('the office reads without replying ($lang)', (tester) async {
      phone(tester);
      final server = FakeServer(fixtures: _withIncoming(observing: true));
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          const ConversationScreen(thread: _thread, title: 'x'),
          locale: lang,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'مطالعة إدارية' : 'Admin review'), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsNothing);
      // Both sides are named when reading someone else's thread.
      expect(find.text('معلم تجريبي'), findsOneWidget);
    });
  }
}
