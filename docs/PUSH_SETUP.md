# تشغيل إشعارات الدفع (FCM)

كل شيء في التطبيق والخادم جاهز. تبقّت خطوة واحدة لا يمكن إتمامها إلا من
حسابك على Firebase: **مفتاح حساب الخدمة**.

`google-services.json` الذي زوّدتَنا به هو إعداد **العميل** — يخبر التطبيق
بأي مشروع يتصل، ولا يحمل أي صلاحية إرسال. الإرسال من الخادم يحتاج مفتاحاً
منفصلاً.

## ١) تنزيل المفتاح

Firebase Console → المشروع `matcheducationmobile` →
⚙️ Project settings → تبويب **Service accounts** →
**Generate new private key** → سيُنزَّل ملف JSON.

## ٢) وضعه على الخادم

```bash
scp fcm.json frappe@62.84.179.155:/home/frappe/frappe-bench/sites/fcm.json
ssh frappe@62.84.179.155 'chmod 600 /home/frappe/frappe-bench/sites/fcm.json'
```

ضعه في `sites/` لا داخل مجلد موقع بعينه، ليخدم الموقعين معاً.

## ٣) الإشارة إليه في إعداد كل موقع

```bash
cd /home/frappe/frappe-bench
bench --site test3.matchprosys.com set-config fcm_service_account /home/frappe/frappe-bench/sites/fcm.json
bench --site sis.matchprosys.com  set-config fcm_service_account /home/frappe/frappe-bench/sites/fcm.json
sudo supervisorctl restart frappe-bench-web: frappe-bench-workers:
```

## ٤) التحقق

```bash
bench --site test3.matchprosys.com console
>>> from match_schools import push
>>> push.is_configured()      # يجب أن تعود True
>>> push.send_to_users(["<بريد مستخدم سجّل دخوله من التطبيق>"], "تجربة", "وصلت")
{'sent': 1, 'failed': 0, 'skipped': 0}
```

`sent: 1` يعني أن الإشعار غادر الخادم ووصل إلى Firebase.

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
