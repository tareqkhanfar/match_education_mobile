import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../api/api.dart';
import 'notifications.dart';

/// معالج الرسائل والتطبيق مغلق تماماً.
///
/// يعمل في عزلة Dart منفصلة لا حالة تطبيق فيها ولا شجرة ودجات، فكل ما يحتاجه
/// يُهيَّأ هنا من جديد. لا بدّ أن يكون دالة عليا موسومة بـ `vm:entry-point`،
/// وإلا لم يجدها المحرّك عند الإيقاظ.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  // رسالة تحمل كتلة notification يعرضها أندرويد بنفسه في شريط الإشعارات،
  // فعرضها هنا مرّة أخرى يُنتج إشعارين متطابقين. لا نتدخّل إلا في الرسائل
  // التي تحمل بيانات فقط.
  if (message.notification != null) return;
  await Firebase.initializeApp();
  await Notifications.init();
  await Notifications.showRemote(message.data, message.notification);
}

/// الإشعار الفوري عبر Firebase Cloud Messaging.
///
/// هذه الطبقة هي المسار الأول للإشعارات: تصل في ثانية لا في ربع ساعة، وتعمل
/// والتطبيق مغلق. المهمة الدورية في [BackgroundPoll] تبقى شبكة أمان لمن رفض
/// إذن الإشعارات أو تعطّلت خدمات Google على جهازه — وهو أمر شائع في أجهزة
/// تُباع دون Google Play.
class Push {
  Push._();

  static bool _ready = false;

  /// تهيئة Firebase وتسجيل الجهاز.
  ///
  /// الفشل لا يُسقط التطبيق: جهاز بلا خدمات Google يبقى يعمل، ويتلقّى إشعاراته
  /// من الاستطلاع الدوري بدلاً من الدفع.
  static Future<void> init(Api api) async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);

      final messaging = FirebaseMessaging.instance;
      // الإذن نفسه الذي تطلبه الإشعارات المحلية؛ طلبه هنا يغطّي الاثنين.
      await messaging.requestPermission();

      // رسالة تصل والتطبيق مفتوح لا يعرضها النظام تلقائياً، فتُعرض يدوياً —
      // وإلا بدا التطبيق وكأنه لا يتلقّى شيئاً ما دام مفتوحاً.
      FirebaseMessaging.onMessage.listen((m) {
        Notifications.showRemote(m.data, m.notification);
      });

      final token = await messaging.getToken();
      if (token != null) await _register(api, token);

      // الرمز يتغيّر: عند إعادة تثبيت التطبيق، أو مسح بياناته، أو دورياً من
      // Firebase نفسه. بلا هذا يبقى الخادم يرسل إلى رمز ميت.
      messaging.onTokenRefresh.listen((t) => _register(api, t));

      _ready = true;
    } catch (e) {
      debugPrint('Push.init: $e');
    }
  }

  static Future<void> _register(Api api, String token) async {
    try {
      await api.registerDevice(
        token: token,
        platform: defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      );
    } catch (e) {
      // تسجيل فاشل يعني إشعارات دفع لا تصل، لا تطبيقاً معطّلاً.
      debugPrint('Push.register: $e');
    }
  }

  /// يُستدعى عند تسجيل الخروج: الرمز يخصّ الجهاز، والجلسة تخصّ الشخص. تركه
  /// مسجّلاً يعني أن إشعارات المستخدم السابق تصل إلى من يسجّل بعده.
  static Future<void> unregister(Api api) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await api.unregisterDevice(token: token);
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('Push.unregister: $e');
    }
  }
}
