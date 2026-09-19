import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../api/logger.dart';
import '../config.dart';

/// إشعارات الجهاز: التنبيهات والإعلانات والرسائل تصل إلى شريط الإشعارات.
///
/// **ما تفعله هذه الطبقة وما لا تفعله.** لا يوجد مشروع Firebase لهذا التطبيق،
/// ودفع الرسائل الفوري (FCM) يحتاج حساباً وملف `google-services.json` لا يملكه
/// إلا صاحب النظام. فالمنفَّذ هنا هو البديل الذي يعمل اليوم بلا حساب خارجي:
/// مهمة دورية تسأل الخادم عن الجديد وتُظهره في شريط الإشعارات.
///
/// عملياً: الإشعار يصل والتطبيق مغلق، لكن ليس في اللحظة نفسها — أندرويد لا
/// يشغّل المهام الدورية أكثر من مرة كل خمس عشرة دقيقة، وقد يؤخّرها أكثر حين
/// يكون الجهاز في وضع التوفير. لإشعار فوري لحظة إرسال الرسالة يلزم FCM، وقد
/// تُركت نقطة الوصل جاهزة لذلك في [registerPushToken].
class Notifications {
  Notifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// قناة واحدة لكل نوع، ليتحكّم المستخدم بها من إعدادات النظام: قد يريد
  /// أصوات الرسائل ويكتفي بالصمت للإعلانات.
  static const _channels = <String, ({String name, String description})>{
    'messages': (name: 'المراسلات', description: 'رسائل جديدة في صندوقك'),
    'alerts': (name: 'التنبيهات', description: 'تنبيهات وإنذارات تخصّك'),
    'announcements': (name: 'الإعلانات', description: 'إعلانات المدرسة'),
    'general': (name: 'عام', description: 'إشعارات أخرى'),
  };

  static const _seenKey = 'notified_ids_v1';

  /// كم معرّفاً نتذكّر. الغرض ألّا يتكرّر الإشعار نفسه، ومئتان تغطّي أسابيع
  /// دون أن تُثقل التخزين.
  static const _seenCap = 200;

  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    const android = AndroidInitializationSettings('@drawable/ic_notification');
    // بلا إعدادات iOS ترمي المكتبة استثناءً صريحاً، و`init` تُستدعى في
    // `main` قبل رسم أي شاشة — فيعلق التطبيق على شاشة البداية. الإذن نفسه
    // لا يُطلب هنا: يطلبه `Push.init` بعد الدخول، لا عند أول تشغيل.
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: darwin);
    try {
      await _plugin.initialize(settings: settings);
    } catch (e) {
      // إشعارات معطّلة أهون من تطبيق لا يفتح.
      debugPrint('Notifications.init: $e');
      return;
    }

    final android_ = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final entry in _channels.entries) {
      await android_?.createNotificationChannel(
        AndroidNotificationChannel(
          entry.key,
          entry.value.name,
          description: entry.value.description,
          importance: Importance.high,
        ),
      );
    }
    _ready = true;
  }

  /// إذن الإشعارات مطلوب صراحةً من أندرويد ١٣ فصاعداً.
  ///
  /// يُطلب بعد أن يرى المستخدم التطبيق لا عند أول تشغيل: طلب إذن قبل أن يُفهم
  /// لماذا هو أسرع طريق إلى الرفض.
  static Future<bool> requestPermission() async {
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  static Future<bool> enabled() async {
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// إظهار إشعار واحد إن لم يسبق إظهاره.
  ///
  /// المعرّف يأتي من الخادم ويبقى ثابتاً للعنصر نفسه، فإعادة الاستطلاع لا
  /// تُعيد إشعار ما رآه المستخدم.
  static Future<bool> show({
    required String id,
    required String title,
    required String body,
    String channel = 'general',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getStringList(_seenKey) ?? <String>[];
    if (seen.contains(id)) return false;

    await init();
    final spec = _channels[channel] ?? _channels['general']!;
    await _plugin.show(
      id: id.hashCode & 0x7fffffff,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          spec.name,
          channelDescription: spec.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        // الإشعار يظهر شريطاً حتى والتطبيق مفتوح، كما على أندرويد.
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
      ),
      payload: id,
    );

    seen.add(id);
    if (seen.length > _seenCap) {
      seen.removeRange(0, seen.length - _seenCap);
    }
    await prefs.setStringList(_seenKey, seen);
    return true;
  }

  /// سؤال الخادم عن الجديد وإظهاره.
  ///
  /// تُستدعى من المهمة الخلفية ومن فتح التطبيق. تبني عميلها بنفسها لأن المهمة
  /// الخلفية تعمل في عزلة Dart أخرى لا وجود فيها لحالة التطبيق.
  static Future<int> pollAndNotify() async {
    try {
      // العزلة الخلفية لا حالة تطبيق فيها، فالعميل يُبنى هنا من نفس ما حُفظ
      // على الجهاز: عنوان الخادم وكعكة الجلسة.
      final prefs = await SharedPreferences.getInstance();
      final base = prefs.getString('match-edu-server-url') ?? kApiBase;
      final client = ApiClient(baseUrl: base, logger: ApiLogger());
      await client.restore();
      if (!client.hasSession) return 0;

      final data = await client.get<Map<String, dynamic>>(
        'notifications.feed',
        const {'limit': 20, 'unread_only': 1},
      );
      final items = (data['items'] as List?) ?? const [];

      var shown = 0;
      for (final raw in items) {
        final item = raw as Map<String, dynamic>;
        final category = item['category'] as String? ?? '';
        final channel = switch (category) {
          'message' => 'messages',
          'alert' || 'behaviour' || 'fee' => 'alerts',
          'announcement' => 'announcements',
          _ => 'general',
        };
        final ok = await show(
          id: item['id'] as String? ?? jsonEncode(item),
          title: item['title'] as String? ?? '',
          body: item['body'] as String? ?? '',
          channel: channel,
        );
        if (ok) shown++;
      }
      return shown;
    } catch (e) {
      // مهمة خلفية تفشل بصمت: لا شاشة تعرض الخطأ، ورميه يُسقط المهمة كلها.
      debugPrint('pollAndNotify: $e');
      return 0;
    }
  }

  /// عرض رسالة وصلت من Firebase.
  ///
  /// يقرأ الحمولة أولاً ثم كتلة `notification`: الخادم يرسل معرّفاً وقناة في
  /// `data` ليمنع التكرار ويوجّه الإشعار إلى قناته، بينما `notification` هي ما
  /// يعرضه النظام تلقائياً حين يكون التطبيق مغلقاً.
  static Future<void> showRemote(
    Map<String, dynamic> data,
    RemoteNotification? notification,
  ) async {
    final id = data['id'] as String? ?? data['ref'] as String?;
    final title = data['title'] as String? ?? notification?.title ?? '';
    final body = data['body'] as String? ?? notification?.body ?? '';
    if (title.isEmpty && body.isEmpty) return;
    await show(
      id: id ?? '$title|$body',
      title: title,
      body: body,
      channel: data['channel'] as String? ?? 'general',
    );
  }
}
