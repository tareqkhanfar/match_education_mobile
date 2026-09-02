import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// بيانات الدخول المحفوظة على الجهاز.
///
/// تُخزَّن مُعمّاة بمفتاح من Android Keystore (AES-GCM ومفتاحه ملفوف بـ
/// RSA-OAEP، وهو السلوك الافتراضي في الإصدار ١١)، لا في `SharedPreferences`
/// العادية: كلمة المرور في تفضيلات عادية تُقرأ نصّاً صريحاً من أي نسخة
/// احتياطية أو جهاز مفتوح الجذر، وهذه بيانات أولياء أمور وطلاب.
///
/// حتى مع التعمية تبقى كلمة مرور محفوظة أضعف من جلسة قائمة — لذلك الحفظ
/// اختياري بصندوق لا يُعلَّم افتراضياً، ويُمحى فور إلغائه.
class SavedCredentials {
  SavedCredentials._();

  static const _emailKey = 'saved_email';
  static const _passwordKey = 'saved_password';

  // الإعدادات الافتراضية كافية: تعمية Keystore مفعّلة أصلاً، و`resetOnError`
  // تمسح البيانات التالفة تلقائياً بدل أن تُفشل كل قراءة بعدها.
  static const _store = FlutterSecureStorage();

  /// ما هو محفوظ الآن، أو `null` إن لم يُحفظ شيء.
  ///
  /// لا يرفع استثناءً أبداً: جهازٌ تعطّل فيه Keystore — وهو يقع بعد ترقية
  /// نظام أو استعادة نسخة احتياطية — يجب أن يعرض شاشة دخول فارغة، لا أن
  /// يمنع صاحبه من الدخول.
  static Future<({String email, String password})?> read() async {
    try {
      final email = await _store.read(key: _emailKey);
      final password = await _store.read(key: _passwordKey);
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
      await _store.write(key: _emailKey, value: email);
      await _store.write(key: _passwordKey, value: password);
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
      final email = await _store.read(key: _emailKey);
      if (email == null || email.isEmpty) return;
      await _store.write(key: _passwordKey, value: password);
    } catch (e) {
      debugPrint('SavedCredentials.update: $e');
    }
  }

  static Future<void> clear() async {
    try {
      await _store.delete(key: _emailKey);
      await _store.delete(key: _passwordKey);
    } catch (e) {
      debugPrint('SavedCredentials.clear: $e');
    }
  }
}
