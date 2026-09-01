import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import 'notifications.dart';

/// المهمة الدورية التي تجعل الإشعار يصل والتطبيق مغلق.
///
/// أندرويد لا يشغّل مهمة دورية أكثر من مرة كل خمس عشرة دقيقة، وقد يؤخّرها
/// أكثر حين يكون الجهاز في وضع التوفير أو الشاشة مطفأة طويلاً. هذا سقف النظام
/// لا خيارنا: الإشعار الفوري لحظة الإرسال يحتاج FCM.
///
/// اخترنا خمس عشرة دقيقة — أقصر ما يقبله النظام — لأن رسالة من المدرسة تُقرأ
/// خلال ربع ساعة مقبولة، وأطول من ذلك يجعل الميزة بلا معنى.
@pragma('vm:entry-point')
void _dispatcher() {
  Workmanager().executeTask((task, input) async {
    await Notifications.pollAndNotify();
    return true;
  });
}

class BackgroundPoll {
  BackgroundPoll._();

  static const _task = 'match-edu-poll';
  static const _unique = 'match-edu-poll-periodic';

  static Future<void> start() async {
    // ويب وسطح المكتب لا مهام دورية فيهما، ومحاولة التسجيل ترمي.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Workmanager().initialize(_dispatcher);
      await Workmanager().registerPeriodicTask(
        _unique,
        _task,
        frequency: const Duration(minutes: 15),
        // بلا شبكة لا فائدة من الاستيقاظ؛ وتأجيل المهمة أرخص من طلب فاشل.
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (e) {
      // فشل تسجيل المهمة لا يمنع التطبيق من العمل: تبقى الإشعارات تُجلب
      // عند فتح التطبيق.
      debugPrint('BackgroundPoll: $e');
    }
  }

  static Future<void> stop() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Workmanager().cancelByUniqueName(_unique);
    } catch (_) {
      // لا شيء يُفعل حيال فشل الإلغاء.
    }
  }
}
