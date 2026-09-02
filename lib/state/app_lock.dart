import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قفل التطبيق بالبصمة أو بصمة الوجه.
///
/// القفل محلّي بحت: لا يحلّ محلّ كلمة المرور ولا يُرسل شيئاً إلى الخادم، بل
/// يحمي جلسة مفتوحة على هاتف يتناوله غير صاحبه. بيانات الطلاب حسّاسة،
/// والجلسة تبقى صالحة اثنتي عشرة ساعة، فهاتف يُترك على طاولة يكشف علامات
/// أبناء الناس وسجلّاتهم.
class AppLock extends ChangeNotifier {
  AppLock._();

  static final AppLock instance = AppLock._();

  static const _enabledKey = 'app_lock_enabled';

  final _auth = LocalAuthentication();

  bool _enabled = false;
  bool _unlocked = false;
  bool _available = false;
  bool _ready = false;
  bool _hasHardware = false;

  /// هل فعّل المستخدم القفل؟
  bool get enabled => _enabled;

  /// هل يدعم الجهاز البصمة أصلاً وسُجّلت عليه؟
  bool get available => _available;

  /// هل المستشعر موجود لكن لم تُسجَّل عليه بصمة بعد؟
  ///
  /// التمييز ضروري: «جهازك لا يدعم البصمة» جوابٌ خاطئ لمن يملك المستشعر ولم
  /// يسجّل بصمته — يقفل عليه الباب بدل أن يدلّه على مفتاحه. أغلب أجهزة
  /// الاختبار عندنا كانت في هذه الحالة بالضبط.
  bool get needsEnrolment => _hasHardware && !_available;

  /// هل انتهت تهيئة الحالة؟ قبلها لا نرسم شاشة القفل حتى لا تومض.
  bool get ready => _ready;

  /// هل يجب حجب الواجهة الآن؟
  bool get locked => _ready && _enabled && _available && !_unlocked;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? false;
      _available = await _probe();
      // قفل مفعّل على جهاز أُزيلت منه البصمة يحبس صاحبه خارج التطبيق بلا
      // مخرج، فنعتبره غير مقفل ونترك الإعداد كما هو ليعود إن أعاد تسجيلها.
      _unlocked = !(_enabled && _available);
    } catch (e) {
      debugPrint('AppLock.load: $e');
      _enabled = false;
      _unlocked = true;
    } finally {
      _ready = true;
      notifyListeners();
    }
  }

  Future<bool> _probe() async {
    try {
      // `canCheckBiometrics` تعني وجود مستشعر، و`getAvailableBiometrics`
      // تعني وجود بصمة مسجّلة عليه فعلاً — وبينهما الفرق كله.
      _hasHardware = await _auth.canCheckBiometrics;
      if (!_hasHardware) {
        // قد يكون القفل بنمط الشاشة متاحاً دون مستشعر حيوي.
        _hasHardware = await _auth.isDeviceSupported();
      }
      if (!_hasHardware) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      _hasHardware = false;
      return false;
    }
  }

  /// إعادة فحص الجهاز.
  ///
  /// تُستدعى كلّما فُتحت شاشة الإعدادات: من قرأ «لم تُسجّل بصمة» يذهب
  /// ليسجّلها ويعود، والفحص المرّة الواحدة عند الإقلاع كان سيُبقي الرسالة
  /// نفسها أمامه حتى يُغلق التطبيق ويفتحه.
  Future<void> refresh() async {
    final was = _available;
    _available = await _probe();
    if (was != _available) notifyListeners();
  }

  /// تفعيل القفل أو إلغاؤه. التفعيل يتطلّب تحقّقاً ناجحاً أولاً — وإلا فعّل
  /// أحدهم قفلاً ببصمة ليست بصمته وحبس صاحب الهاتف.
  Future<bool> setEnabled(bool value, String reason) async {
    if (value) {
      _available = await _probe();
      if (!_available) return false;
      if (!await authenticate(reason)) return false;
    }
    _enabled = value;
    _unlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
    notifyListeners();
    return true;
  }

  Future<bool> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        // نسمح بنمط القفل كبديل: من تتعذّر بصمته لأي سبب — إصبع مبلّل، جرح،
        // مستشعر معطّل — يجب أن يبقى له طريق إلى تطبيقه.
        biometricOnly: false,
        // يبقى الطلب قائماً إن انتقل المستخدم إلى تطبيق البصمة في النظام.
        persistAcrossBackgrounding: true,
      );
      if (ok) {
        _unlocked = true;
        notifyListeners();
      }
      return ok;
    } catch (e) {
      debugPrint('AppLock.authenticate: $e');
      return false;
    }
  }

  /// يُستدعى حين يعود التطبيق من الخلفية.
  void relock() {
    if (!_enabled || !_available) return;
    _unlocked = false;
    notifyListeners();
  }

  /// تسجيل الخروج يُنهي الجلسة، فلا معنى لإبقاء القفل مرفوعاً بعده.
  void reset() {
    _unlocked = !(_enabled && _available);
    notifyListeners();
  }
}
