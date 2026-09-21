# ردّ على رفض Apple — Guideline 2.1 (Information Needed)

يُلصق في App Store Connect داخل خانة **Reply** أسفل رسالة المراجعة،
ويُنسخ الجزء الخاص بالحساب إلى **App Review Information → Notes**.

---

## نص الردّ (انسخه كما هو)

Hello App Review team,

Thank you for the review. Below are the answers to each of your questions.

**1. Demo account and setup**

No setup is required. The app opens on a login screen and connects by default
to our hosted school server. Please sign in with either account:

- Parent account — username: `g1260009` · password: `match@12345`
- Student account — username: `st1270351` · password: `match@2026`

Both accounts are live demo accounts on `https://test3.matchprosys.com` and
contain sample data. No VPN, no hardware, and no additional configuration is
needed. The app's interface defaults to Arabic; English can be selected from
Settings → Language.

**2. Purpose of the app and intended users**

Match Education is a private school-communication app. It is distributed by
schools to the families already enrolled with them. The intended users are
the students of a subscribing school and their parents/guardians. It is not a
general-audience social app and it has no public sign-up: accounts are created
by the school administration in the school's own management system, and the
family receives its credentials from the school.

Inside the app a parent or student can view: timetables, attendance records,
grades and term reports, homework and assignments, school announcements and
the class community feed, appointment requests with teachers, the school photo
gallery, fee statements issued by the school, and private messages exchanged
with school staff.

**3. Is the app restricted to specific users?**

Yes. Access is limited to enrolled students and their guardians at schools
that subscribe to our system. A user cannot register from within the app; the
school provisions every account. This is a business-to-school product sold to
educational institutions.

**4. External services the app connects to**

- The school's own Frappe/ERPNext server (this build points to
  `https://test3.matchprosys.com`), which serves all application data over
  HTTPS. Schools that host their own instance can point the app at their
  server from the settings icon on the login screen.
- Firebase Cloud Messaging — used for push notifications on Android only.
  Push notifications are not enabled in this iOS release.

The app contains no advertising SDKs, no analytics SDKs, no third-party
sign-in, and no in-app purchases or payments of any kind.

**5. Regional differences**

There are none. The app behaves identically in every region; it is offered in
Arabic and English. It is intended for schools in Jordan and the wider Middle
East, but no feature is enabled or disabled based on the user's location.

**6. Regulated industries**

The app does not operate in a regulated industry as defined in Guideline 5.
It does not offer banking or financial services, gambling, medical services,
or telemedicine. Fee information shown in the app is a read-only statement of
the school's own invoices; no payment is collected in the app. Health entries,
where present, are school-nurse notes recorded by the school and shown back to
the child's own guardian.

**7. Account deletion**

The app does not allow account creation, so Guideline 5.1.1(v) account
deletion does not apply. Accounts belong to the school's enrollment records
and are removed by the school administration.

**8. Screen recording**

A screen recording of the full app on a physical iPhone is attached.

Please let us know if anything further is needed.

Best regards,
Match Systems
