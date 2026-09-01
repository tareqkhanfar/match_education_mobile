# تشغيل إشعارات الدفع (FCM)

**الحالة: مضبوطة وتعمل على `test3` و`sis` منذ ١ أيلول ٢٠٢٦.**

مفتاح حساب الخدمة مثبَّت على الخادم:

- المسار: `/home/frappe/frappe-bench/sites/fcm.json` بصلاحيات `600`
- الحساب: `firebase-adminsdk-fbsvc@matcheducationmobile.iam.gserviceaccount.com`
- مُشار إليه عبر `fcm_service_account` في إعداد الموقعين

`google-services.json` داخل التطبيق شيء آخر تماماً: إعداد **العميل**، يخبر
التطبيق بأي مشروع يتصل، ولا يحمل أي صلاحية إرسال.

## التحقق أن كل شيء حيّ

```bash
cd /home/frappe/frappe-bench
bench --site test3.matchprosys.com console
>>> from match_schools import push
>>> push.is_configured()
True
>>> creds, project = push._credentials(); push._access_token(creds)[:20]
```

الحصول على رمز وصول يعني أن المصادقة مع Google سليمة. وإرسال إلى رمز جهاز
مختلق يجب أن يعيد `400 INVALID_ARGUMENT` — وهذا بحدّ ذاته دليل نجاح
المصادقة، إذ إن فشلها يظهر `401` أو `403`.

## تبديل المفتاح لاحقاً

Firebase Console ← Project settings ← Service accounts ←
**Generate new private key**، ثم:

```bash
scp fcm.json frappe@62.84.179.155:/home/frappe/frappe-bench/sites/fcm.json
ssh frappe@62.84.179.155 'chmod 600 /home/frappe/frappe-bench/sites/fcm.json'
ssh frappe@62.84.179.155 'echo "..." | sudo -S supervisorctl restart frappe-bench-web: frappe-bench-workers:'
```

لا شيء في الكود يتغيّر — المسار نفسه، والموقعان يقرآن الملف نفسه. بعدها
احذف المفتاح القديم من Firebase Console.

---

## ما يرنّ الهاتف اليوم

| الحدث | القناة | من يصله |
|---|---|---|
| رسالة جديدة (فورية، أو مجدولة عند حلول موعدها) | `messages` | المستلمون عدا المرسل |
| إعلان جديد منشور | `announcements` | حسب جمهور الإعلان |
| تنبيه طالب جديد (غياب، رسوب، رسوم…) | `alerts` | الطالب وأولياء أمره |

- تعديل إعلان قائم **لا** يرنّ مرّة ثانية.
- التنبيه المتكرّر لنفس القاعدة يرنّ مرّة واحدة، عند أول انطباق.
- قبل ضبط المفتاح لا يتعطّل شيء: تبقى الإشعارات داخل التطبيق عبر الاستطلاع
  الدوري كل ١٥ دقيقة، ولا يُرفع أي خطأ.

## من لا يصله إشعار

الإشعار يحتاج **حساب مستخدم مفعّلاً**. عند الفحص على `test3`:

- الطلاب: ٣٤٩ من ٣٥٠ مرتبطون بحساب، لكن **١٥ فقط حساباتهم مفعّلة**.
- المعلمون: **٢ من ١٩** لهم حساب أصلاً؛ الـ١٧ الباقون لا يستطيعون تسجيل
  الدخول بالأساس.
- أولياء الأمور: ٨ من ٨ مفعّلون.

هذه حالة بيانات لا خلل برمجي — من لا يملك حساباً مفعّلاً لا يدخل التطبيق
أصلاً. تفعيل الحسابات يرفع الوصول تلقائياً دون أي تغيير في الكود.
