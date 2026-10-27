import 'package:flutter/foundation.dart';
import '../api/secure_storage.dart';

/// بيانات الدخول المحفوظة على الجهاز.
///
/// تُخزَّن في `EncryptedSharedPreferences` المدعومة بمفتاح من Android
/// Keystore، لا في `SharedPreferences` العادية: كلمة المرور في تفضيلات عادية
/// تُقرأ نصّاً صريحاً من أي نسخة احتياطية أو جهاز مفتوح الجذر، وهذه بيانات
/// أولياء أمور وطلاب.
///
/// حتى مع التعمية تبقى كلمة مرور محفوظة أضعف من جلسة قائمة — لذلك الحفظ
/// اختياري بصندوق لا يُعلَّم افتراضياً، ويُمحى فور إلغائه.
class SavedCredentials {
  SavedCredentials._();

  static const _emailKey = 'saved_email';
  static const _passwordKey = 'saved_password';

  // المخزن الآمن الوحيد في التطبيق (secure_storage.dart): إعداد واحد
  // لكل القيم، ومهلة لكل قراءة، فلا يعلق الإقلاع على مفتاح تالف.

  /// ما هو محفوظ الآن، أو `null` إن لم يُحفظ شيء.
  ///
  /// لا يرفع استثناءً أبداً: جهازٌ تعطّل فيه Keystore — وهو يقع بعد ترقية
  /// نظام أو استعادة نسخة احتياطية — يجب أن يعرض شاشة دخول فارغة، لا أن
  /// يمنع صاحبه من الدخول.
  static Future<({String email, String password})?> read() async {
    try {
      final email = await secureRead(_emailKey);
      final password = await secureRead(_passwordKey);
      if (email == null || password == null) return null;
      if (email.isEmpty || password.isEmpty) return null;
      return (email: email, password: password);
    } catch (e) {
      debugPrint('SavedCredentials.read: $e');
      // مفتاح تالف: امسحه حتى لا يفشل كل إقلاع بعده.
      await clear();
      return null;
    }
  }

  static Future<void> save(String email, String password) async {
    try {
      await secureWrite(_emailKey, email);
      await secureWrite(_passwordKey, password);
    } catch (e) {
      debugPrint('SavedCredentials.save: $e');
    }
  }

  /// تحديث كلمة المرور المحفوظة — إن كان الحفظ مفعّلاً أصلاً.
  ///
  /// لا يُنشئ حفظاً جديداً: من لم يطلب التذكّر لا تُحفظ كلمته لمجرّد أنه
  /// غيّرها.
  static Future<void> updatePasswordIfSaved(String password) async {
    try {
      final email = await secureRead(_emailKey);
      if (email == null || email.isEmpty) return;
      await secureWrite(_passwordKey, password);
    } catch (e) {
      debugPrint('SavedCredentials.update: $e');
    }
  }

  static Future<void> clear() async {
    try {
      await secureDelete(_emailKey);
      await secureDelete(_passwordKey);
    } catch (e) {
      debugPrint('SavedCredentials.clear: $e');
    }
  }
}
