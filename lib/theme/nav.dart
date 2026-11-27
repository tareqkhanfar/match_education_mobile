import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';

/// Tabs, menu groups and screen titles, transcribed from the prototype's
/// `TABS`, `MENU_GROUPS` and `SCREEN_META` constants. The prototype in turn
/// took these from the web app's `src/lib/nav.ts`, so the three stay aligned.

/// Every destination the mobile app knows about.
enum AppScreen {
  home,
  schedule,
  attendance,
  grades,
  assignments,
  fees,
  chat,
  alerts,
  quizzes,
  reports,
  wellbeing,
  activities,
  resources,
  surveys,
  certificates,
  people,
  classes,
  admissions,
  admissionRequests,
  transfers,
  coverTable,
  dutyRota,
  exams,
  enrollment,
  finals,
  library,
  transport,
  calendar,
  security,
  mail,
  evaluations,
  periodicEvaluations,
  classLog,
  term,
  marksRecord,
  quarterResults,
  specialistForms,
  appraisal,
  drive,
  subjects,
  teachers,
  guardians,
  appointments,
  comparison,
  classFiles,
  community,
  gallery,
  printRequests,
  help,
  issueAccounts,
  secretaries,
  leadershipReports,
  termReview,
  promotion,
  statement,
  familyFinance,
  rewards,
  classMode,
  weeklyPrep,
  examSchedule,
  invigilation,
  absenceReport,
  profile,
  settings,
  menu,
}

AppScreen? screenFromId(String? id) => switch (id) {
  'home' => AppScreen.home,
  'schedule' => AppScreen.schedule,
  'admission-requests' => AppScreen.admissionRequests,
  'transfers' => AppScreen.transfers,
  'attendance' => AppScreen.attendance,
  'grades' => AppScreen.grades,
  'assignments' => AppScreen.assignments,
  'fees' => AppScreen.fees,
  'chat' => AppScreen.chat,
  'alerts' => AppScreen.alerts,
  'quizzes' => AppScreen.quizzes,
  'reports' => AppScreen.reports,
  'wellbeing' => AppScreen.wellbeing,
  'activities' => AppScreen.activities,
  'resources' => AppScreen.resources,
  'surveys' => AppScreen.surveys,
  'certificates' => AppScreen.certificates,
  'mail' => AppScreen.mail,
  'evaluations' => AppScreen.evaluations,
  'periodic-evaluations' => AppScreen.periodicEvaluations,
  'class-log' => AppScreen.classLog,
  'term' => AppScreen.term,
  'record' => AppScreen.marksRecord,
  'quarter-results' => AppScreen.quarterResults,
  'forms' => AppScreen.specialistForms,
  'appraisal' => AppScreen.appraisal,
  'files' => AppScreen.drive,
  'subjects' => AppScreen.subjects,
  'teachers' => AppScreen.teachers,
  'guardians' => AppScreen.guardians,
  'appointments' => AppScreen.appointments,
  'comparison' => AppScreen.comparison,
  'class-files' => AppScreen.classFiles,
  'community' => AppScreen.community,
  'gallery' => AppScreen.gallery,
  'print-requests' => AppScreen.printRequests,
  'help' => AppScreen.help,
  'issue-accounts' => AppScreen.issueAccounts,
  'secretaries' => AppScreen.secretaries,
  'leadership-reports' => AppScreen.leadershipReports,
  'term-review' => AppScreen.termReview,
  'promotion' => AppScreen.promotion,
  'statement' => AppScreen.statement,
  'family-finance' => AppScreen.familyFinance,
  'rewards' => AppScreen.rewards,
  'class-mode' => AppScreen.classMode,
  'weekly-prep' => AppScreen.weeklyPrep,
  'exam-schedule' => AppScreen.examSchedule,
  'exam-invigilation' => AppScreen.invigilation,
  'absence-report' => AppScreen.absenceReport,
  'menu' => AppScreen.menu,
  _ => null,
};

class TabItem {
  const TabItem(this.screen, this.label, this.icon);
  final AppScreen screen;
  final L label;
  final IconData icon;
}

/// The five bottom tabs per role, in the prototype's order.
const tabsByRole = <Role, List<TabItem>>{
  // الطالب: 22 شاشة، مطابقة لـ nav.ts في الويب صفاً بصف.
  Role.student: [
    TabItem(AppScreen.home, L('الرئيسية', 'Home'), Icons.home_rounded),
    TabItem(
      AppScreen.community,
      L('المجتمع', 'Community'),
      Icons.groups_2_rounded,
    ),
    TabItem(AppScreen.menu, L('القائمة', 'Menu'), Icons.apps_rounded),
    TabItem(AppScreen.grades, L('علاماتي', 'Grades'), Icons.grade_rounded),
    TabItem(
      AppScreen.assignments,
      L('واجباتي', 'Homework'),
      Icons.assignment_rounded,
    ),
    TabItem(AppScreen.mail, L('المراسلات', 'Mail'), Icons.mail_rounded),
  ],
  Role.parent: [
    TabItem(AppScreen.home, L('المتابعة', 'Overview'), Icons.home_rounded),
    TabItem(
      AppScreen.community,
      L('المجتمع', 'Community'),
      Icons.groups_2_rounded,
    ),
    TabItem(AppScreen.menu, L('القائمة', 'Menu'), Icons.apps_rounded),
    TabItem(
      AppScreen.attendance,
      L('الحضور', 'Attendance'),
      Icons.how_to_reg_rounded,
    ),
    TabItem(AppScreen.mail, L('المراسلات', 'Mail'), Icons.mail_rounded),
  ],
  Role.teacher: [
    TabItem(
      AppScreen.community,
      L('المجتمع', 'Community'),
      Icons.groups_2_rounded,
    ),
    TabItem(
      AppScreen.attendance,
      L('الحضور', 'Attendance'),
      Icons.how_to_reg_rounded,
    ),
    TabItem(AppScreen.grades, L('العلامات', 'Grades'), Icons.grade_rounded),
    TabItem(
      AppScreen.assignments,
      L('الواجبات', 'Homework'),
      Icons.assignment_rounded,
    ),
    TabItem(AppScreen.menu, L('القائمة', 'Menu'), Icons.apps_rounded),
  ],
  Role.admin: [
    TabItem(
      AppScreen.home,
      L('اللوحة', 'Dashboard'),
      Icons.space_dashboard_rounded,
    ),
    TabItem(
      AppScreen.reports,
      L('التقارير', 'Reports'),
      Icons.analytics_rounded,
    ),
    TabItem(AppScreen.alerts, L('التنبيهات', 'Alerts'), Icons.warning_rounded),
    TabItem(
      AppScreen.chat,
      L('الإعلانات', 'Announcements'),
      Icons.campaign_rounded,
    ),
    TabItem(AppScreen.menu, L('القائمة', 'Menu'), Icons.apps_rounded),
  ],
  Role.secretary: [
    TabItem(AppScreen.home, L('الرئيسية', 'Home'), Icons.home_rounded),
    TabItem(AppScreen.fees, L('الرسوم', 'Fees'), Icons.payments_rounded),
    TabItem(AppScreen.alerts, L('التنبيهات', 'Alerts'), Icons.warning_rounded),
    TabItem(AppScreen.chat, L('الرسائل', 'Messages'), Icons.chat_rounded),
    TabItem(AppScreen.menu, L('القائمة', 'Menu'), Icons.apps_rounded),
  ],
};

class MenuEntry {
  const MenuEntry(this.label, this.icon, this.screen);
  final L label;
  final IconData icon;

  /// Null means the screen has no backend behind it yet; the UI answers with
  /// the prototype's own "next phase" message rather than a dead tap.
  final AppScreen? screen;
}

class MenuGroup {
  const MenuGroup(this.title, this.icon, this.items);
  final L title;

  /// أيقونة القسم — القائمة تُعرض مطويّة، فرأس القسم هو كل ما يراه المستخدم
  /// أولاً، وأيقونةٌ تُميّزه أسرع في العين من سطر نصّ.
  final IconData icon;
  final List<MenuEntry> items;
}

const menuGroupsByRole = <Role, List<MenuGroup>>{
  // خمس مجموعات صغيرة لا مجموعتان كبيرتان: قائمةٌ من ثمانٍ وعشرين مدخلاً في
  // درجين اسمُهما «دراستي» و«خدماتي» لا تدلّ على شيء، والمستخدم يقرأ الثمانية
  // والعشرين كلها ليجد واحداً. المجموعة هنا موضوعٌ واحد بأربعة إلى ستّة
  // مداخل، فيكفي رأسُها للاستدلال دون فتحه.
  //
  // أمان الحساب وتغيير كلمة المرور واللغة والمظهر انتقلت كلها إلى شاشة
  // الإعدادات: القائمة لِما يُفتح يومياً، لا لِما يُضبط مرّة.
  Role.student: [
    MenuGroup(L('يومي', 'My day'), Icons.today_rounded, [
      MenuEntry(
        L('جدولي الدراسي', 'My timetable'),
        Icons.calendar_month_rounded,
        AppScreen.schedule,
      ),
      MenuEntry(
        L('حضوري', 'My attendance'),
        Icons.how_to_reg_rounded,
        AppScreen.attendance,
      ),
      MenuEntry(
        L('تقرير غيابي', 'My absences'),
        Icons.person_off_rounded,
        AppScreen.absenceReport,
      ),
      MenuEntry(
        L('واجباتي', 'My homework'),
        Icons.assignment_rounded,
        AppScreen.assignments,
      ),
      MenuEntry(
        L('دفتر الحصص', 'Lesson log'),
        Icons.menu_book_rounded,
        AppScreen.classLog,
      ),
    ]),
    MenuGroup(L('علاماتي وتقييمي', 'Marks & assessment'), Icons.grade_rounded, [
      MenuEntry(
        L('إنجازاتي', 'My achievements'),
        Icons.emoji_events_rounded,
        AppScreen.rewards,
      ),
      MenuEntry(
        L('علاماتي', 'My grades'),
        Icons.grade_rounded,
        AppScreen.grades,
      ),
      MenuEntry(
        L('العلامات النهائية', 'Final results'),
        Icons.workspace_premium_rounded,
        AppScreen.finals,
      ),
      MenuEntry(
        L('موقعي من صفّي', 'How I compare'),
        Icons.insights_rounded,
        AppScreen.comparison,
      ),
      MenuEntry(
        L('التقييمات', 'Evaluations'),
        Icons.fact_check_rounded,
        AppScreen.evaluations,
      ),
      MenuEntry(
        L('اختباراتي', 'My quizzes'),
        Icons.quiz_rounded,
        AppScreen.quizzes,
      ),
      MenuEntry(
        L('جدول امتحاناتي', 'My exam schedule'),
        Icons.event_note_rounded,
        AppScreen.exams,
      ),
    ]),
    MenuGroup(L('التواصل', 'Contact'), Icons.forum_rounded, [
      MenuEntry(L('المراسلات', 'Mail'), Icons.mail_rounded, AppScreen.mail),
      MenuEntry(L('المساعدة', 'Help'), Icons.support_rounded, AppScreen.help),
      MenuEntry(
        L('الإعلانات والرسائل', 'News & messages'),
        Icons.campaign_rounded,
        AppScreen.chat,
      ),
      MenuEntry(
        L('تنبيهاتي', 'My alerts'),
        Icons.warning_rounded,
        AppScreen.alerts,
      ),
      MenuEntry(
        L('مجتمع المدرسة', 'School community'),
        Icons.groups_2_rounded,
        AppScreen.community,
      ),
      MenuEntry(
        L('المواعيد', 'Appointments'),
        Icons.event_available_rounded,
        AppScreen.appointments,
      ),
      MenuEntry(
        L('الاستبيانات', 'Surveys'),
        Icons.poll_rounded,
        AppScreen.surveys,
      ),
    ]),
    MenuGroup(L('مدرستي', 'School life'), Icons.school_rounded, [
      MenuEntry(
        L('مصادر دراستي', 'My resources'),
        Icons.menu_book_rounded,
        AppScreen.resources,
      ),
      MenuEntry(
        L('ملفات الشعبة', 'Class files'),
        Icons.folder_rounded,
        AppScreen.classFiles,
      ),
      MenuEntry(
        L('مكتبتي', 'My library'),
        Icons.local_library_rounded,
        AppScreen.library,
      ),
      MenuEntry(
        L('أنشطتي', 'My activities'),
        Icons.confirmation_number_rounded,
        AppScreen.activities,
      ),
      MenuEntry(
        L('معرض الصور', 'Photo gallery'),
        Icons.photo_library_rounded,
        AppScreen.gallery,
      ),
      MenuEntry(
        L('التقويم الدراسي', 'School calendar'),
        Icons.event_rounded,
        AppScreen.calendar,
      ),
    ]),
    MenuGroup(L('شؤوني', 'Personal'), Icons.badge_rounded, [
      MenuEntry(L('رسومي', 'My fees'), Icons.payments_rounded, AppScreen.fees),
      MenuEntry(
        L('سلوكي', 'Behaviour'),
        Icons.emoji_emotions_rounded,
        AppScreen.wellbeing,
      ),
      MenuEntry(
        L('شهاداتي', 'My certificates'),
        Icons.workspace_premium_rounded,
        AppScreen.certificates,
      ),
      MenuEntry(
        L('نقلي المدرسي', 'My transport'),
        Icons.directions_bus_rounded,
        AppScreen.transport,
      ),
    ]),
  ],
  Role.parent: [
    MenuGroup(L('يوم الأبناء', "Their day"), Icons.today_rounded, [
      MenuEntry(
        L('إنجازات الأبناء', "Children's achievements"),
        Icons.emoji_events_rounded,
        AppScreen.rewards,
      ),
      MenuEntry(
        L('الجدول الدراسي', 'Timetable'),
        Icons.calendar_month_rounded,
        AppScreen.schedule,
      ),
      MenuEntry(
        L('حضور الأبناء', "Children's attendance"),
        Icons.how_to_reg_rounded,
        AppScreen.attendance,
      ),
      MenuEntry(
        L('تقرير غياب الأبناء', "Children's absences"),
        Icons.person_off_rounded,
        AppScreen.absenceReport,
      ),
      MenuEntry(
        L('واجبات الأبناء', "Children's homework"),
        Icons.assignment_rounded,
        AppScreen.assignments,
      ),
      MenuEntry(
        L('دفتر الحصص', 'Lesson log'),
        Icons.menu_book_rounded,
        AppScreen.classLog,
      ),
    ]),
    MenuGroup(
      L('العلامات والتقييم', 'Marks & assessment'),
      Icons.grade_rounded,
      [
        MenuEntry(
          L('علامات الأبناء', "Children's grades"),
          Icons.grade_rounded,
          AppScreen.grades,
        ),
        MenuEntry(
          L('العلامات النهائية', 'Final results'),
          Icons.workspace_premium_rounded,
          AppScreen.finals,
        ),
        MenuEntry(
          L('موقعهم من صفّهم', 'How they compare'),
          Icons.insights_rounded,
          AppScreen.comparison,
        ),
        MenuEntry(
          L('التقييمات', 'Evaluations'),
          Icons.fact_check_rounded,
          AppScreen.evaluations,
        ),
        MenuEntry(
          L('اختبارات الأبناء', "Children's quizzes"),
          Icons.quiz_rounded,
          AppScreen.quizzes,
        ),
        MenuEntry(
          L('جدول امتحانات الأبناء', "Children's exams"),
          Icons.event_note_rounded,
          AppScreen.exams,
        ),
      ],
    ),
    MenuGroup(L('التواصل', 'Contact'), Icons.forum_rounded, [
      MenuEntry(L('المراسلات', 'Mail'), Icons.mail_rounded, AppScreen.mail),
      MenuEntry(L('المساعدة', 'Help'), Icons.support_rounded, AppScreen.help),
      MenuEntry(
        L('الإعلانات والرسائل', 'News & messages'),
        Icons.campaign_rounded,
        AppScreen.chat,
      ),
      MenuEntry(
        L('تنبيهات الأبناء', "Children's alerts"),
        Icons.warning_rounded,
        AppScreen.alerts,
      ),
      MenuEntry(
        L('مجتمع المدرسة', 'School community'),
        Icons.groups_2_rounded,
        AppScreen.community,
      ),
      MenuEntry(
        L('المواعيد', 'Appointments'),
        Icons.event_available_rounded,
        AppScreen.appointments,
      ),
      MenuEntry(
        L('الاستبيانات', 'Surveys'),
        Icons.poll_rounded,
        AppScreen.surveys,
      ),
    ]),
    MenuGroup(L('حياة المدرسة', 'School life'), Icons.school_rounded, [
      MenuEntry(
        L('مصادر الأبناء', "Children's resources"),
        Icons.menu_book_rounded,
        AppScreen.resources,
      ),
      MenuEntry(
        L('ملفات الشعبة', 'Class files'),
        Icons.folder_rounded,
        AppScreen.classFiles,
      ),
      MenuEntry(
        L('استعارات الأبناء', "Children's loans"),
        Icons.local_library_rounded,
        AppScreen.library,
      ),
      MenuEntry(
        L('أنشطة الأبناء', "Children's activities"),
        Icons.confirmation_number_rounded,
        AppScreen.activities,
      ),
      MenuEntry(
        L('معرض الصور', 'Photo gallery'),
        Icons.photo_library_rounded,
        AppScreen.gallery,
      ),
      MenuEntry(
        L('التقويم الدراسي', 'School calendar'),
        Icons.event_rounded,
        AppScreen.calendar,
      ),
    ]),
    // المالية قسم وحده: الرسوم وكشف الحساب والتقرير لكل الأبناء في مكان
    // واحد، لا مدفونة بين السلوك والشهادات.
    MenuGroup(L('المالية', 'Finance'), Icons.account_balance_wallet_rounded, [
      MenuEntry(
        L('كشف حساب الابن', "Child's statement"),
        Icons.receipt_long_rounded,
        AppScreen.statement,
      ),
      MenuEntry(
        L('التقرير المالي لكل الأبناء', 'All children — financial report'),
        Icons.family_restroom_rounded,
        AppScreen.familyFinance,
      ),
      MenuEntry(
        L('رسوم الأبناء', "Children's fees"),
        Icons.payments_rounded,
        AppScreen.fees,
      ),
    ]),
    MenuGroup(L('شؤون الأبناء', "Their affairs"), Icons.badge_rounded, [
      MenuEntry(
        L('السلوك', 'Behaviour'),
        Icons.emoji_emotions_rounded,
        AppScreen.wellbeing,
      ),
      MenuEntry(
        L('شهادات الأبناء', "Children's certificates"),
        Icons.workspace_premium_rounded,
        AppScreen.certificates,
      ),
      MenuEntry(
        L('نقل الأبناء', "Children's transport"),
        Icons.directions_bus_rounded,
        AppScreen.transport,
      ),
    ]),
  ],
  Role.teacher: [
    MenuGroup(L('صفوفي اليوم', 'My classes today'), Icons.today_rounded, [
      MenuEntry(
        L('الحصة الذكية', 'Smart lesson'),
        Icons.auto_awesome_rounded,
        AppScreen.classMode,
      ),
      MenuEntry(
        L('كأس الشعب', 'Section cup'),
        Icons.emoji_events_rounded,
        AppScreen.rewards,
      ),
      MenuEntry(
        L('جدولي', 'My timetable'),
        Icons.calendar_month_rounded,
        AppScreen.schedule,
      ),
      MenuEntry(
        L('تسجيل الحضور', 'Take attendance'),
        Icons.how_to_reg_rounded,
        AppScreen.attendance,
      ),
      MenuEntry(
        L('دفتر الحصص', 'Lesson log'),
        Icons.menu_book_rounded,
        AppScreen.classLog,
      ),
      MenuEntry(
        L('تحضير الحصص الأسبوعية', 'Weekly preparation'),
        Icons.edit_calendar_rounded,
        AppScreen.weeklyPrep,
      ),
      MenuEntry(
        L('شعبي', 'My sections'),
        Icons.class_rounded,
        AppScreen.classes,
      ),
      MenuEntry(
        L('طلابي', 'My students'),
        Icons.groups_rounded,
        AppScreen.people,
      ),
      MenuEntry(
        L('موادي', 'My subjects'),
        Icons.auto_stories_rounded,
        AppScreen.subjects,
      ),
    ]),
    MenuGroup(
      L('التقييم والعلامات', 'Assessment & marks'),
      Icons.grade_rounded,
      [
        MenuEntry(
          L('رصد العلامات', 'Enter grades'),
          Icons.grade_rounded,
          AppScreen.grades,
        ),
        MenuEntry(
          L('علامات طلابي', "My pupils' marks"),
          Icons.leaderboard_rounded,
          AppScreen.marksRecord,
        ),
        MenuEntry(
          L('ترحيل علاماتي', 'Submit my marks'),
          Icons.outbox_rounded,
          AppScreen.term,
        ),
        MenuEntry(
          L('العلامات النهائية', 'Final marks'),
          Icons.workspace_premium_rounded,
          AppScreen.finals,
        ),
        MenuEntry(
          L('شهادات الأرباع', 'Quarter results'),
          Icons.military_tech_rounded,
          AppScreen.quarterResults,
        ),
        MenuEntry(
          L('الواجبات', 'Homework'),
          Icons.assignment_rounded,
          AppScreen.assignments,
        ),
        MenuEntry(
          L('الاختبارات', 'Quizzes'),
          Icons.quiz_rounded,
          AppScreen.quizzes,
        ),
        MenuEntry(
          L('جدول الامتحانات', 'Exam schedule'),
          Icons.event_note_rounded,
          AppScreen.exams,
        ),
        MenuEntry(
          L('برنامج الامتحانات', 'Exam programme'),
          Icons.calendar_month_rounded,
          AppScreen.examSchedule,
        ),
        MenuEntry(
          L('برنامج مراقبة الامتحانات', 'Invigilation'),
          Icons.verified_user_rounded,
          AppScreen.invigilation,
        ),
      ],
    ),
    MenuGroup(L('التواصل', 'Contact'), Icons.forum_rounded, [
      MenuEntry(L('المراسلات', 'Mail'), Icons.mail_rounded, AppScreen.mail),
      MenuEntry(L('المساعدة', 'Help'), Icons.support_rounded, AppScreen.help),
      MenuEntry(
        L('التواصل والإعلانات', 'Messages & announcements'),
        Icons.campaign_rounded,
        AppScreen.chat,
      ),
      MenuEntry(
        L('مجتمع المدرسة', 'School community'),
        Icons.groups_2_rounded,
        AppScreen.community,
      ),
      MenuEntry(
        L('المواعيد', 'Appointments'),
        Icons.event_available_rounded,
        AppScreen.appointments,
      ),
      MenuEntry(
        L('الاستبيانات', 'Surveys'),
        Icons.poll_rounded,
        AppScreen.surveys,
      ),
    ]),
    MenuGroup(
      L('الموارد والأنشطة', 'Resources & activities'),
      Icons.menu_book_rounded,
      [
        MenuEntry(
          L('المصادر التعليمية', 'Teaching resources'),
          Icons.menu_book_rounded,
          AppScreen.resources,
        ),
        MenuEntry(
          L('ملفاتي', 'My files'),
          Icons.folder_rounded,
          AppScreen.drive,
        ),
        MenuEntry(
          L('الأنشطة', 'Activities'),
          Icons.confirmation_number_rounded,
          AppScreen.activities,
        ),
        MenuEntry(
          L('معرض الصور', 'Photo gallery'),
          Icons.photo_library_rounded,
          AppScreen.gallery,
        ),
        MenuEntry(
          L('طلبات الطباعة', 'Print requests'),
          Icons.print_rounded,
          AppScreen.printRequests,
        ),
      ],
    ),
    MenuGroup(L('المتابعة', 'Follow-up'), Icons.analytics_rounded, [
      MenuEntry(
        L('تقارير صفوفي', 'Class reports'),
        Icons.analytics_rounded,
        AppScreen.reports,
      ),
      MenuEntry(
        L('تقرير الغياب', 'Absence report'),
        Icons.person_off_rounded,
        AppScreen.absenceReport,
      ),
      MenuEntry(
        L('تقارير المتابعة', 'Follow-up reports'),
        Icons.insights_rounded,
        AppScreen.leadershipReports,
      ),
      MenuEntry(
        L('السلوك', 'Behaviour'),
        Icons.emoji_emotions_rounded,
        AppScreen.wellbeing,
      ),
      MenuEntry(
        L('نماذج التقييم', 'Assessment forms'),
        Icons.fact_check_rounded,
        AppScreen.periodicEvaluations,
      ),
      MenuEntry(
        L('نماذج المهارات والتقارير', 'Skills forms & reports'),
        Icons.checklist_rounded,
        AppScreen.evaluations,
      ),
      MenuEntry(
        L('النماذج التخصصية', 'Specialist forms'),
        Icons.folder_special_rounded,
        AppScreen.specialistForms,
      ),
      MenuEntry(
        L('ملف أدائي', 'My performance'),
        Icons.workspace_premium_outlined,
        AppScreen.appraisal,
      ),
    ]),
  ],
  // الإدارة والسكرتاريا: نفس أقسام الويب الثلاثة عشر وبترتيبها — كلاهما
  // يملك الصفحات نفسها، وإعدادات المدرسة للمدير وحده.
  Role.admin: [
    MenuGroup(L('عام', 'General'), Icons.dashboard_rounded, [
      MenuEntry(
        L('الحصة الذكية', 'Smart lesson'),
        Icons.auto_awesome_rounded,
        AppScreen.classMode,
      ),
      MenuEntry(
        L('كأس الشعب', 'Section cup'),
        Icons.emoji_events_rounded,
        AppScreen.rewards,
      ),
      MenuEntry(
        L('التقويم الدراسي', 'School calendar'),
        Icons.calendar_month_rounded,
        AppScreen.calendar,
      ),
    ]),
    MenuGroup(
      L('القبول والتسجيل', 'Admissions & enrolment'),
      Icons.person_add_rounded,
      [
        MenuEntry(
          L('طلبات المتسع', 'Admission requests'),
          Icons.assignment_turned_in_rounded,
          AppScreen.admissionRequests,
        ),
        MenuEntry(
          L('طلبات الالتحاق', 'Applications'),
          Icons.person_add_rounded,
          AppScreen.admissions,
        ),
        MenuEntry(
          L('الطلاب المنقولون', 'Transferred pupils'),
          Icons.logout_rounded,
          AppScreen.transfers,
        ),
        MenuEntry(
          L('التسجيل الدراسي', 'Enrolment'),
          Icons.how_to_reg_rounded,
          AppScreen.enrollment,
        ),
        MenuEntry(
          L('الترفيع', 'Promotion'),
          Icons.trending_up_rounded,
          AppScreen.promotion,
        ),
      ],
    ),
    MenuGroup(L('السجلات', 'Records'), Icons.folder_shared_rounded, [
      MenuEntry(
        L('الطلاب', 'Students'),
        Icons.groups_rounded,
        AppScreen.people,
      ),
      MenuEntry(
        L('المعلمون', 'Teachers'),
        Icons.school_rounded,
        AppScreen.teachers,
      ),
      MenuEntry(
        L('أولياء الأمور', 'Guardians'),
        Icons.family_restroom_rounded,
        AppScreen.guardians,
      ),
      MenuEntry(
        L('الطاقم الإداري', 'Office staff'),
        Icons.support_agent_rounded,
        AppScreen.secretaries,
      ),
      MenuEntry(
        L('إصدار الحسابات', 'Issue accounts'),
        Icons.key_rounded,
        AppScreen.issueAccounts,
      ),
    ]),
    MenuGroup(
      L('البنية الأكاديمية', 'Academic structure'),
      Icons.account_tree_rounded,
      [
        MenuEntry(
          L('الصفوف والشُعب', 'Classes & sections'),
          Icons.meeting_room_rounded,
          AppScreen.classes,
        ),
        MenuEntry(
          L('المواد الدراسية', 'Subjects'),
          Icons.auto_stories_rounded,
          AppScreen.subjects,
        ),
      ],
    ),
    MenuGroup(
      L('الجداول والمواعيد', 'Timetables & appointments'),
      Icons.event_note_rounded,
      [
        MenuEntry(
          L('الجدول الدراسي', 'Timetable'),
          Icons.calendar_view_week_rounded,
          AppScreen.schedule,
        ),
        MenuEntry(
          L('جدول الإشغال', 'Cover table'),
          Icons.grid_view_rounded,
          AppScreen.coverTable,
        ),
        MenuEntry(
          L('جدول المناوبة', 'Duty rota'),
          Icons.shield_rounded,
          AppScreen.dutyRota,
        ),
        MenuEntry(
          L('جدول الامتحانات', 'Exam schedule'),
          Icons.event_available_rounded,
          AppScreen.exams,
        ),
        MenuEntry(
          L('برنامج الامتحانات', 'Exam programme'),
          Icons.calendar_month_rounded,
          AppScreen.examSchedule,
        ),
        MenuEntry(
          L('برنامج مراقبة الامتحانات', 'Invigilation'),
          Icons.verified_user_rounded,
          AppScreen.invigilation,
        ),
        MenuEntry(
          L('المواعيد والساعات المكتبية', 'Appointments'),
          Icons.event_rounded,
          AppScreen.appointments,
        ),
      ],
    ),
    MenuGroup(
      L('العلامات والتقييم', 'Marks & assessment'),
      Icons.grade_rounded,
      [
        MenuEntry(
          L('رصد العلامات', 'Gradebook'),
          Icons.edit_note_rounded,
          AppScreen.grades,
        ),
        MenuEntry(
          L('علامات الطلبة', 'Students\' marks'),
          Icons.fact_check_rounded,
          AppScreen.marksRecord,
        ),
        MenuEntry(
          L('اعتماد ونشر النتائج', 'Review and publish'),
          Icons.verified_rounded,
          AppScreen.termReview,
        ),
        MenuEntry(
          L('العلامات النهائية', 'Final marks'),
          Icons.workspace_premium_rounded,
          AppScreen.finals,
        ),
        MenuEntry(
          L('شهادات الأرباع', 'Quarter results'),
          Icons.description_rounded,
          AppScreen.quarterResults,
        ),
        MenuEntry(
          L('نماذج التقييم', 'Assessment forms'),
          Icons.fact_check_rounded,
          AppScreen.periodicEvaluations,
        ),
        MenuEntry(
          L('نماذج المهارات والتقارير', 'Skills forms & reports'),
          Icons.checklist_rounded,
          AppScreen.evaluations,
        ),
      ],
    ),
    MenuGroup(
      L('التدريس والمحتوى', 'Teaching & content'),
      Icons.cast_for_education_rounded,
      [
        MenuEntry(
          L('طابور الطباعة', 'Print queue'),
          Icons.print_rounded,
          AppScreen.printRequests,
        ),
        MenuEntry(
          L('الواجبات', 'Homework'),
          Icons.assignment_rounded,
          AppScreen.assignments,
        ),
        MenuEntry(
          L('مصادر المواد', 'Resources'),
          Icons.bookmarks_rounded,
          AppScreen.resources,
        ),
        MenuEntry(
          L('الاختبارات الإلكترونية', 'Online quizzes'),
          Icons.quiz_rounded,
          AppScreen.quizzes,
        ),
        MenuEntry(
          L('ملفاتي', 'My files'),
          Icons.folder_rounded,
          AppScreen.drive,
        ),
        MenuEntry(
          L('دفتر الحصص', 'Lesson log'),
          Icons.menu_book_rounded,
          AppScreen.classLog,
        ),
        MenuEntry(
          L('تحضير الحصص الأسبوعية', 'Weekly preparation'),
          Icons.edit_calendar_rounded,
          AppScreen.weeklyPrep,
        ),
      ],
    ),
    MenuGroup(
      L('المتابعة اليومية', 'Daily follow-up'),
      Icons.fact_check_rounded,
      [
        MenuEntry(
          L('الحضور والغياب', 'Attendance'),
          Icons.how_to_reg_rounded,
          AppScreen.attendance,
        ),
        MenuEntry(
          L('السلوك', 'Behaviour'),
          Icons.emoji_emotions_rounded,
          AppScreen.wellbeing,
        ),
        MenuEntry(
          L('التنبيهات والإنذارات', 'Alerts & warnings'),
          Icons.notification_important_rounded,
          AppScreen.alerts,
        ),
        MenuEntry(
          L('تقرير الغياب', 'Absence report'),
          Icons.person_off_rounded,
          AppScreen.absenceReport,
        ),
      ],
    ),
    MenuGroup(L('التواصل', 'Contact'), Icons.forum_rounded, [
      MenuEntry(L('المراسلات', 'Mail'), Icons.mail_rounded, AppScreen.mail),
      MenuEntry(L('المساعدة', 'Help'), Icons.support_rounded, AppScreen.help),
      MenuEntry(
        L('التواصل والإعلانات', 'Messages & announcements'),
        Icons.campaign_rounded,
        AppScreen.chat,
      ),
      MenuEntry(
        L('مجتمع المدرسة', 'School community'),
        Icons.diversity_3_rounded,
        AppScreen.community,
      ),
      MenuEntry(
        L('معرض الصور', 'Photo gallery'),
        Icons.photo_library_rounded,
        AppScreen.gallery,
      ),
      MenuEntry(
        L('الاستبيانات', 'Surveys'),
        Icons.poll_rounded,
        AppScreen.surveys,
      ),
    ]),
    MenuGroup(
      L('خدمات الطلاب', 'Student services'),
      Icons.room_service_rounded,
      [
        MenuEntry(
          L('الشهادات والوثائق', 'Certificates & documents'),
          Icons.workspace_premium_rounded,
          AppScreen.certificates,
        ),
        MenuEntry(
          L('الأنشطة والرحلات', 'Activities & trips'),
          Icons.confirmation_number_rounded,
          AppScreen.activities,
        ),
        MenuEntry(
          L('المكتبة', 'Library'),
          Icons.local_library_rounded,
          AppScreen.library,
        ),
        MenuEntry(
          L('النقل المدرسي', 'School transport'),
          Icons.directions_bus_rounded,
          AppScreen.transport,
        ),
      ],
    ),
    MenuGroup(
      L('المالية والتقارير', 'Finance & reports'),
      Icons.payments_rounded,
      [
        MenuEntry(
          L('الرسوم المالية', 'Fees'),
          Icons.payments_rounded,
          AppScreen.fees,
        ),
        MenuEntry(
          L('التقارير', 'Reports'),
          Icons.bar_chart_rounded,
          AppScreen.reports,
        ),
        MenuEntry(
          L('تقارير القيادة', 'Leadership reports'),
          Icons.insights_rounded,
          AppScreen.leadershipReports,
        ),
      ],
    ),
    MenuGroup(
      L('النماذج المتخصصة', 'Specialist forms'),
      Icons.assignment_ind_rounded,
      [
        MenuEntry(
          L('النماذج التخصصية', 'Specialist forms'),
          Icons.assignment_ind_rounded,
          AppScreen.specialistForms,
        ),
      ],
    ),
  ],
  Role.secretary: [
    MenuGroup(L('عام', 'General'), Icons.dashboard_rounded, [
      MenuEntry(
        L('كأس الشعب', 'Section cup'),
        Icons.emoji_events_rounded,
        AppScreen.rewards,
      ),
      MenuEntry(
        L('التقويم الدراسي', 'School calendar'),
        Icons.calendar_month_rounded,
        AppScreen.calendar,
      ),
    ]),
    MenuGroup(
      L('القبول والتسجيل', 'Admissions & enrolment'),
      Icons.person_add_rounded,
      [
        MenuEntry(
          L('طلبات المتسع', 'Admission requests'),
          Icons.assignment_turned_in_rounded,
          AppScreen.admissionRequests,
        ),
        MenuEntry(
          L('طلبات الالتحاق', 'Applications'),
          Icons.person_add_rounded,
          AppScreen.admissions,
        ),
        MenuEntry(
          L('الطلاب المنقولون', 'Transferred pupils'),
          Icons.logout_rounded,
          AppScreen.transfers,
        ),
        MenuEntry(
          L('التسجيل الدراسي', 'Enrolment'),
          Icons.how_to_reg_rounded,
          AppScreen.enrollment,
        ),
        MenuEntry(
          L('الترفيع', 'Promotion'),
          Icons.trending_up_rounded,
          AppScreen.promotion,
        ),
      ],
    ),
    MenuGroup(L('السجلات', 'Records'), Icons.folder_shared_rounded, [
      MenuEntry(
        L('الطلاب', 'Students'),
        Icons.groups_rounded,
        AppScreen.people,
      ),
      MenuEntry(
        L('المعلمون', 'Teachers'),
        Icons.school_rounded,
        AppScreen.teachers,
      ),
      MenuEntry(
        L('أولياء الأمور', 'Guardians'),
        Icons.family_restroom_rounded,
        AppScreen.guardians,
      ),
      MenuEntry(
        L('إصدار الحسابات', 'Issue accounts'),
        Icons.key_rounded,
        AppScreen.issueAccounts,
      ),
    ]),
    MenuGroup(
      L('البنية الأكاديمية', 'Academic structure'),
      Icons.account_tree_rounded,
      [
        MenuEntry(
          L('الصفوف والشُعب', 'Classes & sections'),
          Icons.meeting_room_rounded,
          AppScreen.classes,
        ),
        MenuEntry(
          L('المواد الدراسية', 'Subjects'),
          Icons.auto_stories_rounded,
          AppScreen.subjects,
        ),
      ],
    ),
    MenuGroup(
      L('الجداول والمواعيد', 'Timetables & appointments'),
      Icons.event_note_rounded,
      [
        MenuEntry(
          L('الجدول الدراسي', 'Timetable'),
          Icons.calendar_view_week_rounded,
          AppScreen.schedule,
        ),
        MenuEntry(
          L('جدول الإشغال', 'Cover table'),
          Icons.grid_view_rounded,
          AppScreen.coverTable,
        ),
        MenuEntry(
          L('جدول المناوبة', 'Duty rota'),
          Icons.shield_rounded,
          AppScreen.dutyRota,
        ),
        MenuEntry(
          L('جدول الامتحانات', 'Exam schedule'),
          Icons.event_available_rounded,
          AppScreen.exams,
        ),
        MenuEntry(
          L('برنامج الامتحانات', 'Exam programme'),
          Icons.calendar_month_rounded,
          AppScreen.examSchedule,
        ),
        MenuEntry(
          L('برنامج مراقبة الامتحانات', 'Invigilation'),
          Icons.verified_user_rounded,
          AppScreen.invigilation,
        ),
        MenuEntry(
          L('المواعيد والساعات المكتبية', 'Appointments'),
          Icons.event_rounded,
          AppScreen.appointments,
        ),
      ],
    ),
    MenuGroup(
      L('العلامات والتقييم', 'Marks & assessment'),
      Icons.grade_rounded,
      [
        MenuEntry(
          L('رصد العلامات', 'Gradebook'),
          Icons.edit_note_rounded,
          AppScreen.grades,
        ),
        MenuEntry(
          L('علامات الطلبة', 'Students\' marks'),
          Icons.fact_check_rounded,
          AppScreen.marksRecord,
        ),
        MenuEntry(
          L('اعتماد ونشر النتائج', 'Review and publish'),
          Icons.verified_rounded,
          AppScreen.termReview,
        ),
        MenuEntry(
          L('العلامات النهائية', 'Final marks'),
          Icons.workspace_premium_rounded,
          AppScreen.finals,
        ),
        MenuEntry(
          L('شهادات الأرباع', 'Quarter results'),
          Icons.description_rounded,
          AppScreen.quarterResults,
        ),
        MenuEntry(
          L('نماذج التقييم', 'Assessment forms'),
          Icons.fact_check_rounded,
          AppScreen.periodicEvaluations,
        ),
        MenuEntry(
          L('نماذج المهارات والتقارير', 'Skills forms & reports'),
          Icons.checklist_rounded,
          AppScreen.evaluations,
        ),
      ],
    ),
    MenuGroup(
      L('التدريس والمحتوى', 'Teaching & content'),
      Icons.cast_for_education_rounded,
      [
        MenuEntry(
          L('طابور الطباعة', 'Print queue'),
          Icons.print_rounded,
          AppScreen.printRequests,
        ),
        MenuEntry(
          L('الواجبات', 'Homework'),
          Icons.assignment_rounded,
          AppScreen.assignments,
        ),
        MenuEntry(
          L('مصادر المواد', 'Resources'),
          Icons.bookmarks_rounded,
          AppScreen.resources,
        ),
        MenuEntry(
          L('الاختبارات الإلكترونية', 'Online quizzes'),
          Icons.quiz_rounded,
          AppScreen.quizzes,
        ),
        MenuEntry(
          L('ملفاتي', 'My files'),
          Icons.folder_rounded,
          AppScreen.drive,
        ),
        MenuEntry(
          L('دفتر الحصص', 'Lesson log'),
          Icons.menu_book_rounded,
          AppScreen.classLog,
        ),
      ],
    ),
    MenuGroup(
      L('المتابعة اليومية', 'Daily follow-up'),
      Icons.fact_check_rounded,
      [
        MenuEntry(
          L('الحضور والغياب', 'Attendance'),
          Icons.how_to_reg_rounded,
          AppScreen.attendance,
        ),
        MenuEntry(
          L('السلوك', 'Behaviour'),
          Icons.emoji_emotions_rounded,
          AppScreen.wellbeing,
        ),
        MenuEntry(
          L('التنبيهات والإنذارات', 'Alerts & warnings'),
          Icons.notification_important_rounded,
          AppScreen.alerts,
        ),
        MenuEntry(
          L('تقرير الغياب', 'Absence report'),
          Icons.person_off_rounded,
          AppScreen.absenceReport,
        ),
      ],
    ),
    MenuGroup(L('التواصل', 'Contact'), Icons.forum_rounded, [
      MenuEntry(L('المراسلات', 'Mail'), Icons.mail_rounded, AppScreen.mail),
      MenuEntry(L('المساعدة', 'Help'), Icons.support_rounded, AppScreen.help),
      MenuEntry(
        L('التواصل والإعلانات', 'Messages & announcements'),
        Icons.campaign_rounded,
        AppScreen.chat,
      ),
      MenuEntry(
        L('مجتمع المدرسة', 'School community'),
        Icons.diversity_3_rounded,
        AppScreen.community,
      ),
      MenuEntry(
        L('معرض الصور', 'Photo gallery'),
        Icons.photo_library_rounded,
        AppScreen.gallery,
      ),
      MenuEntry(
        L('الاستبيانات', 'Surveys'),
        Icons.poll_rounded,
        AppScreen.surveys,
      ),
    ]),
    MenuGroup(
      L('خدمات الطلاب', 'Student services'),
      Icons.room_service_rounded,
      [
        MenuEntry(
          L('الشهادات والوثائق', 'Certificates & documents'),
          Icons.workspace_premium_rounded,
          AppScreen.certificates,
        ),
        MenuEntry(
          L('الأنشطة والرحلات', 'Activities & trips'),
          Icons.confirmation_number_rounded,
          AppScreen.activities,
        ),
        MenuEntry(
          L('المكتبة', 'Library'),
          Icons.local_library_rounded,
          AppScreen.library,
        ),
        MenuEntry(
          L('النقل المدرسي', 'School transport'),
          Icons.directions_bus_rounded,
          AppScreen.transport,
        ),
      ],
    ),
    MenuGroup(
      L('المالية والتقارير', 'Finance & reports'),
      Icons.payments_rounded,
      [
        MenuEntry(
          L('الرسوم المالية', 'Fees'),
          Icons.payments_rounded,
          AppScreen.fees,
        ),
        MenuEntry(
          L('التقارير', 'Reports'),
          Icons.bar_chart_rounded,
          AppScreen.reports,
        ),
      ],
    ),
    MenuGroup(
      L('النماذج المتخصصة', 'Specialist forms'),
      Icons.assignment_ind_rounded,
      [
        MenuEntry(
          L('النماذج التخصصية', 'Specialist forms'),
          Icons.assignment_ind_rounded,
          AppScreen.specialistForms,
        ),
      ],
    ),
  ],
};

class ScreenMeta {
  const ScreenMeta(this.title, this.sub);
  final L title;
  final L sub;
}

const screenMeta = <AppScreen, ScreenMeta>{
  AppScreen.weeklyPrep: ScreenMeta(
    L('تحضير الحصص الأسبوعية', 'Weekly preparation'),
    L('خطة الصف للأسبوع، مادةً مادة', "The grade's week, subject by subject"),
  ),
  AppScreen.examSchedule: ScreenMeta(
    L('برنامج الامتحانات', 'Exam programme'),
    L('أيام الامتحانات ومادة كل صف', 'Exam days and each grade\'s subject'),
  ),
  AppScreen.invigilation: ScreenMeta(
    L('برنامج مراقبة الامتحانات', 'Invigilation'),
    L('من يراقب أين في كل يوم امتحان', 'Who invigilates where, each exam day'),
  ),
  AppScreen.absenceReport: ScreenMeta(
    L('تقرير الغياب', 'Absence report'),
    L(
      'من غاب، ومن يُتّصل به، والأنماط',
      'Who was away, whom to call, the patterns',
    ),
  ),
  AppScreen.rewards: ScreenMeta(
    L('التحفيز والإنجازات', 'Rewards'),
    L('المستوى والأوسمة وكأس الشعب', 'Level, badges and the section cup'),
  ),
  AppScreen.classMode: ScreenMeta(
    L('الحصة الذكية', 'Smart lesson'),
    L('تشجيع الطلاب بكبسة', 'Encourage pupils with a tap'),
  ),
  AppScreen.profile: ScreenMeta(
    L('ملفي الشخصي', 'My profile'),
    L('بياناتك وحسابك', 'Your details and account'),
  ),
  AppScreen.settings: ScreenMeta(
    L('الإعدادات', 'Settings'),
    L('الحساب والمظهر والأمان', 'Account, appearance and security'),
  ),
  AppScreen.schedule: ScreenMeta(
    L('الجدول الدراسي', 'Timetable'),
    L('الأسبوع الحالي', 'This week'),
  ),
  AppScreen.attendance: ScreenMeta(
    L('الحضور والغياب', 'Attendance'),
    L('اليوم', 'Today'),
  ),
  AppScreen.grades: ScreenMeta(
    L('العلامات', 'Grades'),
    L('الفصل الحالي', 'Current term'),
  ),
  AppScreen.assignments: ScreenMeta(
    L('الواجبات', 'Homework'),
    L('المستحقة والمُسلّمة', 'Due and submitted'),
  ),
  AppScreen.fees: ScreenMeta(
    L('الرسوم المالية', 'Fees'),
    L('الفصل الحالي', 'Current term'),
  ),
  AppScreen.chat: ScreenMeta(
    L('الإعلانات', 'Announcements'),
    L('إعلانات المدرسة', 'School announcements'),
  ),
  AppScreen.alerts: ScreenMeta(
    L('التنبيهات والإنذارات', 'Alerts & warnings'),
    L('آخر 30 يوماً', 'Last 30 days'),
  ),
  AppScreen.quizzes: ScreenMeta(
    L('الاختبارات الإلكترونية', 'Online quizzes'),
    L('الاختبارات المتاحة', 'Available quizzes'),
  ),
  AppScreen.reports: ScreenMeta(
    L('التقارير', 'Reports'),
    L('نظرة على الحضور والأداء', 'Attendance and performance'),
  ),
  AppScreen.wellbeing: ScreenMeta(
    L('السلوك', 'Behaviour'),
    L('الملاحظات والنقاط', 'Notes and points'),
  ),
  AppScreen.activities: ScreenMeta(
    L('الأنشطة والرحلات', 'Activities & trips'),
    L('التسجيل والمشاركة', 'Sign-up and taking part'),
  ),
  AppScreen.resources: ScreenMeta(
    L('مصادر المواد', 'Subject resources'),
    L('ملفات وفيديوهات المواد', 'Subject files and videos'),
  ),
  AppScreen.surveys: ScreenMeta(
    L('الاستبيانات', 'Surveys'),
    L('شارك برأيك', 'Share your view'),
  ),
  AppScreen.certificates: ScreenMeta(
    L('الشهادات والوثائق', 'Certificates & documents'),
    L('إصدار وطباعة', 'Issue and print'),
  ),
  AppScreen.people: ScreenMeta(
    L('السجلات', 'Records'),
    L('الطلاب والمعلمون وأولياء الأمور', 'Students, teachers, guardians'),
  ),
  AppScreen.classes: ScreenMeta(
    L('الصفوف والمواد', 'Classes & subjects'),
    L('الشعب والمقرّرات', 'Sections and courses'),
  ),
  AppScreen.admissions: ScreenMeta(
    L('طلبات الالتحاق', 'Applications'),
    L('مسار القبول', 'Admission pipeline'),
  ),
  AppScreen.exams: ScreenMeta(
    L('جدول الامتحانات', 'Exam schedule'),
    L('القادمة والسابقة', 'Upcoming and past'),
  ),
  AppScreen.enrollment: ScreenMeta(
    L('التسجيل الدراسي', 'Enrolment'),
    L('تسجيلات الطلاب', 'Student enrolments'),
  ),
  AppScreen.finals: ScreenMeta(
    L('العلامات النهائية', 'Final results'),
    L('نتائج الفصول والمعدل التراكمي', 'Term results and GPA'),
  ),
  AppScreen.library: ScreenMeta(
    L('المكتبة', 'Library'),
    L('الاستعارات والكتب', 'Loans and books'),
  ),
  AppScreen.transport: ScreenMeta(
    L('النقل المدرسي', 'School transport'),
    L('الخط والموقف والسائق', 'Route, stop and driver'),
  ),
  AppScreen.calendar: ScreenMeta(
    L('التقويم الدراسي', 'School calendar'),
    L('العطل والمناسبات', 'Holidays and events'),
  ),
  AppScreen.security: ScreenMeta(
    L('أمان الحساب', 'Account security'),
    L('الجلسات وسجل الدخول', 'Sessions and sign-in log'),
  ),
  AppScreen.mail: ScreenMeta(
    L('المراسلات', 'Mail'),
    L('صندوق الوارد', 'Inbox'),
  ),
  AppScreen.admissionRequests: ScreenMeta(
    L('طلبات المتسع', 'Admission requests'),
    L('الخطوة قبل طلب الالتحاق', 'Before the application'),
  ),
  AppScreen.transfers: ScreenMeta(
    L('الطلاب المنقولون', 'Transferred pupils'),
    L('النقل إلى مدرسة أخرى وشهادة الانتقال', 'Leaving for another school'),
  ),
  AppScreen.coverTable: ScreenMeta(
    L('جدول الإشغال', 'Cover table'),
    L('المعلمون المتاحون في كل حصة', 'Who is free each period'),
  ),
  AppScreen.dutyRota: ScreenMeta(
    L('جدول المناوبة', 'Duty rota'),
    L('الاستراحات وآخر الدوام', 'Breaks and end of day'),
  ),
  AppScreen.periodicEvaluations: ScreenMeta(
    L('نماذج التقييم', 'Assessment forms'),
    L('التقييم الشهري والدوري للطلاب', 'Monthly and termly reports'),
  ),
  AppScreen.evaluations: ScreenMeta(
    L('التقييمات', 'Evaluations'),
    L('تقييمات المعلّمين', "Teachers' evaluations"),
  ),
  AppScreen.term: ScreenMeta(
    L('ترحيل علاماتي', 'Submit my marks'),
    L('راجع ثم رحّل إلى الإدارة', 'Review, then hand in'),
  ),
  AppScreen.teachers: ScreenMeta(
    L('المعلمون', 'Teachers'),
    L('الكادر التدريسي وموادّه وشعبه', 'Staff, their subjects and sections'),
  ),
  AppScreen.guardians: ScreenMeta(
    L('أولياء الأمور', 'Guardians'),
    L('الأسر وأبناؤها وحساباتها', 'Families, children and accounts'),
  ),
  AppScreen.subjects: ScreenMeta(
    L('المواد الدراسية', 'Subjects'),
    L('المواد وصفوفها ومعلموها', 'Subjects, their grades and teachers'),
  ),
  AppScreen.drive: ScreenMeta(
    L('ملفاتي', 'My files'),
    L(
      'مساحتي والمشاركة مع الزملاء والشعب',
      'My space, shared with colleagues and classes',
    ),
  ),
  AppScreen.appraisal: ScreenMeta(
    L('ملف أدائي', 'My performance'),
    L('الزيارات الصفية وملاحظات الإدارة', 'Visits and the office’s notes'),
  ),
  AppScreen.specialistForms: ScreenMeta(
    L('النماذج التخصصية', 'Specialist forms'),
    L('التمريض والإرشاد والدعم', 'Nursing, counselling, support'),
  ),
  AppScreen.quarterResults: ScreenMeta(
    L('شهادات الأرباع', 'Quarter results'),
    L('نتائج كل ربع وشهادته', 'Each quarter and its certificate'),
  ),
  AppScreen.marksRecord: ScreenMeta(
    L('علامات طلابي', "My pupils' marks"),
    L('كل مادة وشعبة', 'By subject and section'),
  ),
  AppScreen.classLog: ScreenMeta(
    L('دفتر الحصص', 'Lesson log'),
    L('ما جرى في كل حصة', 'What each lesson covered'),
  ),
  AppScreen.appointments: ScreenMeta(
    L('المواعيد', 'Appointments'),
    L('الساعات المكتبية', 'Office hours'),
  ),
  AppScreen.comparison: ScreenMeta(
    L('موقعي من صفّي', 'How I compare'),
    L('مادةً مادة', 'Subject by subject'),
  ),
  AppScreen.classFiles: ScreenMeta(
    L('ملفات الشعبة', 'Class files'),
    L('ما نشره المعلّمون', 'Published by teachers'),
  ),
  AppScreen.community: ScreenMeta(
    L('مجتمع المدرسة', 'School community'),
    L('إنجازات وأخبار', 'Achievements and news'),
  ),
  AppScreen.gallery: ScreenMeta(
    L('معرض الصور', 'Photo gallery'),
    L('ألبومات المناسبات', 'Event albums'),
  ),
  AppScreen.printRequests: ScreenMeta(
    L('طلبات الطباعة', 'Print requests'),
    L('طابور الطباعة', 'The print queue'),
  ),
  AppScreen.issueAccounts: ScreenMeta(
    L('إصدار الحسابات', 'Issue accounts'),
    L('حسابات دخول بالجملة إلى Excel', 'Bulk sign-in accounts to Excel'),
  ),
  AppScreen.leadershipReports: ScreenMeta(
    L('تقارير القيادة', 'Leadership reports'),
    L(
      'العلامات ونشاط المعلمين والمناوبات والالتزام',
      'Marks, teacher activity, duty and compliance',
    ),
  ),
  AppScreen.secretaries: ScreenMeta(
    L('الطاقم الإداري', 'Office staff'),
    L(
      'السكرتارية ونائب المدير والمشرفون والتمريض',
      'Secretaries, vice principal, supervisors, nurse',
    ),
  ),
  AppScreen.termReview: ScreenMeta(
    L('اعتماد ونشر النتائج', 'Review and publish'),
    L('مراجعة علامات الفصل ونشرها', "Check the term's marks and publish them"),
  ),
  AppScreen.promotion: ScreenMeta(
    L('الترفيع', 'Promotion'),
    L('نقل الصف إلى العام التالي', 'Moving a grade up a year'),
  ),
  AppScreen.help: ScreenMeta(
    L('مركز المساعدة', 'Help centre'),
    L('فيديوهات وأسئلة شائعة', 'Videos and frequent questions'),
  ),
  AppScreen.statement: ScreenMeta(
    L('كشف الحساب', 'Statement of account'),
    L('حركات الابن المختار', "The selected child's transactions"),
  ),
  AppScreen.familyFinance: ScreenMeta(
    L('التقرير المالي للأبناء', "Children's financial report"),
    L('موقف كل الأبناء معاً', 'Every child at a glance'),
  ),
  AppScreen.menu: ScreenMeta(
    L('القائمة', 'Menu'),
    L('كل أقسام النظام', 'All sections'),
  ),
};

/// Home title per role, from the prototype's `HOME[role].title`.
const homeTitles = <Role, L>{
  Role.student: L('صفحتي الرئيسية', 'My home'),
  Role.parent: L('متابعة الأبناء', 'Children'),
  Role.teacher: L('لوحة المعلم', 'Teacher dashboard'),
  Role.admin: L('لوحة تحكم المدرسة', 'School dashboard'),
  Role.secretary: L('الصفحة الرئيسية', 'Home'),
};

/// The timeline card's heading — staff plan a day, families follow one.
L timelineTitle(Role role) => isStaff(role)
    ? L('خطة اليوم', "Today's plan")
    : L('جدول اليوم', "Today's timetable");

/// سجلّ التنقّل داخل الصدفة، مفصولاً عن الواجهة ليكون قابلاً للاختبار.
///
/// القواعد التي يفرضها:
///  • التبويب يبدأ مساراً جديداً ولا يُكدّس.
///  • فتح شاشة موجودة في السجل ينقلها للأعلى بدل تكرارها، حتى لا
///    يحتاج المستخدم ضغطتَي رجوع للخروج من شاشة واحدة.
///  • الرجوع من الجذر يعيد false ليخرج النظام من التطبيق.
/// أول شاشة تفتح بعد الدخول: أول تبويب في شريط الدور.
///
/// مشتقّة من ترتيب التبويبات لا مكتوبة بجانبه، حتى لا يفتح التطبيق على
/// شاشة غير مُعلَّمة في الشريط إن تغيّر الترتيب لاحقاً.
AppScreen landingScreenFor(Role role) =>
    tabsByRole[role]?.first.screen ?? AppScreen.home;

class NavStack {
  NavStack([AppScreen root = AppScreen.home]) : _stack = [root];

  final List<AppScreen> _stack;

  AppScreen get current => _stack.last;
  int get depth => _stack.length;
  bool get canPop => _stack.length > 1;
  List<AppScreen> get entries => List.unmodifiable(_stack);

  /// فتح شاشة فوق الحالية. يعيد false إن كانت هي الحالية أصلاً.
  bool push(AppScreen screen) {
    if (screen == current) return false;
    _stack.remove(screen);
    _stack.add(screen);
    return true;
  }

  /// اختيار تبويب: يمسح المسار ويبدأ من جديد.
  bool selectTab(AppScreen screen) {
    if (screen == current && _stack.length == 1) return false;
    _stack
      ..clear()
      ..add(screen);
    return true;
  }

  /// رجوع خطوة. يعيد false حين لا يبقى ما نرجع إليه.
  bool pop() {
    if (!canPop) return false;
    _stack.removeLast();
    return true;
  }
}

/// عناوين المشرف: يقرأ شعب غيره، فلا «شعبي» ولا «موادي».
const supervisorScreenMeta = <AppScreen, ScreenMeta>{
  AppScreen.classes: ScreenMeta(
    L('الشعب', 'Sections'),
    L('شعب الإشراف وكل ما يخصّها', 'The sections you supervise'),
  ),
  AppScreen.subjects: ScreenMeta(
    L('المواد', 'Subjects'),
    L('مواد شعب الإشراف', 'Subjects of your sections'),
  ),
  AppScreen.leadershipReports: ScreenMeta(
    L('تقارير المتابعة', 'Follow-up reports'),
    L(
      'المعلمون والطلاب في شعب الإشراف',
      'Teachers and pupils of your sections',
    ),
  ),
};

/// عناوين تخصّ المعلّم حيث تختلف الصفحة عنده عن صفحة الإدارة.
const teacherScreenMeta = <AppScreen, ScreenMeta>{
  AppScreen.classes: ScreenMeta(
    L('شعبي', 'My sections'),
    L('كل ما يخصّ كل شعبة في مكان واحد', 'Everything for each section'),
  ),
  AppScreen.subjects: ScreenMeta(
    L('موادي', 'My subjects'),
    L('المواد التي أدرّسها وصفوفها', 'The subjects I teach'),
  ),
};

// --- Staff roles -------------------------------------------------------------
// نائب المدير والمشرف والممرض يركبون على دور (مدير، معلّم، سكرتارية)؛ هذه
// القوائم تضيّق ما يراه كلٌّ منهم، وهي نفسها التي يفرضها الخادم في
// `utils.role_policy` — فلا تعرض القائمة ما سيرفضه الخادم.

const _alwaysScreens = {
  AppScreen.home,
  AppScreen.menu,
  AppScreen.mail,
  AppScreen.community,
  AppScreen.help,
  AppScreen.surveys,
  AppScreen.security,
  AppScreen.profile,
  AppScreen.settings,
  AppScreen.calendar,
};

/// المشرف: الأمور الأكاديمية لشعبه، للاطلاع.
const _supervisorScreens = {
  ..._alwaysScreens,
  AppScreen.schedule,
  AppScreen.attendance,
  AppScreen.grades,
  AppScreen.assignments,
  AppScreen.quizzes,
  AppScreen.resources,
  AppScreen.exams,
  AppScreen.classLog,
  AppScreen.periodicEvaluations,
  AppScreen.evaluations,
  AppScreen.marksRecord,
  AppScreen.quarterResults,
  AppScreen.finals,
  AppScreen.term,
  AppScreen.classes,
  AppScreen.people,
  AppScreen.subjects,
  AppScreen.comparison,
  // تقارير المتابعة على شعب الإشراف، وتقرير الغياب (role_policy في الخادم).
  AppScreen.leadershipReports,
  AppScreen.absenceReport,
};

/// الممرض: الصحة ونماذج التمريض والحضور والغياب.
const _nurseScreens = {
  ..._alwaysScreens,
  AppScreen.wellbeing,
  AppScreen.specialistForms,
  AppScreen.attendance,
  AppScreen.absenceReport,
};

const _rewardScreens = {AppScreen.rewards, AppScreen.classMode};

const _financeScreens = {
  AppScreen.fees,
  AppScreen.statement,
  AppScreen.familyFinance,
};

/// Whether this person's role reaches [screen].
bool allowsScreen(Session? session, AppScreen screen) {
  if (session == null) return true;
  if (session.hidesFinance && _financeScreens.contains(screen)) return false;
  // A paid add-on: its screens stay out until the school has it.
  if (!session.rewards && _rewardScreens.contains(screen)) return false;
  // Follow-up reports read other teachers' work: the office and the
  // supervisors, never a plain teacher (the server refuses them too).
  if (screen == AppScreen.leadershipReports &&
      session.role == Role.teacher &&
      session.staffRole != StaffRole.supervisor) {
    return false;
  }
  return switch (session.staffRole) {
    StaffRole.supervisor => _supervisorScreens.contains(screen),
    StaffRole.nurse => _nurseScreens.contains(screen),
    _ => true,
  };
}

/// The bottom tabs for this person: the role's, with a staff role's
/// unreachable tabs replaced — the nurse's office tabs are fees and alerts.
List<TabItem> tabsFor(Session? session, Role role) {
  if (session?.staffRole == StaffRole.nurse) {
    return const [
      TabItem(AppScreen.home, L('الرئيسية', 'Home'), Icons.home_rounded),
      TabItem(
        AppScreen.specialistForms,
        L('نماذج التمريض', 'Nursing forms'),
        Icons.medical_services_rounded,
      ),
      TabItem(AppScreen.menu, L('القائمة', 'Menu'), Icons.apps_rounded),
      TabItem(AppScreen.mail, L('المراسلات', 'Mail'), Icons.mail_rounded),
      TabItem(
        AppScreen.community,
        L('المجتمع', 'Community'),
        Icons.groups_2_rounded,
      ),
    ];
  }
  final tabs = tabsByRole[role]!;
  return [
    for (final t in tabs)
      if (allowsScreen(session, t.screen))
        t
      else
        TabItem(AppScreen.home, L('الرئيسية', 'Home'), Icons.home_rounded),
  ];
}

/// A supervisor rides on the teacher's menu but has no «شعبي» or «طلابي»:
/// they watch other people's sections. Their words, by the teacher's label.
const _supervisorWords = <String, L>{
  'صفوفي اليوم': L('الشعب اليوم', 'Sections today'),
  'جدولي': L('الجدول الدراسي', 'Timetable'),
  'تسجيل الحضور': L('الحضور والغياب', 'Attendance'),
  'شعبي': L('الشعب', 'Sections'),
  'طلابي': L('طلاب الشعب', "Sections' pupils"),
  'موادي': L('المواد', 'Subjects'),
  'علامات طلابي': L('علامات الطلاب', "Pupils' marks"),
  'ترحيل علاماتي': L('ترحيل العلامات', 'Marks submission'),
  'تقارير صفوفي': L('تقارير الشعب', 'Section reports'),
};

/// The menu's groups for this person, emptied groups dropped.
List<MenuGroup> menuFor(Session? session, Role role) {
  final supervisor = session?.staffRole == StaffRole.supervisor;
  L word(L l) => supervisor ? (_supervisorWords[l.ar] ?? l) : l;
  return [
    for (final g in menuGroupsByRole[role] ?? const <MenuGroup>[])
      if (g.items.any(
        (e) => e.screen == null || allowsScreen(session, e.screen!),
      ))
        MenuGroup(word(g.title), g.icon, [
          for (final e in g.items)
            if (e.screen == null || allowsScreen(session, e.screen!))
              supervisor ? MenuEntry(word(e.label), e.icon, e.screen) : e,
        ]),
  ];
}

/// صفحات الموقع التي تقابل كل شاشة: حجبٌ على الصفحة يُغلق الشاشة أيضاً
/// (حجب الصفحات). الرئيسية والتنبيهات والملف الشخصي وكلمة المرور والمساعدة
/// والإعدادات لا تُحجب أبداً، فلا تظهر هنا.
const screenPages = <AppScreen, List<String>>{
  AppScreen.schedule: ['/app/timetable'],
  AppScreen.attendance: ['/app/attendance'],
  AppScreen.grades: ['/app/gradebook', '/app/record'],
  AppScreen.assignments: ['/app/assignments'],
  AppScreen.fees: ['/app/fees'],
  AppScreen.statement: ['/app/fees'],
  AppScreen.familyFinance: ['/app/fees'],
  AppScreen.chat: ['/app/communication'],
  AppScreen.quizzes: ['/app/quizzes'],
  AppScreen.reports: ['/app/reports'],
  AppScreen.wellbeing: ['/app/health', '/app/behaviour'],
  AppScreen.activities: ['/app/activities'],
  AppScreen.resources: ['/app/resources'],
  AppScreen.surveys: ['/app/surveys'],
  AppScreen.certificates: ['/app/certificates'],
  AppScreen.people: ['/app/students'],
  AppScreen.classes: ['/app/classes'],
  AppScreen.admissions: ['/app/admissions'],
  AppScreen.admissionRequests: ['/app/admission-requests'],
  AppScreen.transfers: ['/app/transfers'],
  AppScreen.coverTable: ['/app/day-schedule'],
  AppScreen.dutyRota: ['/app/day-schedule'],
  AppScreen.exams: ['/app/exams'],
  AppScreen.enrollment: ['/app/enrollment'],
  AppScreen.finals: ['/app/finals'],
  AppScreen.library: ['/app/library'],
  AppScreen.transport: ['/app/transport'],
  AppScreen.calendar: ['/app/calendar'],
  AppScreen.mail: ['/app/mail'],
  AppScreen.evaluations: ['/app/evaluations'],
  AppScreen.periodicEvaluations: ['/app/periodic-evaluations'],
  AppScreen.classLog: ['/app/class-log'],
  AppScreen.term: ['/app/term'],
  AppScreen.termReview: ['/app/term'],
  AppScreen.marksRecord: ['/app/record'],
  AppScreen.quarterResults: ['/app/quarter-results'],
  AppScreen.specialistForms: [
    '/app/forms/nursing',
    '/app/forms/counselling',
    '/app/forms/school',
  ],
  AppScreen.appraisal: ['/app/appraisal'],
  AppScreen.drive: ['/app/files'],
  AppScreen.classFiles: ['/app/files'],
  AppScreen.subjects: ['/app/subjects'],
  AppScreen.teachers: ['/app/teachers'],
  AppScreen.guardians: ['/app/guardians'],
  AppScreen.appointments: ['/app/appointments'],
  AppScreen.community: ['/app/community'],
  AppScreen.printRequests: ['/app/print-requests'],
  AppScreen.secretaries: ['/app/secretaries'],
  AppScreen.leadershipReports: ['/app/leadership-reports'],
  AppScreen.promotion: ['/app/promotion'],
  AppScreen.rewards: ['/app/rewards'],
  AppScreen.classMode: ['/app/class-mode'],
  AppScreen.weeklyPrep: ['/app/weekly-prep'],
  AppScreen.examSchedule: ['/app/exam-schedule'],
  AppScreen.invigilation: ['/app/exam-invigilation'],
  AppScreen.absenceReport: ['/app/absence-report'],
};

/// الحجب الذي يُغلق [screen] على صاحب الحساب، أو `null`.
Map<String, dynamic>? blockOfScreen(
  Map<String, dynamic>? data,
  AppScreen screen,
) {
  if (data == null) return null;
  final pages = screenPages[screen];
  if (pages == null) return null;
  for (final b in data.objs('blocks')) {
    if (b.flag('everything')) return b;
    final closed = asStrings(b['pages']);
    for (final page in pages) {
      if (closed.any((p) => page == p || page.startsWith('$p/'))) return b;
    }
  }
  return null;
}
