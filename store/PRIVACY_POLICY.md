# سياسة الخصوصية — Match Education

**مسودة تحتاج مراجعتك قبل النشر.** هذا النص وثيقة قانونية تمثّل شركة Match Systems
أمام المستخدمين وأمام Google؛ راجعه (ويُفضَّل مع مستشار قانوني) قبل رفعه لأي مكان
عام. كل بند فيه مبنيّ على ما وجدته فعلاً في كود التطبيق — لا افتراضات.

يجب أن تكون هذه الصفحة منشورة على رابط عام ثابت (على نطاق تملكه الشركة، مثل
`matchprosys.com/privacy` أو نطاق فرعي) قبل رفع التطبيق — Google يطلب هذا
الرابط في نموذج «أمان البيانات» وفي صفحة التطبيق نفسها.

---

## Privacy Policy — Match Education

**Draft — requires your review before publishing.** This is a legal document on
behalf of Match Systems; have it reviewed (ideally by counsel) before it goes
live anywhere public. Every claim below reflects what the app's code actually
does — nothing assumed.

This page must be hosted at a stable public URL (on a domain the company
controls) before submission — Google requires this link in both the Data
Safety form and the store listing.

---

### من نحن / Who we are

Match Systems built Match Education for schools running the `match_schools`
system. The app connects to **the school's own server** — each school (or
school group) runs its own instance; Match Systems does not operate a shared
backend that pools data across schools.

### البيانات التي يجمعها التطبيق / Data the app collects

| الفئة / Category | التفاصيل / Details |
|---|---|
| هوية الحساب / Account identity | Email or student ID, name, role (admin/secretary/teacher/student/parent) — supplied by the school, used to sign in. |
| الجلسة / Session | A session cookie, stored in the device's encrypted Keystore. Never leaves the device except to the school's own server. |
| البيانات الأكاديمية / Academic records | Timetable, attendance, grades, assignments, exam results, fees, behaviour and evaluation records — as the user's role permits. |
| **بيانات صحية حسّاسة / Health-adjacent data** | The wellbeing/health-file feature stores health-related notes for a student, visible to authorised staff and the student's own guardian. |
| الصور / Photos | The camera may be used to photograph homework for submission, and the gallery to attach files to messages, posts, or print requests. Photos go to the school's own server, never to a third party. |
| الرسائل / Messages | Mail, community posts, and comments the user sends inside the app. |
| رمز الإشعارات / Push token | A Firebase Cloud Messaging registration token, used only to route notifications to this device. |
| القياس الحيوي / Biometric | Fingerprint/face, used only through Android's on-device biometric API to unlock the app locally. **Never transmitted or stored by us** — Android itself never exposes raw biometric data to any app. |

### ما لا يجمعه التطبيق / What it does not do

- No advertising SDK, no ad tracking.
- No analytics SDK beyond Firebase Cloud Messaging (delivery only, not behavioural tracking).
- No sale or sharing of data with unrelated third parties.
- No data collected outside what a signed-in user's own school session returns.

### من يملك البيانات / Who controls the data

The **school** is the data controller: it decides who has an account, what
each role can see, and how long records are kept. Match Systems provides the
software; the school's own server is where the data is stored and processed.

### أطفال ومستخدمون قاصرون / Children and minors

Students using this app may be minors. Accounts are created and managed by
the school, not through open self-registration — a student or guardian does
not sign up independently. **[Needs the school's/company's confirmation:]**
how parental consent is obtained, and the data retention period for a
student's records after they leave the school.

### التواصل / Contact

**[أدخل بريد/عنوان تواصل رسمي هنا قبل النشر]**
**[Insert an official contact email/address here before publishing]**

### آخر تحديث / Last updated

**[تاريخ النشر الفعلي]**
