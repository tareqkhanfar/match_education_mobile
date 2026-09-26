import 'package:flutter/widgets.dart';

import '../models/models.dart';

/// نصوص الواجهة بالعربية والإنجليزية.
///
/// نستخدم جدولاً بسيطاً بدل `gen_l10n` لأن التطبيق عربي أولاً ولا يحتاج
/// جمعاً ولا تصريفاً معقّداً؛ هذا يبقي الإضافة خفيفة ومقروءة.
///
/// الاتجاه يتبع اللغة تلقائياً: العربية RTL والإنجليزية LTR.
enum AppLanguage { ar, en }

/// نص ثنائي اللغة.
///
/// تسميات التنقّل تختلف بحسب الدور («حضوري» مقابل «حضور الأبناء»)، فحفظ
/// اللغتين معاً في مكان التعريف أوضح من جدول مفاتيح منفصل يسهل أن يتباعد.
class L {
  const L(this.ar, this.en);

  final String ar;
  final String en;

  String call(AppLanguage lang) => lang == AppLanguage.en ? en : ar;

  /// النص وفق لغة الشاشة الحالية.
  String of(BuildContext context) => call(Strings.of(context).language);
}

class Strings {
  const Strings(this.language);

  final AppLanguage language;

  static const supportedLocales = [Locale('ar'), Locale('en')];

  static Strings of(BuildContext context) =>
      Localizations.of<Strings>(context, Strings) ??
      const Strings(AppLanguage.ar);

  bool get isArabic => language == AppLanguage.ar;

  String _(String ar, String en) => isArabic ? ar : en;

  // ------------------------------------------------------------ عام
  String get appName => _('Match Education', 'Match Education');
  String get retry => _('إعادة المحاولة', 'Retry');
  String get cancel => _('إلغاء', 'Cancel');
  String get save => _('حفظ', 'Save');
  String get send => _('إرسال', 'Send');
  String get search => _('بحث', 'Search');
  String get loading => _('جارٍ التحميل…', 'Loading…');
  String get noData => _('لا توجد بيانات', 'No data');

  // ------------------------------------------------------ الدخول
  String get signIn => _('تسجيل الدخول', 'Sign in');
  String get signOut => _('تسجيل الخروج', 'Sign out');
  String get emailOrId =>
      _('البريد الإلكتروني أو رقم الهوية', 'Email or ID number');
  String get password => _('كلمة المرور', 'Password');
  String get rememberPassword => _('تذكّر كلمة المرور', 'Remember password');
  String get rememberPasswordHint =>
      _('على هذا الجهاز وحده، مُعمّاة', 'On this device only, encrypted');
  String get welcome => _('مرحباً بك في', 'Welcome to');
  String get tagline => _(
    'مدرستك في جيبك — الجدول، العلامات، الحضور والرسوم في مكان واحد.',
    'Your school in your pocket — timetable, grades, attendance and fees.',
  );

  // ------------------------------------------------------ الأخطاء
  String get errNetwork => _(
    'تعذّر الاتصال بالخادم. تحقّق من اتصالك بالإنترنت.',
    'Cannot reach the server. Check your internet connection.',
  );
  String get errTimeout => _(
    'استغرق الخادم وقتاً طويلاً. حاول مرة أخرى.',
    'The server took too long. Please try again.',
  );
  String get errAuth => _(
    'انتهت الجلسة. يُرجى تسجيل الدخول من جديد.',
    'Your session expired. Please sign in again.',
  );
  String get errServer => _(
    'حدث خطأ في الخادم. تم تسجيله للمراجعة.',
    'A server error occurred. It has been logged for review.',
  );
  String get errGeneric =>
      _('تعذّر إتمام الطلب.', 'The request could not be completed.');

  // ------------------------------------------------------ الإعدادات
  String get settings => _('إعدادات التطبيق', 'App settings');
  String get darkMode => _('الوضع الداكن', 'Dark mode');
  String get languageLabel => _('اللغة', 'Language');
  String get changePassword => _('تغيير كلمة المرور', 'Change password');
  String get serverSettings => _('إعدادات الخادم', 'Server settings');
  String get language2 => _('اللغة / Language', 'اللغة / Language');
  String get changePasswordHint => _('حدّثها بانتظام', 'Update it regularly');
  String get serverLog => _('طلبات الشبكة وبياناتها', 'Requests and payloads');

  // -------------------------------------------------- الإعدادات
  String get settingsAccount => _('الحساب', 'Account');
  String get settingsAppearance => _('المظهر', 'Appearance');
  String get settingsNotifications => _('الإشعارات', 'Notifications');
  String get settingsSecurity => _('الأمان', 'Security');
  String get settingsAdvanced => _('متقدّم', 'Advanced');
  String get darkModeHint =>
      _('ألوان داكنة أريح للعين ليلاً', 'Darker colours, easier at night');
  String get biometricLock => _('القفل بالبصمة', 'Biometric lock');
  String get biometricHint => _(
    'افتح التطبيق ببصمتك أو وجهك',
    'Unlock the app with your fingerprint or face',
  );
  String get biometricUnavailable =>
      _('جهازك لا يدعم البصمة', 'This device has no biometric hardware');
  String get biometricNotEnrolled => _(
    'لم تُسجّل بصمة على هذا الجهاز — أضفها من إعدادات الهاتف ثم عُد',
    'No fingerprint or face is enrolled — add one in phone settings, then return',
  );
  String get biometricPrompt =>
      _('أكّد هويتك لفتح التطبيق', 'Confirm your identity to open the app');
  String get biometricFailed =>
      _('تعذّر التحقق — حاول مرة أخرى', 'Could not verify — try again');
  String get unlock => _('فتح', 'Unlock');
  String get locked => _('التطبيق مقفل', 'App locked');
  String get notificationSettings =>
      _('إعدادات إشعارات النظام', 'System notification settings');
  String get notificationSettingsHint => _(
    'تحكّم بأصوات الإشعارات وقنواتها',
    'Control notification sounds and channels',
  );
  String get accountSecurityHint =>
      _('الجلسات المفتوحة وسجل الدخول', 'Open sessions and sign-in history');
  String get menuAllSections => _('كل الأقسام', 'All sections');
  String get menuExpandAll => _('فتح الكل', 'Expand all');
  String get menuCollapseAll => _('طيّ الكل', 'Collapse all');
  String menuItemCount(int n) => _('$n صفحة', '$n page${n == 1 ? '' : 's'}');

  // ------------------------------------------------ اختيار الابن
  String get chooseChild => _('اختر الابن', 'Choose a child');
  String get chooseChildHint =>
      _('اضغط على الاسم لفتح ملفه', 'Tap a name to open their file');
  String get switchChild => _('تبديل الابن', 'Switch child');
  String get noChildrenLinked => _(
    'لا يوجد أبناء مرتبطون بحسابك',
    'No children are linked to your account',
  );
  String get noChildrenHint => _(
    'راجع إدارة المدرسة لربط أبنائك بحسابك',
    'Ask the school office to link your children',
  );
  // ------------------------------------------------------ الرئيسية
  String get goodMorning => _('صباح الخير', 'Good morning');
  String get goodAfternoon => _('طاب يومك', 'Good afternoon');
  String get goodEvening => _('مساء الخير', 'Good evening');
  String get nextLesson => _('حصتك القادمة', 'Next lesson');
  String get nextLessonChild => _('الحصة القادمة', 'Next lesson');
  String get noMoreLessons => _('انتهت حصص اليوم', 'No more lessons today');
  String get dayFree => _('لا حصص اليوم', 'Nothing scheduled today');
  String get quickLinks => _('وصول سريع', 'Quick links');

  // ------------------------------------------------ تحضير الحصة
  String get lessonPlan => _('تحضير الحصة', 'Lesson plan');
  String get lessonObjectives => _('أهداف الحصة', 'Objectives');
  String get lessonContent => _('محتوى الحصة', 'Lesson content');
  String get lessonHomework => _('الواجب', 'Homework');
  String get lessonResources => _('مصادر', 'Resources');
  String get noLessonPlan =>
      _('لا يوجد تحضير لهذه الحصة', 'No plan for this lesson');
  String get noLessonPlanHint => _(
    'يظهر هنا ما يكتبه المعلّم بعد اعتماده',
    'It appears here once the teacher publishes it',
  );
  String get planLabel => _('تحضير', 'Plan');

  // ------------------------------------------------ الملف الشخصي
  String get myProfile => _('ملفي الشخصي', 'My profile');
  String get profileHint => _('بياناتك وحسابك', 'Your details and account');
  String get personalDetails => _('البيانات الشخصية', 'Personal details');
  String get fieldEmail => _('البريد', 'Email');
  String get fieldPhone => _('الهاتف', 'Phone');
  String get fieldBirthDate => _('تاريخ الميلاد', 'Date of birth');
  String get fieldGender => _('الجنس', 'Gender');
  String get fieldBloodGroup => _('فصيلة الدم', 'Blood group');
  String get fieldProgram => _('الصف', 'Grade');
  String get fieldBatch => _('الشعبة', 'Section');
  String get fieldAcademicYear => _('العام الدراسي', 'Academic year');
  String get fieldDepartment => _('القسم', 'Department');
  String get fieldGroupsCount => _('عدد الشُعب', 'Sections');
  String get fieldOccupation => _('المهنة', 'Occupation');
  String get fieldChildren => _('عدد الأبناء', 'Children');
  String get fieldNumber => _('الرقم', 'ID');
  String get studentDetails => _('بيانات الطالب', 'Student details');
  String get teacherDetails => _('بيانات المعلم', 'Teacher details');
  String get guardianDetails => _('بيانات ولي الأمر', 'Guardian details');
  String get lastLogin => _('آخر دخول', 'Last sign-in');
  String get needsAttention => _('يحتاج انتباهك', 'Needs your attention');
  String get fullTimetable => _('الجدول الكامل', 'Full timetable');
  String get announcements => _('الإعلانات', 'Announcements');
  String get noLessonsToday => _('لا توجد حصص اليوم', 'No lessons today');
  String get cannotLoadPage =>
      _('تعذّر تحميل الصفحة', 'Could not load the page');
  String get checkServer =>
      _('تحقّق من الاتصال بالخادم', 'Check the server connection');
  String get now => _('الآن', 'Now');
  String get upcoming => _('قادمة', 'Upcoming');
  String get finished => _('منتهية', 'Finished');
  String get cancelled => _('ملغاة', 'Cancelled');
  String get thisTerm => _('هذا الفصل', 'This term');
  String get currentTerm => _('الفصل الحالي', 'Current term');
  String get currentDue => _('المستحق الحالي', 'Currently due');
  String get awaitingSubmission => _('بانتظار التسليم', 'Awaiting submission');

  // مؤشّرات الأداء
  String get myAverage => _('معدلي العام', 'My average');
  String get average => _('المعدل', 'Average');
  String get myAttendance => _('نسبة حضوري', 'My attendance');
  String get attendanceRate => _('نسبة الحضور', 'Attendance');
  String get dueAssignments => _('واجبات مستحقة', 'Assignments due');
  String get outstandingFees => _('رسوم متبقية', 'Fees outstanding');
  String get myClasses => _('صفوفي', 'My classes');
  String get myStudents => _('طلابي', 'My students');
  String get attendanceToday => _('حضور اليوم', 'Attendance today');
  String get toGrade => _('للتصحيح', 'To grade');
  String get studentCount => _('عدد الطلاب', 'Students');
  String get teachers => _('المعلمون', 'Teachers');
  String get sections => _('الشعب', 'Sections');

  // إجراءات سريعة
  String get submitWork => _('تسليم واجب', 'Submit work');
  String get myTimetable => _('جدولي', 'My timetable');
  String get myQuizzes => _('اختباراتي', 'My quizzes');
  String get myGrades => _('علاماتي', 'My grades');
  String get myMessages => _('رسائلي', 'My messages');
  String get subjectResources => _('مصادر المواد', 'Resources');
  String get payFees => _('دفع الرسوم', 'Pay fees');
  String get attendance => _('الحضور', 'Attendance');
  String get grades => _('العلامات', 'Grades');
  String get messageTeacher => _('رسالة للمعلم', 'Message a teacher');
  String get bus => _('الباص', 'Bus');
  String get alerts => _('التنبيهات', 'Alerts');

  // ------------------------------------------------------ الحضور
  String get termAttendanceRate =>
      _('نسبة الحضور هذا الفصل', 'Attendance this term');
  String get daysPresent => _('يوم حضور', 'Days present');
  String get excused => _('بعذر', 'Excused');
  String get absence => _('غياب', 'Absence');
  String get present => _('حاضر', 'Present');
  String get partial => _('جزئي', 'Partial');
  String get noAttendanceYet =>
      _('لا يوجد سجل حضور بعد', 'No attendance recorded yet');
  String get cannotLoadAttendance =>
      _('تعذّر تحميل سجل الحضور', 'Could not load attendance');

  // ------------------------------------------------------ العلامات
  String get overallAverage => _('المعدل العام', 'Overall average');
  String get fullRecord => _('السجل الأكاديمي الكامل', 'Full academic record');
  String get academicRecord => _('السجل الأكاديمي', 'Academic record');
  String get noGradesYet =>
      _('لا توجد علامات منشورة بعد', 'No grades published yet');
  String get gradesAppearWhenPublished => _(
    'تظهر العلامات هنا فور اعتمادها من المعلمين',
    'Grades appear here once teachers publish them',
  );
  String get cannotLoadGrades =>
      _('تعذّر تحميل العلامات', 'Could not load grades');
  String get cannotLoadRecord =>
      _('تعذّر تحميل السجل', 'Could not load the record');
  String get noRecordYet => _('لا يوجد سجل بعد', 'No record yet');
  String get cumulativeAverage => _('المعدل التراكمي', 'Cumulative average');
  String get noFinalsYet =>
      _('لا توجد نتائج نهائية بعد', 'No final results yet');
  String get finalsAppearWhenApproved => _(
    'تظهر هنا نتائج الفصول بعد اعتمادها',
    'Term results appear here once approved',
  );
  String get cannotLoadFinals =>
      _('تعذّر تحميل العلامات النهائية', 'Could not load final results');

  // ------------------------------------------------------ الواجبات
  String get due => _('المستحقة', 'Due');
  String get submitted => _('المُسلّمة', 'Submitted');
  String get graded => _('المصححة', 'Graded');
  String get notSubmitted => _('لم يُسلّم', 'Not submitted');
  String get submittedOne => _('مُسلّم', 'Submitted');
  String get gradedOne => _('مُصحّح', 'Graded');
  String get submitAssignment => _('تسليم الواجب', 'Submit assignment');
  String get writeAnswer => _('اكتب إجابتك هنا…', 'Write your answer…');
  String get camera => _('الكاميرا', 'Camera');
  String get fromGallery => _('من المعرض', 'From gallery');
  String get uploading => _('جارٍ الرفع…', 'Uploading…');
  String get sendSubmission => _('إرسال التسليم', 'Send submission');
  String get writeOrAttach =>
      _('اكتب إجابتك أو أرفق ملفاً', 'Write an answer or attach a file');
  String get submissionSent =>
      _('تم إرسال التسليم للمعلم', 'Submission sent to your teacher');
  String get noDueAssignments =>
      _('لا توجد واجبات مستحقة', 'No assignments due');
  String get noSubmittedYet =>
      _('لم تُسلّم أي واجب بعد', 'Nothing submitted yet');
  String get noGradedAssignments =>
      _('لا توجد واجبات مصححة', 'No graded assignments');
  String get cannotLoadAssignments =>
      _('تعذّر تحميل الواجبات', 'Could not load assignments');
  String get cannotOpenCamera =>
      _('تعذّر فتح الكاميرا', 'Could not open the camera');
  String get cannotPickFile => _('تعذّر اختيار الملف', 'Could not pick a file');
  String get uploadFailed => _('تعذّر رفع الملف', 'Upload failed');

  // ------------------------------------------------------ الرسوم
  String get totalOutstanding => _('إجمالي المتبقي', 'Total outstanding');
  String get payNow => _('دفع الآن', 'Pay now');
  String get noInvoices => _('لا توجد فواتير', 'No invoices');
  String get cannotLoadFees => _('تعذّر تحميل الرسوم', 'Could not load fees');

  // ------------------------------------------------ المالية
  String get statementTitle => _('كشف الحساب', 'Statement of account');
  String get cannotLoadStatement =>
      _('تعذّر تحميل كشف الحساب', 'Could not load the statement');
  String get balanceDue => _('الرصيد المستحق', 'Balance due');
  String get billedLabel => _('المطلوب', 'Billed');
  String get paidLabel => _('المدفوع', 'Paid');
  String get overdueLabel => _('متأخر السداد', 'Overdue');
  String get creditedLabel => _('الخصومات', 'Credits');
  String get lastPaymentOn => _('آخر دفعة', 'Last payment');
  String get noPaymentsYet => _('لا دفعات بعد', 'No payments yet');
  String get noTransactions => _(
    'لا توجد حركات مالية على هذا الحساب',
    'No transactions on this account',
  );
  String get transactions => _('الحركات', 'Transactions');
  String get runningBalance => _('الرصيد', 'Balance');
  String get kindInvoice => _('فاتورة', 'Invoice');
  String get kindPayment => _('دفعة', 'Payment');
  String get kindCredit => _('إشعار دائن', 'Credit note');
  String get kindAdjustment => _('تسوية', 'Adjustment');
  String invoiceDueOn(String date) =>
      isArabic ? 'الاستحقاق $date' : 'Due $date';
  String get allChildrenFinance =>
      _('التقرير المالي لكل الأبناء', 'All children — financial report');
  String get familyTotal => _('مجموع العائلة', 'Family total');
  String get perChild => _('لكل ابن', 'Per child');
  String get openStatement => _('عرض كشف الحساب', 'Open statement');
  String paidPercent(int p) => isArabic ? 'سُدّد $p٪' : '$p% paid';

  /// عدد الفواتير بصيغة عربية سليمة: «فاتورتان» لا «2 فاتورة».
  String invoicesCount(int n) {
    if (!isArabic) return n == 1 ? '1 invoice' : '$n invoices';
    if (n == 0) return 'لا فواتير';
    if (n == 1) return 'فاتورة واحدة';
    if (n == 2) return 'فاتورتان';
    if (n <= 10) return '$n فواتير';
    return '$n فاتورة';
  }

  String get nothingBilled =>
      _('لم تصدر عليه فواتير بعد', 'Nothing billed yet');
  String get settled => _('مسدَّد بالكامل', 'Fully paid');
  String get pickGrade => _('اختر الصف', 'Choose a grade');
  String get pickStudents => _('اختر الطلاب', 'Choose students');
  String get pickAtLeastOneStudent =>
      _('اختر طالباً واحداً على الأقل', 'Choose at least one student');
  String get gradeAudienceNote => _(
    'يظهر لكل طلاب هذا الصف وأولياء أمورهم في جميع شعبه.',
    'Shown to every student of this grade and their families.',
  );
  String get teachersAudienceNote => _(
    'يظهر للمعلمين والإدارة فقط، ولا يراه الطلاب ولا أولياء الأمور.',
    'Shown to teachers and the office only — not students or families.',
  );
  String studentsChosen(int n) =>
      isArabic ? 'اختيار الطلاب ($n)' : 'Choose students ($n)';
  String get done => _('تم', 'Done');
  String get newActivity => _('نشاط جديد', 'New activity');
  String get activityTitleLabel => _('عنوان النشاط', 'Activity title');
  String get activityKind => _('نوع النشاط', 'Type');
  String get activityDate => _('التاريخ', 'Date');
  String get activityFrom => _('من', 'From');
  String get activityTo => _('إلى', 'To');
  String get activityPlace => _('المكان', 'Place');
  String get activityOpenTo => _('مفتوح لـ', 'Open to');
  String get activityWholeSchool => _('المدرسة كاملة', 'The whole school');
  String get activityOneGrade => _('صف محدّد', 'One grade');
  String get activityOneSection => _('شعبة محدّدة', 'One section');
  String get activityCapacity =>
      _('العدد الأقصى (0 = مفتوح)', 'Capacity (0 = open)');
  String get activityDetails => _('التفاصيل', 'Details');
  String get activityPublishNow =>
      _('فتح التسجيل الآن', 'Open registration now');
  String get activitySaved => _('تم حفظ النشاط', 'Activity saved');
  String get activityNeedsTitle =>
      _('عنوان النشاط مطلوب', 'A title is required');
  String get activityNeedsDate => _('اختر التاريخ', 'Choose a date');
  String get activityNeedsTarget =>
      _('اختر الشعبة أو الصف', 'Choose the section or grade');
  String get tabTransactions => _('الحركات', 'Transactions');
  String get tabTerms => _('حسب الفصل', 'By term');
  String get tabInstallments => _('الأقساط', 'Installments');
  String get tabPayments => _('الدفعات', 'Payments');
  String get discountsLabel => _('الخصومات', 'Discounts');
  String get returnsLabel => _('المرتجعات', 'Returns');
  String get creditBalance => _('رصيد دائن لكم', 'Credit in your favour');
  String advancesNote(String amount) => isArabic
      ? 'يشمل $amount دفعات لم تُخصَّص لفواتير بعد'
      : 'Includes $amount paid but not yet set against an invoice';
  String get kindReturn => _('مرتجع', 'Return');
  String get kindRefund => _('مبلغ مُعاد', 'Refund');
  String get kindOpening => _('رصيد افتتاحي', 'Opening balance');
  String get kindJournal => _('قيد', 'Journal');
  String get colItem => _('الصنف', 'Item');
  String get colQty => _('الكمية', 'Qty');
  String get colPrice => _('السعر', 'Price');
  String get colAmount => _('المبلغ', 'Amount');
  String get grossLabel => _('الإجمالي قبل الخصم', 'Gross');
  String get itemDiscountLabel => _('خصم الأصناف', 'Item discounts');
  String invoiceDiscountLabel(String pct) =>
      isArabic ? 'خصم على الفاتورة$pct' : 'Invoice discount$pct';
  String get roundingLabel => _('تقريب', 'Rounding');
  String get invoiceTotal => _('إجمالي الفاتورة', 'Invoice total');
  String get paidAtSaleLabel => _('مدفوع عند الشراء', 'Paid at purchase');
  String get remainingOnInvoice =>
      _('المتبقي من الفاتورة', 'Left on this invoice');
  String get discountTag => _('خصم', 'Discount');
  String get paymentMode => _('طريقة الدفع', 'Method');
  String get referenceNo => _('رقم المرجع', 'Reference');
  String get allocatedTo => _('خُصّصت لـ', 'Set against');
  String get unallocatedLabel => _('رصيد دائن غير مخصّص', 'Not yet allocated');
  String get installmentPaid => _('مسدَّد', 'Paid');
  String get installmentPartly => _('مسدَّد جزئياً', 'Part paid');
  String get installmentDue => _('مستحق', 'Due');
  String get installmentOverdue => _('متأخر', 'Overdue');
  String installmentOf(int n, int of) =>
      isArabic ? 'القسط $n من $of' : 'Installment $n of $of';
  String get noInstallments => _('لا توجد أقساط', 'No installments');
  String get noPayments => _('لا توجد دفعات', 'No payments');
  String get noTerms => _('لا توجد فواتير لأي فصل', 'No term invoices');
  String get adjustmentsLabel => _('تسويات', 'Adjustments');
  String get termOutstanding => _('المتبقي للفصل', 'Left for the term');
  String get elsewhereTitle => _(
    'فواتير باسم الطالب على حساب آخر',
    "Invoices for this student on another account",
  );
  String elsewhereLine(String customer) => isArabic
      ? 'على حساب: $customer — خارج هذا الرصيد'
      : 'On the account of $customer — not in this balance';
  String get dueNow => _('مستحق الآن', 'Due now');
  String get dueOnLabel => _('الاستحقاق', 'Due');
  String get returnTotal => _('إجمالي المرتجع', 'Return total');
  String get againstInvoice => _('على الفاتورة', 'Against invoice');
  String get singlePayment => _('دفعة واحدة', 'Single payment');
  String get termCredit => _('رصيد دائن للفصل', 'Credit for the term');

  String get paid => _('مدفوع', 'Paid');
  String get late => _('متأخر', 'Overdue');

  // ------------------------------------------------------ الرسائل
  String get newMessage => _('رسالة جديدة', 'New message');
  String get searchConversations =>
      _('ابحث في المحادثات والإعلانات', 'Search messages and news');
  String get noConversations => _('لا توجد محادثات', 'No conversations');
  String get noSearchResults => _('لا نتائج للبحث', 'No results');
  String get writeMessage => _('اكتب رسالتك…', 'Write your message…');
  String get messageSent => _('تم إرسال الرسالة', 'Message sent');
  String get pickRecipient =>
      _('اختر المستلم أولاً', 'Choose a recipient first');
  String get writeMessageBody => _('اكتب نص الرسالة', 'Write the message');
  String get subjectOptional => _('الموضوع (اختياري)', 'Subject (optional)');
  String get searchRecipient => _('ابحث عن مستلم', 'Search recipients');
  String get noMessages => _('لا توجد رسائل', 'No messages');
  String get cannotLoadMessages =>
      _('تعذّر تحميل الرسائل', 'Could not load messages');
  String get cannotLoadContacts =>
      _('تعذّر تحميل جهات الاتصال', 'Could not load contacts');

  // ------------------------------------------------------ التنبيهات
  String get noAlerts => _('لا توجد تنبيهات', 'No alerts');
  String get allGood => _('كل شيء على ما يرام', 'Everything is fine');
  String get acknowledged => _('تم الاطلاع', 'Acknowledged');
  String get alertAcknowledged =>
      _('تم الاطلاع على التنبيه', 'Alert acknowledged');
  String get cannotLoadAlerts =>
      _('تعذّر تحميل التنبيهات', 'Could not load alerts');
  String get warning => _('إنذار', 'Warning');
  String get notice => _('تنبيه', 'Notice');
  String get note => _('ملاحظة', 'Note');

  // ------------------------------------------------ وصفيّات الرئيسية
  String get schoolWide => _('على مستوى المدرسة', 'School-wide');
  String get teachingStaff => _('الكادر التعليمي', 'Teaching staff');
  String get sectionUnit => _('شعبة', 'sections');
  String get inMyClasses => _('في صفوفي', 'In my classes');
  String get fromMyClasses => _('من صفوفي', 'From my classes');
  String get awaitingYou => _('تسليم بانتظارك', 'Awaiting you');
  String get assignmentsAwaiting =>
      _('واجبات بانتظار التسليم', 'Assignments awaiting submission');
  String get submissionsAwaitingGrading =>
      _('تسليمات بانتظار التصحيح', 'Submissions awaiting grading');
  String get takeLessonAttendance =>
      _('تسجيل حضور الحصص', 'Take lesson attendance');
  String get lowAttendance => _('نسبة الحضور منخفضة', 'Attendance is low');
  String get attendanceBelowAverage =>
      _('الحضور اليوم دون المتوسط', "Today's attendance is below average");
  String get followUpFees => _('متابعة الرسوم', 'Follow up on fees');
  String get overdueInvoices => _('الفواتير المتأخرة', 'Overdue invoices');
  String get surveyAwaitingYou =>
      _('استبيان بانتظار رأيك', 'A survey is waiting for you');
  String get takeAttendance => _('تسجيل الحضور', 'Take attendance');
  String get enterGrades => _('رصد العلامات', 'Enter grades');
  String get newAssignment => _('واجب جديد', 'New assignment');
  String get messagesShort => _('رسائل', 'Messages');
  String get reportsShort => _('التقارير', 'Reports');
  String get newAnnouncement => _('إعلان جديد', 'New announcement');
  String get studentsShort => _('الطلاب', 'Students');
  String get feesShort => _('الرسوم', 'Fees');
  String get settingsShort => _('الإعدادات', 'Settings');
  String get collectFees => _('قبض رسوم', 'Collect fees');
  String get newApplication => _('طلب التحاق', 'New application');
  String get issueDocument => _('إصدار وثيقة', 'Issue a document');
  String get absenceAlert => _('تنبيه غياب', 'Absence alert');

  // ------------------------------------------------ السلوك والصحة
  String get behaviour => _('السلوك', 'Behaviour');
  String get healthFile => _('الملف الصحي', 'Health file');
  String get behaviourBalance => _('رصيد السلوك', 'Behaviour points');
  String get positiveNote => _('ملاحظة إيجابية', 'Positive note');
  String get negativeNote => _('ملاحظة سلبية', 'Negative note');
  String get positive => _('إيجابي', 'Positive');
  String get negative => _('سلبي', 'Negative');
  String get recordNote => _('تسجيل ملاحظة', 'Record a note');
  String get recordBehaviourNote =>
      _('تسجيل ملاحظة سلوكية', 'Record a behaviour note');
  String get noteSaved => _('تم تسجيل الملاحظة', 'Note saved');
  String get noteDescription => _('وصف الملاحظة…', 'Describe the note…');
  String get saveNote => _('حفظ الملاحظة', 'Save note');
  String get notifyGuardian => _('إبلاغ ولي الأمر', 'Notify the guardian');
  String get guardianNotified => _('أُبلغ ولي الأمر', 'Guardian notified');
  String get points => _('النقاط', 'Points');
  String get noteType => _('النوع', 'Type');
  String get section => _('الشعبة', 'Section');
  String get student => _('الطالب', 'Student');
  String get pickStudentFirst =>
      _('اختر الطالب أولاً', 'Choose a student first');
  String get noBehaviourNotes =>
      _('لا توجد ملاحظات سلوكية', 'No behaviour notes');
  String get noNotesYet =>
      _('لم تُسجَّل أي ملاحظة حتى الآن', 'No notes recorded yet');
  String get cannotLoadBehaviour =>
      _('تعذّر تحميل سجل السلوك', 'Could not load behaviour');
  String get cannotLoadHealth =>
      _('تعذّر تحميل الملف الصحي', 'Could not load the health file');
  String get noHealthFiles => _('لا توجد ملفات صحية', 'No health files');
  String get allergy => _('حساسية', 'Allergy');
  String get chronicConditions => _('أمراض مزمنة', 'Chronic conditions');
  String get medications => _('أدوية', 'Medications');
  String get emergency => _('طوارئ', 'Emergency');
  String get clinicVisitsTitle => _('زيارات العيادة', 'Clinic visits');
  String get visit => _('زيارة', 'Visit');
  String get noSectionsAssigned =>
      _('لا توجد شعب مسندة إليك', 'No sections assigned to you');
  String get noStudentsInSection =>
      _('لا يوجد طلاب في هذه الشعبة', 'No students in this section');

  // ------------------------------------------------ الواجبات (تكملة)
  String get needsGrading => _('بحاجة لتصحيح', 'Needs grading');
  String get open => _('مفتوحة', 'Open');
  String get closed => _('مغلقة', 'Closed');
  String get complete => _('مكتمل', 'Complete');
  String get noSubmissionsToGrade =>
      _('لا توجد تسليمات بانتظار التصحيح', 'No submissions to grade');
  String get noOpenAssignments =>
      _('لا توجد واجبات مفتوحة', 'No open assignments');
  String get noClosedAssignments =>
      _('لا توجد واجبات مغلقة', 'No closed assignments');

  // ------------------------------------------------ الحضور (تكملة)
  String get saveAttendance => _('حفظ الحضور', 'Save attendance');
  String get allMarkedPresent =>
      _('تم تعليم الجميع حاضرين', 'Everyone marked present');
  String get cannotLoadRegister =>
      _('تعذّر تحميل الكشف', 'Could not load the register');
  String get sectionsAppearHere => _(
    'تظهر هنا الشعب التي تُدرّسها لتسجيل الحضور',
    'Sections you teach appear here for attendance',
  );
  String get todayRecord => _('سجل اليوم', "Today's record");

  // ------------------------------------------------ الرسوم (تكملة)
  String get amountDue => _('المبلغ المستحق', 'Amount due');
  String get feeInvoice => _('فاتورة رسوم', 'Fee invoice');
  String get creditCard => _('بطاقة ائتمان', 'Credit card');
  String get mobileWallet => _('محفظة جوال', 'Mobile wallet');
  String get bankTransfer => _('حوالة بنكية', 'Bank transfer');
  String get continuePayment => _('متابعة الدفع', 'Continue to payment');
  String get onlinePaymentSoon => _(
    'الدفع الإلكتروني ضمن المرحلة القادمة',
    'Online payment is coming in the next phase',
  );

  // ------------------------------------------------ طلبات الالتحاق
  String get applied => _('مقدَّم', 'Applied');
  String get approved => _('مقبول', 'Approved');
  String get rejected => _('مرفوض', 'Rejected');
  String get admitted => _('مُسجَّل', 'Admitted');
  String get searchByNameOrId =>
      _('ابحث بالاسم أو رقم الهوية', 'Search by name or ID');
  String get noApplications => _('لا توجد طلبات', 'No applications');
  String get cannotLoadApplications =>
      _('تعذّر تحميل الطلبات', 'Could not load applications');
  String get cannotLoadApplication =>
      _('تعذّر تحميل الطلب', 'Could not load the application');
  String get availableActions => _('الإجراءات المتاحة', 'Available actions');
  String get admitStudent => _('تسجيل الطالب', 'Admit the student');
  String get admit => _('تسجيل', 'Admit');
  String get admitWarning => _(
    'سيتم إنشاء سجل الطالب وحسابات الدخول له ولولي أمره. ',
    'This creates the student record and sign-in accounts for them and their guardian. ',
  );
  String get cannotUndo =>
      _('لا يمكن التراجع عن هذا الإجراء.', 'This cannot be undone.');
  String get admittedTitle => _('تم التسجيل', 'Admitted');
  String get credentialsCopied =>
      _('تم نسخ بيانات الدخول', 'Sign-in details copied');
  String get passwordsShownOnce => _(
    'كلمات المرور تظهر هذه المرة فقط. احفظها أو سلّمها للأهل الآن.',
    'Passwords are shown only once. Save them or hand them over now.',
  );
  String get studentRecordCreated =>
      _('تم إنشاء سجل الطالب.', 'The student record was created.');
  String get account => _('حساب', 'Account');
  String get idNumber => _('رقم الهوية', 'ID number');
  String get appliedOn => _('تاريخ التقديم', 'Applied on');
  String get mobile => _('الجوال', 'Mobile');
  String get email => _('البريد', 'Email');
  String get status => _('الحالة', 'Status');
  String get grade => _('الصف', 'Grade');

  // ------------------------------------------------ السجلات
  String get students => _('الطلاب', 'Students');
  String get guardians => _('أولياء الأمور', 'Guardians');
  String get guardiansOf => _('أولياء الأمر', 'Guardians');
  String get searchStudents =>
      _('ابحث بالاسم أو رقم الطالب', 'Search by name or student number');
  String get searchTeacher => _('ابحث عن معلم', 'Search teachers');
  String get searchGuardian => _('ابحث عن ولي أمر', 'Search guardians');
  String get noStudents => _('لا يوجد طلاب', 'No students');
  String get noTeachers => _('لا يوجد معلمون', 'No teachers');
  String get noGuardians => _('لا يوجد أولياء أمور', 'No guardians');
  String get cannotLoadStudents =>
      _('تعذّر تحميل الطلاب', 'Could not load students');
  String get cannotLoadTeachers =>
      _('تعذّر تحميل المعلمين', 'Could not load teachers');
  String get cannotLoadGuardians =>
      _('تعذّر تحميل أولياء الأمور', 'Could not load guardians');
  String get cannotLoadProfile =>
      _('تعذّر تحميل الملف', 'Could not load the profile');
  String get studentNumber => _('رقم الطالب', 'Student number');
  String get birthDate => _('تاريخ الميلاد', 'Date of birth');
  String get phone => _('الهاتف', 'Phone');
  String get remaining => _('المتبقي', 'Outstanding');
  String get inactive => _('غير نشط', 'Inactive');
  String get noAccount => _('بلا حساب', 'No account');
  String get noSections => _('بلا شعب', 'No sections');
  String get allGrades => _('كل الصفوف', 'All grades');

  // ------------------------------------------------ القائمة
  String get signOutQuestion =>
      _('هل تريد الخروج من حسابك؟', 'Sign out of your account?');
  String get exit => _('خروج', 'Sign out');
  String get pushNotifications => _('إشعارات Push', 'Push notifications');
  String get pushSubtitle =>
      _('الحضور، العلامات والرسوم', 'Attendance, grades and fees');
  String get biometricLogin =>
      _('الدخول بالبصمة / Face ID', 'Fingerprint / Face ID');
  String get biometricSubtitle =>
      _('بدلاً من كلمة المرور', 'Instead of a password');
  String get offlineMode => _('الوضع دون اتصال', 'Offline mode');
  String get offlineSubtitle =>
      _('تنزيل الجدول والعلامات', 'Download timetable and grades');
  String get appearance => _('مظهر التطبيق', 'App appearance');

  // ------------------------------------------------ الأنشطة
  String get registerMe => _('سجّلني', 'Register me');
  String get registered => _('مسجَّل', 'Registered');
  String get listFull => _('القائمة مكتملة', 'The list is full');
  String get full => _('مكتمل', 'Full');
  String get needsGuardianConsent =>
      _('يتطلّب موافقة ولي الأمر', 'Requires guardian consent');
  String get iConsent =>
      _('أوافق على مشاركة ابني', 'I consent to my child taking part');
  String get consentRecorded =>
      _('تم تسجيل موافقتك', 'Your consent was recorded');
  String get consented => _('موافق', 'Consented');
  String get awaitingConsent => _('بانتظار الموافقة', 'Awaiting consent');
  String get registrationCancelled =>
      _('تم إلغاء التسجيل', 'Registration cancelled');
  String get noActivities => _('لا توجد أنشطة', 'No activities');
  String get activitiesAppearHere => _(
    'تظهر هنا الرحلات والأنشطة عند فتح التسجيل',
    'Trips and activities appear here when sign-up opens',
  );
  String get cannotLoadActivities =>
      _('تعذّر تحميل الأنشطة', 'Could not load activities');
  String get cannotLoadParticipants =>
      _('تعذّر تحميل المشاركين', 'Could not load participants');
  String get noParticipantsYet =>
      _('لا يوجد مشاركون بعد', 'No participants yet');

  // ------------------------------------------------ أمان الحساب
  String get lastSignIn => _('آخر دخول', 'Last sign-in');
  String get signInLog => _('سجل الدخول', 'Sign-in log');
  String get noSignInLog => _('لا يوجد سجل دخول', 'No sign-in history');
  String get endOtherSessions =>
      _('إنهاء الجلسات الأخرى', 'End other sessions');
  String get endOthers => _('إنهاء الأخرى', 'End others');
  String get endAction => _('إنهاء', 'End');
  String get otherSessionsEnded =>
      _('تم إنهاء الجلسات الأخرى', 'Other sessions ended');
  String get endSessionsWarning => _(
    'سيتم تسجيل الخروج من كل الأجهزة الأخرى. تبقى جلستك الحالية مفتوحة.',
    'You will be signed out on every other device. This one stays signed in.',
  );
  String get thisDevice => _('هذا الجهاز', 'This device');
  String get device => _('جهاز', 'Device');
  String get signInSuccess => _('دخول ناجح', 'Successful sign-in');
  String get signOutEvent => _('تسجيل خروج', 'Sign-out');
  String get failedAttempt => _('محاولة فاشلة', 'Failed attempt');
  String get cannotLoadSecurity =>
      _('تعذّر تحميل بيانات الأمان', 'Could not load security data');

  // ------------------------------------------------ العلامات (تكملة)
  String get excellent => _('ممتاز', 'Excellent');
  String get veryGood => _('جيد جداً', 'Very good');
  String get good => _('جيد', 'Good');
  String get acceptable => _('مقبول', 'Acceptable');
  String get weak => _('ضعيف', 'Weak');

  // ------------------------------------------------ الاستبيانات
  String get startSurvey => _('ابدأ الاستبيان', 'Start survey');
  String get answered => _('تمّت الإجابة', 'Answered');
  String get anonymous => _('مجهول', 'Anonymous');
  String get thanksAnswerSent =>
      _('شكراً — تم إرسال إجابتك', 'Thank you — your answer was sent');
  String get noSurveys => _('لا توجد استبيانات', 'No surveys');
  String get noQuestions => _('لا توجد أسئلة', 'No questions');
  String get cannotLoadSurveys =>
      _('تعذّر تحميل الاستبيانات', 'Could not load surveys');
  String get cannotLoadQuestions =>
      _('تعذّر تحميل الأسئلة', 'Could not load questions');
  String get yes => _('نعم', 'Yes');
  String get no => _('لا', 'No');
  String get messageBody => _('نص الرسالة…', 'Message…');

  // ------------------------------------------------ المراسلات
  String get mail => _('المراسلات', 'Mail');
  String get compose => _('رسالة جديدة', 'New message');
  String get replyAction => _('رد', 'Reply');
  String get mailActions => _('إجراءات الرسالة', 'Message actions');
  String get developedBy => _('برمجة وتطوير:', 'Developed by:');
  String get developerName => _(
    'شركة ماتش سيستمز لحلول الأنظمة التكنولوجية',
    'Match Systems for Technology Systems Solutions',
  );
  String get aboutApp => _('حول التطبيق', 'About the app');
  String get starAction => _('إضافة للمميّزة', 'Star');
  String get unstarAction => _('إزالة من المميّزة', 'Unstar');
  String get archiveAction => _('أرشفة', 'Archive');
  String get unarchiveAction => _('إرجاع من الأرشيف', 'Move out of archive');
  String get markReadAction => _('تعليم كمقروءة', 'Mark as read');
  String get markUnreadAction => _('تعليم كغير مقروءة', 'Mark as unread');
  String get moveToTrash => _('نقل إلى المحذوفات', 'Move to trash');
  String get restoreAction => _('استعادة', 'Restore');
  String get confirmDeleteDraft => _(
    'حذف هذه المسودة نهائياً؟ لا يمكن التراجع.',
    'Delete this draft for good? This cannot be undone.',
  );
  String get starredDone => _('أُضيفت إلى المميّزة', 'Starred');
  String get unstarredDone => _('أُزيلت من المميّزة', 'Unstarred');
  String get archivedDone => _('نُقلت إلى الأرشيف', 'Archived');
  String get unarchivedDone => _('أُعيدت من الأرشيف', 'Moved out of archive');
  String get trashedDone => _('نُقلت إلى المحذوفات', 'Moved to trash');
  String get restoredDone => _('تمت الاستعادة', 'Restored');
  String get readDone => _('عُلّمت كمقروءة', 'Marked as read');
  String get unreadDone => _('عُلّمت كغير مقروءة', 'Marked as unread');
  String get draftDeletedDone => _('حُذفت المسودة', 'Draft deleted');
  String get allMailReadDone =>
      _('عُلّمت كل الرسائل كمقروءة', 'All messages marked as read');
  String get mailSwipeHint => _(
    'اضغط مطوّلاً على أي رسالة لكل الإجراءات',
    'Press and hold a message for every action',
  );
  String get subject => _('الموضوع', 'Subject');
  String get to => _('إلى', 'To');
  String get audience => _('الجمهور', 'Audience');
  String get pickAudience => _('اختر الجمهور', 'Choose an audience');
  String get orPickPeople => _('أو اختر أشخاصاً', 'Or pick people');
  String get saveDraft => _('حفظ كمسودة', 'Save draft');
  String get draftSaved => _('تم حفظ المسودة', 'Draft saved');
  String get attachments => _('المرفقات', 'Attachments');
  String get addAttachment => _('إرفاق ملف', 'Attach a file');
  String get narrowToSections =>
      _('تضييق على شعب محددة', 'Narrow to specific sections');
  String get recipientsRequired => _(
    'اختر جمهوراً أو مستلماً واحداً على الأقل',
    'Choose an audience or at least one recipient',
  );
  String get bodyRequired => _('اكتب نص الرسالة', 'Write the message body');
  String get deleteDraftAction => _('حذف المسودة', 'Delete draft');
  String get draftDeleted => _('تم حذف المسودة', 'Draft deleted');
  String get noReplyAllowed =>
      _('لا يمكن الرد على هذه الرسالة', 'This message cannot be replied to');
  String get scheduledFor => _('سترسل في', 'Will be sent on');
  String get cannotLoadMessage =>
      _('تعذّر تحميل الرسالة', 'Could not load the message');

  // ------------------------------------------------ المجتمع والمعرض
  String get community => _('مجتمع المدرسة', 'School community');
  String get gallery => _('معرض الصور', 'Photo gallery');
  String get newPost => _('منشور جديد', 'New post');
  String get postTitle => _('عنوان المنشور', 'Post title');
  String get writeComment => _('اكتب تعليقاً…', 'Write a comment…');
  String get comments => _('التعليقات', 'Comments');
  String get noComments => _('لا تعليقات بعد', 'No comments yet');
  String get commentsClosed => _('التعليقات مغلقة', 'Comments are closed');
  String get pushOn => _(
    'ستصلك إشعارات الرسائل والتنبيهات والإعلانات',
    'You will be notified of messages, alerts and announcements',
  );
  String get pushDenied => _(
    'لم يُمنح الإذن — يمكنك تفعيله من إعدادات النظام',
    'Permission not granted — you can enable it in system settings',
  );
  String get pushOffHint => _(
    'لإيقاف الإشعارات استخدم إعدادات النظام للتطبيق',
    'To turn notifications off, use the system settings for this app',
  );

  String get menuSearchHint => _('ابحث عن شاشة…', 'Search for a screen…');
  String get menuFrequent => _('الأكثر استخداماً', 'Most used');
  String get menuNoMatch => _('لا شاشة بهذا الاسم', 'No screen by that name');
  String get menuNoMatchHint => _(
    'جرّب كلمة أخرى، أو امسح البحث لتصفّح الأقسام',
    'Try another word, or clear the search to browse',
  );

  String get noPosts => _('لا منشورات بعد', 'Nothing posted yet');
  String get noPostsHint => _(
    'ستظهر هنا إنجازات الصف وأخباره',
    'Class achievements and news will appear here',
  );
  String get noAlbums => _('لا ألبومات بعد', 'No albums yet');
  String get photos => _('صور', 'Photos');
  String get pinned => _('مثبّت', 'Pinned');
  String get edit => _('تعديل', 'Edit');
  String get delete => _('حذف', 'Delete');
  String get show => _('إظهار', 'Show');
  String get hiddenByModerator =>
      _('تعليق مخفي من الإدارة', 'Hidden by a moderator');
  String get publishNow => _('نشر الآن', 'Publish now');
  String get keepAsDraft => _('إبقاؤه مسودة', 'Keep as a draft');
  String get allowComments => _('السماح بالتعليقات', 'Allow comments');
  String get pinToTop => _('تثبيت في الأعلى', 'Pin to the top');
  String get pickClass => _('اختر الشعبة', 'Choose a class');
  String get pickStudent => _('اختر الطالب', 'Choose a student');
  String get postSaved => _('تم حفظ المنشور', 'Post saved');
  String maxPhotos(int n) => isArabic
      ? 'الحد الأقصى $n صور للمنشور الواحد'
      : 'At most $n photos per post';
  String get draft => _('مسودة', 'Draft');
  String get all => _('الكل', 'All');
  String get noClasses => _('لا شعب مسندة إليك', 'No classes assigned to you');
  String get hideComment => _('إخفاء التعليق', 'Hide comment');
  String get deletePostAction => _('حذف المنشور', 'Delete post');
  String get confirmDeletePost => _(
    'سيُحذف المنشور وتعليقاته نهائياً.',
    'The post and its comments will be permanently deleted.',
  );
  String get addPhoto => _('إضافة صورة', 'Add a photo');

  // ------------------------------------------- الإبلاغ والحظر

  String get more => _('المزيد', 'More');
  String get report => _('إبلاغ', 'Report');
  String get reportContent => _('الإبلاغ عن محتوى', 'Report content');
  String get reportComment =>
      _('الإبلاغ عن هذا التعليق', 'Report this comment');
  String get reportMessage =>
      _('الإبلاغ عن هذه الرسالة', 'Report this message');
  String get reportWhy => _('ما سبب البلاغ؟', 'Why are you reporting this?');
  String get reportDetails =>
      _('تفاصيل إضافية (اختياري)', 'More details (optional)');
  String get sendReport => _('إرسال البلاغ', 'Send report');
  String get reportSent => _(
    'تم استلام البلاغ. تراجع إدارة المدرسة البلاغات خلال ٢٤ ساعة.',
    'Report received. The school reviews reports within 24 hours.',
  );
  String get reportAlready =>
      _('سبق أن أبلغت عن هذا المحتوى.', 'You have already reported this.');
  String get reasonAbuse => _('إساءة أو لغة مسيئة', 'Abusive language');
  String get reasonHarassment => _('تحرّش أو تنمّر', 'Harassment or bullying');
  String get reasonSpam => _('رسائل مزعجة أو دعائية', 'Spam');
  String get reasonInappropriate =>
      _('محتوى غير لائق', 'Inappropriate content');
  String get reasonPrivacy => _('انتهاك خصوصية', 'Privacy violation');
  String get reasonOther => _('سبب آخر', 'Something else');

  String get blockUser => _('حظر هذا المستخدم', 'Block this user');
  String blockUserNamed(String name) => isArabic ? 'حظر $name' : 'Block $name';
  String get blockExplain => _(
    'لن تظهر لك تعليقاته ولا رسائله، ولن تصلك إشعاراته. يمكنك رفع الحظر متى شئت من الإعدادات.',
    'You will no longer see their comments or messages, and they will not be able to reach you. You can undo this any time from Settings.',
  );
  String get blocked => _('تم الحظر', 'Blocked');
  String get unblock => _('رفع الحظر', 'Unblock');
  String get unblocked => _('تم رفع الحظر', 'Unblocked');
  String get blockedUsers => _('المستخدمون المحظورون', 'Blocked users');
  String get blockedUsersSub =>
      _('من حظرتهم ولا ترى ما يكتبون', 'People you have blocked');
  String get noBlockedUsers =>
      _('لم تحظر أحداً', 'You have not blocked anyone');

  String get communityRules => _('قواعد المشاركة', 'Community rules');
  String get communityRulesBody => _(
    'المجتمع مساحة للمدرسة وأسرها. لا نتسامح مع أي محتوى مسيء أو تنمّر أو '
        'انتهاك لخصوصية طالب. أي بلاغ تراجعه إدارة المدرسة خلال ٢٤ ساعة، '
        'وقد يُحذف المحتوى ويُوقَف حساب صاحبه. وبإمكانك حظر أي مستخدم فلا '
        'يصلك ما يكتبه.',
    'The community is a space for the school and its families. Abusive '
        'content, bullying, and anything that exposes a pupil\'s privacy are '
        'not tolerated. Reports are reviewed by the school within 24 hours, '
        'and content may be removed and its author suspended. You can also '
        'block any user so that nothing they write reaches you.',
  );
  String get communityRulesAgree => _('أوافق وأتابع', 'I agree, continue');
  String get closeAction => _('إغلاق', 'Close');
  String get privacyPolicy => _('سياسة الخصوصية', 'Privacy policy');
  String get privacyPolicySub =>
      _('ما نجمعه ولماذا', 'What we collect, and why');
  String get communityRulesSub => _(
    'ما لا نتسامح معه، وكيف تُبلغ عنه',
    'What is not tolerated, and how to report it',
  );
  String get cannotOpenLink => _('تعذّر فتح الرابط', 'Could not open the link');

  // ------------------------------------------------ طلبات الطباعة
  String get printRequests => _('طلبات الطباعة', 'Print requests');
  String get newPrintRequest => _('طلب طباعة جديد', 'New print request');
  String get noPrintRequests => _('لا طلبات طباعة', 'No print requests');
  String get copies => _('عدد النسخ', 'Copies');
  String get neededBy => _('مطلوب بتاريخ', 'Needed by');
  String get urgent => _('عاجل', 'Urgent');
  String get normalPriority => _('عادي', 'Normal');
  String get documentType => _('نوع المستند', 'Document type');
  String get notesLabel => _('ملاحظات', 'Notes');
  String get changeStatus => _('تغيير الحالة', 'Change status');
  String get requestSaved => _('تم حفظ الطلب', 'Request saved');
  String get titleRequired => _('أدخل عنواناً', 'Enter a title');
  String get mine => _('طلباتي', 'Mine');
  String get secretaryNote => _('ملاحظة الإدارة', 'Office note');
  String get handledBy => _('نفّذه', 'Handled by');
  String get requestedBy => _('مقدّم الطلب', 'Requested by');
  String get files => _('الملفات', 'Files');
  String get addFile => _('إرفاق ملف', 'Attach a file');
  String get priority => _('الأولوية', 'Priority');
  String get statusChanged => _('تم تحديث الحالة', 'Status updated');

  // ------------------------------------------------------ التقييمات
  String get evaluations => _('التقييمات', 'Evaluations');
  String get noEvaluations => _('لا تقييمات بعد', 'No evaluations yet');
  String get noEvaluationsHint => _(
    'ستظهر هنا تقييمات المعلّمين حين تُنشر',
    "Teachers' evaluations appear here once published",
  );
  String get evaluatedOn => _('قُيّم في', 'Evaluated on');
  String get teacherNotes => _('ملاحظات المعلّم', "Teacher's notes");

  // -------------------------------------------------- تفاصيل الواجب
  String get assignmentsTitle => _('الواجبات', 'Homework');
  String get markUnit => _('علامة', 'marks');
  String get objectives => _('أهداف الواجب', 'Objectives');
  String get requirements => _('المطلوب', 'What to do');
  String get attachedLinks => _('روابط وأوراق عمل', 'Links and worksheets');
  String get solutionTitle => _('حلّ الواجب', 'Model answer');
  String get solutionNotPublished =>
      _('لم يُنشر الحل بعد', 'The model answer has not been released yet');
  String get questionsTitle => _('الاستفسارات', 'Questions');
  String get askQuestion => _('اسأل المعلّم', 'Ask the teacher');
  String get yourQuestion => _('سؤالك', 'Your question');
  String get questionSent => _('أُرسل استفسارك', 'Your question was sent');
  String get awaitingAnswer => _('بانتظار ردّ المعلّم', 'Awaiting a reply');
  String get classmateQuestion => _('سؤال زميل', "A classmate's question");
  String get teacherAnswer => _('ردّ المعلّم', "Teacher's reply");
  String get mySubmission => _('تسليمي', 'My work');
  String get notGradedYet => _('لم تُرصد العلامة بعد', 'Not marked yet');
  String get lateSubmission => _('سُلّم متأخراً', 'Handed in late');
  String get lateAllowed =>
      _('التسليم المتأخر مسموح', 'Late submission is allowed');
  String get seenNotHandedIn => _(
    'فتحتَ الواجب ولم تُسلّمه بعد',
    'You opened it but have not handed it in',
  );
  String get lateNotAllowed =>
      _('التسليم المتأخر غير مسموح', 'Late submission is not allowed');

  // ---------------------------------------------------- دفتر الحصص
  String get classLog => _('دفتر الحصص', 'Lesson log');
  String get noClassLogs => _('لا حصص موثّقة بعد', 'No lessons logged yet');
  String get whatWasDone => _('ما أُنجز في الحصة', 'What we covered');
  String get homeworkSet => _('الواجب المطلوب', 'Homework set');
  String get lessonTopic => _('موضوع الحصة', 'Topic');
  String get period => _('الحصة', 'Period');

  // ------------------------------------------------------- المواعيد
  String get appointments => _('المواعيد', 'Appointments');
  String get bookAppointment => _('حجز موعد', 'Book an appointment');
  String get noAppointments => _('لا مواعيد', 'No appointments');
  String get pickStaff =>
      _('مع من تريد الموعد؟', 'Who would you like to meet?');
  String get noOfficeHours =>
      _('لم يحدّد ساعات استقبال', 'Has not set office hours');
  String get noFreeSlots =>
      _('لا أوقات متاحة في هذه الفترة', 'No free times in this period');
  String get aboutStudentLabel => _('بخصوص الطالب', 'About');
  String get appointmentSubject => _('موضوع الموعد', 'What is it about?');
  String get appointmentBooked => _('تمّ حجز الموعد', 'Appointment booked');
  String get cancelAppointment => _('إلغاء الموعد', 'Cancel appointment');
  String get reasonOptional => _('السبب (اختياري)', 'Reason (optional)');
  String get past => _('السابقة', 'Past');

  // ------------------------------------------------------- المقارنة
  String get comparison => _('موقعي من صفّي', 'How I compare');
  String get classHigh => _('أعلى علامة في الشعبة', 'Highest in the class');
  String get myPercent => _('علاماتي', 'My mark');
  String get strongest => _('الأقوى', 'Strongest');
  String get weakest => _('الأضعف', 'Needs work');
  String get notEnoughSample =>
      _('لا توجد مقارنة كافية', 'Not enough data to compare');
  String rankOf(int rank, int of) =>
      isArabic ? 'الترتيب $rank من $of' : 'Ranked $rank of $of';

  // -------------------------------------------------- ملفات الشعبة
  String get classFiles => _('ملفات الشعبة', 'Class files');
  String get noClassFiles => _('لا ملفات منشورة', 'No files published');

  // ------------------------------------------- علامات الفصل التفصيلية
  String get termMarks => _('علامات الفصل', 'Marks this term');
  String get noTermMarks => _(
    'لم تُرصد علامات لهذه المادة بعد',
    'No marks recorded for this subject yet',
  );
  String get classAverage => _('متوسط الشعبة', 'Class average');
  String get sectionAverage => _('متوسط الشعبة', 'Section average');
  String get gradeAverage => _('متوسط الصف', 'Year-group average');
  String get weightLabel => _('الوزن', 'Weight');
  String get bonusMark => _('إضافية', 'Bonus');
  String get teacherRemark => _('ملاحظة المعلّم', "Teacher's note");
  String get aboveClass => _('أعلى من الشعبة', 'Above the class');
  String get belowClass => _('أقل من الشعبة', 'Below the class');
  String get sameAsClass => _('مثل الشعبة', 'Same as the class');
  String get overallHidden => _(
    'معدّل الفصل يظهر بعد اعتماد النتائج',
    'The term average appears once results are approved',
  );
  String get tapForDetails => _(
    'اضغط على المادة لعرض تفاصيل العلامات',
    'Tap a subject to see its marks',
  );
  String marksCount(int n) => isArabic
      ? (n == 1
            ? 'علامة واحدة'
            : n == 2
            ? 'علامتان'
            : '$n علامات')
      : '$n ${n == 1 ? 'mark' : 'marks'}';

  // ------------------------------------------------ كلمة المرور
  String get currentPassword => _('كلمة المرور الحالية', 'Current password');
  String get newPassword => _('كلمة المرور الجديدة', 'New password');
  String get confirmPassword => _('تأكيد كلمة المرور', 'Confirm password');
  String get atLeast8 => _('8 أحرف على الأقل', 'At least 8 characters');
  String get enterCurrentPassword =>
      _('أدخل كلمة المرور الحالية', 'Enter your current password');
  String get newPasswordTooShort => _(
    'كلمة المرور الجديدة 8 أحرف على الأقل',
    'The new password must be at least 8 characters',
  );
  String get newMustDiffer => _(
    'الكلمة الجديدة يجب أن تختلف عن الحالية',
    'The new password must differ from the current one',
  );
  String get passwordsDoNotMatch =>
      _('الكلمتان غير متطابقتين', 'The passwords do not match');
  String get passwordChanged =>
      _('تم تغيير كلمة المرور', 'Your password was changed');
  String get stillSchoolPassword => _(
    'حسابك ما زال على كلمة المرور التي أصدرتها المدرسة. ',
    'Your account still uses the password the school issued. ',
  );
  String get changeToContinue =>
      _('غيّرها للمتابعة.', 'Change it to continue.');

  // ------------------------------------------------ التقويم
  String get upcomingHolidays => _('العطل القادمة', 'Upcoming holidays');
  String get yearHolidays => _('عطل العام', 'Holidays this year');
  String get holiday => _('عطلة', 'Holiday');
  String get todayIsHoliday => _('اليوم عطلة', 'Today is a holiday');
  String get today => _('اليوم', 'Today');
  String get tomorrow => _('غداً', 'Tomorrow');
  String get showAll => _('إظهار الكل', 'Show all');
  String get hideWeekends => _('إخفاء نهاية الأسبوع', 'Hide weekends');
  String get noHolidays => _('لا توجد عطل مسجّلة', 'No holidays recorded');
  String get cannotLoadCalendar =>
      _('تعذّر تحميل التقويم', 'Could not load the calendar');

  // ------------------------------------------------ الاختبارات
  String get quizOpenNow => _('اختبار مفتوح الآن', 'A quiz is open now');
  String get startQuiz => _('ابدأ الاختبار', 'Start quiz');
  String get noQuizzes => _('لا توجد اختبارات', 'No quizzes');
  String get cannotLoadQuizzes =>
      _('تعذّر تحميل الاختبارات', 'Could not load quizzes');
  String get scheduled => _('مجدول', 'Scheduled');
  String get closedQuiz => _('مغلق', 'Closed');
  String get comingUp => _('قادم', 'Coming up');

  // ------------------------------------------------ التسجيل الدراسي
  String get enrolmentNumber => _('رقم التسجيل', 'Enrolment number');
  String get academicYear => _('العام', 'Year');
  String get term => _('الفصل', 'Term');
  String get enrolledOn => _('تاريخ التسجيل', 'Enrolled on');
  String get enrolledCourses => _('المواد المسجَّلة', 'Enrolled courses');
  String get noEnrolments => _('لا توجد تسجيلات', 'No enrolments');
  String get cannotLoadEnrolments =>
      _('تعذّر تحميل التسجيلات', 'Could not load enrolments');
  String get cannotLoadEnrolment =>
      _('تعذّر تحميل التسجيل', 'Could not load the enrolment');

  // ------------------------------------------------ المكتبة
  String get myLoans => _('استعاراتي', 'My loans');
  String get books => _('الكتب', 'Books');
  String get searchBook => _('ابحث عن كتاب', 'Search books');
  String get noLoans => _('لا توجد استعارات', 'No loans');
  String get loansAppearHere => _(
    'تظهر هنا الكتب المستعارة ومواعيد إرجاعها',
    'Borrowed books and their return dates appear here',
  );
  String get noBooks => _('لا توجد كتب', 'No books');
  String get unavailable => _('غير متاح', 'Unavailable');
  String get cannotLoadLoans =>
      _('تعذّر تحميل الاستعارات', 'Could not load loans');
  String get cannotLoadBooks => _('تعذّر تحميل الكتب', 'Could not load books');

  // ------------------------------------------------ الجدول
  String get noLessonsThisDay =>
      _('لا توجد حصص في هذا اليوم', 'No lessons on this day');
  String get cannotLoadTimetable =>
      _('تعذّر تحميل الجدول', 'Could not load the timetable');

  /// أسماء أيام الأسبوع للعرض. مفاتيح الباك اند تبقى عربية دائماً.
  List<String> get weekdayNames => isArabic
      ? const ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس']
      : const ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday'];

  // ------------------------------------------------ الصفوف والمواد
  String get sectionsTab => _('الشعب', 'Sections');
  String get subjectsTab => _('المواد', 'Subjects');
  String get noSectionsFound => _('لا توجد شعب', 'No sections');
  String get noSubjects => _('لا توجد مواد', 'No subjects');
  String get cannotLoadSections =>
      _('تعذّر تحميل الشعب', 'Could not load sections');
  String get cannotLoadSubjects =>
      _('تعذّر تحميل المواد', 'Could not load subjects');
  String get cannotLoadRoster =>
      _('تعذّر تحميل قائمة الطلاب', 'Could not load the roster');

  // ------------------------------------------------ النقل
  String get transportRoute => _('خط النقل', 'Transport route');
  String get stop => _('الموقف', 'Stop');
  String get departure => _('الذهاب', 'Departure');
  String get returnTrip => _('العودة', 'Return');
  String get vehicle => _('المركبة', 'Vehicle');
  String get call => _('اتصال', 'Call');
  String get suspended => _('موقوف', 'Suspended');
  String get noTransport =>
      _('لا يوجد اشتراك في النقل', 'No transport subscription');
  String get contactSchoolForTransport => _(
    'راجع إدارة المدرسة للاشتراك في خط النقل',
    'Contact the school office to join a route',
  );
  String get cannotLoadTransport =>
      _('تعذّر تحميل بيانات النقل', 'Could not load transport details');
  String get cannotCall => _('تعذّر إجراء الاتصال', 'Could not place the call');

  // ------------------------------------------------ المصادر
  String get searchResources => _('ابحث في المصادر', 'Search resources');
  String get noResources => _('لا توجد مصادر', 'No resources');
  String get resourcesAppearHere => _(
    'تظهر هنا المواد التي ينشرها المعلمون',
    'Materials published by teachers appear here',
  );
  String get cannotLoadResources =>
      _('تعذّر تحميل المصادر', 'Could not load resources');
  String get cannotOpenResource =>
      _('تعذّر فتح المصدر', 'Could not open the resource');
  String get invalidLink => _('رابط غير صالح', 'Invalid link');
  String get noFileAttached => _('لا يوجد ملف مرفق', 'No file attached');
  String get resources => _('مصادر', 'Resources');

  // ------------------------------------------------ إعدادات الخادم
  String get schoolSiteAddress =>
      _('عنوان موقع المدرسة على النظام', "Your school's site address");
  String get testConnection => _('اختبار الاتصال', 'Test connection');
  String get serverSaved => _('تم حفظ عنوان الخادم', 'Server address saved');
  String get connectionOk =>
      _('الاتصال ناجح — الجلسة نشطة', 'Connected — session is active');
  String get serverReachable => _(
    'الخادم متاح — سجّل الدخول للمتابعة',
    'Server reachable — sign in to continue',
  );
  String get serverUnreachable =>
      _('تعذّر الوصول إلى الخادم', 'Could not reach the server');
  String get enterServerAddress =>
      _('أدخل عنوان الخادم', 'Enter the server address');
  String get invalidAddress => _('عنوان غير صالح', 'Invalid address');

  // ------------------------------------------------ سجل الاتصالات
  String get noRequestsYet => _('لا توجد اتصالات بعد', 'No requests yet');
  String get requestsAppearHere => _(
    'تظهر هنا كل طلبات الشبكة مع بياناتها',
    'Every network request and its payload appears here',
  );
  String get clear => _('مسح', 'Clear');
  String get copyAll => _('نسخ الكل', 'Copy all');
  String get copied => _('تم النسخ', 'Copied');
  String get requestCopied =>
      _('تم نسخ تفاصيل الطلب', 'Request details copied');

  // ------------------------------------------------ التقارير
  String get attendanceByMonth => _('الحضور عبر الأشهر', 'Attendance by month');
  String get performanceBySubject =>
      _('الأداء حسب المادة', 'Performance by subject');
  String get notEnoughData =>
      _('لا توجد بيانات كافية للتقارير', 'Not enough data for reports');
  String get cannotLoadReports =>
      _('تعذّر تحميل التقارير', 'Could not load reports');

  // ------------------------------------------------ الامتحانات
  String get upcomingExams => _('القادمة', 'Upcoming');
  String get pastExams => _('السابقة', 'Past');
  String get noUpcomingExams =>
      _('لا توجد امتحانات قادمة', 'No upcoming exams');
  String get noPastExams => _('لا توجد امتحانات سابقة', 'No past exams');
  String get cannotLoadExams =>
      _('تعذّر تحميل جدول الامتحانات', 'Could not load the exam schedule');

  // ------------------------------------------------ الشهادات
  String get noDocuments => _('لا توجد وثائق متاحة', 'No documents available');
  String get cannotLoadDocuments =>
      _('تعذّر تحميل الوثائق', 'Could not load documents');
  String get cannotOpenDocument =>
      _('تعذّر فتح الوثيقة', 'Could not open the document');

  // ------------------------------------------------ الإشعارات
  String get notifications => _('الإشعارات', 'Notifications');
  String get markAllRead => _('تعليم الكل كمقروء', 'Mark all as read');
  String get noNotifications => _('لا توجد إشعارات', 'No notifications');
  String get cannotUpdateNotifications =>
      _('تعذّر تحديث الإشعارات', 'Could not update notifications');

  // ------------------------------------------------ الأدوار
  String roleLabel(Role role) => switch (role) {
    Role.admin => _('مدير المدرسة', 'Principal'),
    Role.secretary => _('السكرتارية', 'Secretary'),
    Role.teacher => _('المعلم', 'Teacher'),
    Role.student => _('الطالب', 'Student'),
    Role.parent => _('ولي الأمر', 'Guardian'),
  };

  String get welcomeTitle =>
      _('مرحباً بك في\nMatch Education', 'Welcome to\nMatch Education');
  String get nextPhase => _(
    'هذه الشاشة ضمن المرحلة القادمة',
    'This screen is coming in the next phase',
  );
  String get cannotReachServer =>
      _('تعذّر الاتصال بالخادم', 'Could not reach the server');

  // ------------------------------------------------- نصوص فيها متغيّرات
  //
  // العربية لا تصرّف الجمع هنا («3 واجباً»)، أما الإنجليزية فتحتاج
  // مفرداً وجمعاً — لذا هذه دوالّ لا ثوابت.

  String plural(int n, String ar, String one, String many) =>
      isArabic ? '$n $ar' : '$n ${n == 1 ? one : many}';

  String assignmentsDue(int n) =>
      plural(n, 'واجباً مستحقاً', 'assignment due', 'assignments due');
  String submissionsToGrade(int n) =>
      plural(n, 'تسليماً', 'submission', 'submissions');
  String lessonsToday(int n) =>
      plural(n, 'حصة اليوم', 'lesson today', 'lessons today');
  String surveysPending(int n) => plural(
    n,
    'استبيان لم تُجب عليه',
    'survey awaiting you',
    'surveys awaiting you',
  );
  String daysCount(int n) => plural(n, 'يوم', 'day', 'days');
  String sectionsCount(int n) => plural(n, 'شعبة', 'section', 'sections');
  String subjectsCount(int n) => plural(n, 'مادة', 'subject', 'subjects');
  String questionsCount(int n) => plural(n, 'سؤالاً', 'question', 'questions');
  String minutesCount(int n) => plural(n, 'دقيقة', 'minute', 'minutes');
  String childrenCount(int n) => plural(n, 'أبناء', 'child', 'children');
  String viewsCount(int n) => plural(n, 'مشاهدة', 'view', 'views');
  String clinicVisits(int n) =>
      plural(n, 'زيارة للعيادة', 'clinic visit', 'clinic visits');
  String participantsCount(int n) =>
      plural(n, 'مشارك', 'participant', 'participants');

  String amountOutstanding(String money) =>
      isArabic ? '$money مستحقة' : '$money outstanding';
  String outOf(String money) => isArabic ? 'من أصل $money' : 'of $money';
  String percentThisTerm(int pct) =>
      isArabic ? '$pct% هذا الفصل' : '$pct% this term';
  String percentSchoolWide(int pct) =>
      isArabic ? '$pct% على مستوى المدرسة' : '$pct% school-wide';
  String rankInClass(int rank, int outOf) => isArabic
      ? 'الترتيب $rank من $outOf في الشعبة'
      : 'Rank $rank of $outOf in class';
  String closesOn(String date) => isArabic ? 'يُغلق $date' : 'Closes $date';
  String dueOn(String date) => isArabic ? 'التسليم $date' : 'Due $date';
  String borrowedOn(String date) =>
      isArabic ? 'استُعير $date' : 'Borrowed $date';
  String returnBy(String date) => isArabic ? 'يُرجَع $date' : 'Return by $date';
  String availableCopies(int n) => isArabic ? 'متاح $n' : '$n available';
  String seatsLeft(int left, int total) =>
      isArabic ? 'متبقٍ $left من $total' : '$left of $total left';
  String inDays(int n) => isArabic
      ? (n == 1
            ? 'غداً'
            : n == 2
            ? 'بعد يومين'
            : n <= 10
            ? 'بعد $n أيام'
            : 'بعد $n يوماً')
      : (n == 1 ? 'Tomorrow' : 'In $n days');
  String sessionEndsIn(int minutes) => isArabic
      ? 'تنتهي جلستك بعد $minutes دقيقة'
      : 'Your session ends in $minutes minutes';
  String failedAttempts(int n) => isArabic
      ? '$n محاولة دخول فاشلة مؤخراً'
      : '$n failed sign-in attempts recently';
  String activeSessionsTitle(int n) =>
      isArabic ? 'الجلسات النشطة ($n)' : 'Active sessions ($n)';
  String todayHoliday(String reason) =>
      isArabic ? 'اليوم عطلة — $reason' : 'Today is a holiday — $reason';
  String presentOf(int present, int total) =>
      isArabic ? '$present من $total حصة' : '$present of $total lessons';
  String answerQuestion(int idx) =>
      isArabic ? 'أجب عن السؤال $idx أولاً' : 'Answer question $idx first';
  String studentsCount(int n) => plural(n, 'طالباً', 'student', 'students');
  String uploadedFile(String name) =>
      isArabic ? 'تم رفع $name' : 'Uploaded $name';
  String attendanceSavedFor(String label) =>
      isArabic ? 'تم تسجيل حضور $label' : 'Attendance saved for $label';
  String dueDateLabel(String date) => isArabic ? 'استحق $date' : 'Due $date';
  String movedTo(String label) =>
      isArabic ? 'نقل إلى «$label»' : 'Move to "$label"';
  String movedToDone(String label) =>
      isArabic ? 'تم نقل الطلب إلى «$label»' : 'Application moved to "$label"';
  String participantsTitle(int n) =>
      isArabic ? 'المشاركون ($n)' : 'Participants ($n)';
  String termAverage(String term) =>
      isArabic ? 'المعدل العام — $term' : 'Overall average — $term';
  String homeroomTeacher(String name) =>
      isArabic ? 'مربّي الصف: $name' : 'Homeroom: $name';
  String gradesCount(int n) => plural(n, 'صف', 'grade', 'grades');
  String serverError(String detail) =>
      isArabic ? 'استجاب الخادم بخطأ: $detail' : 'Server error: $detail';
  String registeredIn(String title) =>
      isArabic ? 'تم التسجيل في $title' : 'Registered for $title';
}

/// اختصار شائع: `context.isArabic` لاختيار نصّ الخادم المناسب.
extension StringsX on BuildContext {
  Strings get str => Strings.of(this);
  bool get isArabic => Strings.of(this).isArabic;
}

/// يوصل [Strings] لشجرة الودجات عبر `Localizations`.
class StringsDelegate extends LocalizationsDelegate<Strings> {
  const StringsDelegate();

  @override
  bool isSupported(Locale locale) => ['ar', 'en'].contains(locale.languageCode);

  @override
  Future<Strings> load(Locale locale) async =>
      Strings(locale.languageCode == 'en' ? AppLanguage.en : AppLanguage.ar);

  @override
  bool shouldReload(StringsDelegate old) => false;
}

/// ترجمة قيم ثابتة يرسلها الخادم بالعربية وحدها.
///
/// المفتاح هو الرمز الإنجليزي المستقر (`Achievement`، `Ready`…) لا النص
/// المعروض، وإن جاء رمز لا نعرفه رجعنا إلى تسمية الخادم بدل إخفاء الصف.
/// هذه تسميات عرض فقط — لا جداول صلاحيات ولا قوائم جمهور.
String serverLabel(
  BuildContext context,
  Map<String, L> table,
  String? code,
  String fallback,
) {
  final l = table[code];
  return l == null ? fallback : l.of(context);
}

const communityPostTypes = <String, L>{
  'Achievement': L('إنجاز', 'Achievement'),
  'Activity': L('نشاط', 'Activity'),
  'Announcement': L('إعلان', 'Announcement'),
  'General': L('عام', 'General'),
};

const communityAudiences = <String, L>{
  'School': L('المدرسة كاملة', 'Whole school'),
  'Class': L('شعبة محدّدة', 'A class'),
  'Grade': L('صف كامل', 'A whole grade'),
  'Students': L('طلاب محدّدون', 'Chosen students'),
  'Teachers': L('المعلمون فقط', 'Teachers only'),
  'Student': L('طالب محدّد', 'A student'),
};

const printStatusLabels = <String, L>{
  'Submitted': L('بانتظار الطباعة', 'Awaiting print'),
  'In Progress': L('قيد الطباعة', 'Printing'),
  'Ready': L('جاهز للاستلام', 'Ready for pickup'),
  'Collected': L('تم الاستلام', 'Collected'),
  'Rejected': L('مرفوض', 'Rejected'),
};

/// تقديرات الخادم بالرمز الثابت — النص العربي وحده يأتي منه.
const gradeBandLabels = <String, L>{
  'A+': L('ممتاز مرتفع', 'Outstanding'),
  'A': L('ممتاز', 'Excellent'),
  'B+': L('جيد جداً مرتفع', 'Very good plus'),
  'B': L('جيد جداً', 'Very good'),
  'C+': L('جيد مرتفع', 'Good plus'),
  'C': L('جيد', 'Good'),
  'D': L('مقبول', 'Pass'),
  'F': L('راسب', 'Fail'),
};

/// أنواع مكوّنات العلامة خلال الفصل.
const componentTypeLabels = <String, L>{
  'Exam': L('امتحان', 'Exam'),
  'Quiz': L('اختبار قصير', 'Quiz'),
  'Activity': L('نشاط', 'Activity'),
  'Homework': L('واجب', 'Homework'),
  'Participation': L('مشاركة', 'Participation'),
  'Project': L('مشروع', 'Project'),
  'Bonus': L('درجة إضافية', 'Bonus'),
};

/// حالات تسليم الواجب.
///
/// ⚠ الخادم ينشئ صفّ تسليم لحظة **فتح** الطالب للواجب، فوجود الصف لم يعد
/// يعني التسليم. `Pending` و`Viewed` ليستا تسليماً، والباقي تسليم.
/// ولاحظ أن قاموس الخادم لا يترجم `Pending`/`Viewed`، فنترجمهما هنا.
const submissionStatusLabels = <String, L>{
  'Pending': L('لم يُسلّم', 'Not handed in'),
  'Viewed': L('اطّلع ولم يُسلّم', 'Opened, not handed in'),
  'Submitted': L('مُسلّم', 'Handed in'),
  'Late': L('متأخر', 'Late'),
  'Graded': L('مُصحّح', 'Marked'),
  'Returned': L('مُعاد', 'Returned'),
};

/// الحالات التي تعني أن الطالب سلّم فعلاً.
const submittedStatuses = {'Submitted', 'Late', 'Graded', 'Returned'};

/// الحالات التي رُصدت فيها علامة. الخادم لا يرسل `graded_on`، وFrappe
/// يخزّن الـFloat صفراً لا NULL، فلا يصلح `score != null` دليلاً على الرصد.
const gradedStatuses = {'Graded', 'Returned'};

/// أنواع نماذج التقييم — تحدّد أين يُعرض التقييم في التطبيق.
const evaluationFormTypes = <String, L>{
  'سلوك': L('سلوك', 'Behaviour'),
  'مهارات': L('مهارات', 'Skills'),
  'روضة': L('روضة', 'Kindergarten'),
  'تقرير تقدم': L('تقرير تقدّم', 'Progress report'),
  'مشاركة صفية': L('مشاركة صفية', 'Class participation'),
  'أخرى': L('أخرى', 'Other'),
};

/// حالات المواعيد.
const appointmentStatusLabels = <String, L>{
  'Requested': L('بانتظار التأكيد', 'Awaiting confirmation'),
  'Confirmed': L('مؤكّد', 'Confirmed'),
  'Declined': L('مرفوض', 'Declined'),
  'Cancelled': L('ملغى', 'Cancelled'),
  'Completed': L('تمّ', 'Completed'),
};

const printTypeLabels = <String, L>{
  'Exam': L('امتحان', 'Exam'),
  'Worksheet': L('ورقة عمل', 'Worksheet'),
  'Homework': L('واجب', 'Homework'),
  'Handout': L('نشرة', 'Handout'),
  'Other': L('أخرى', 'Other'),
};

/// رموز يرسلها الخادم بالإنجليزية كما هي في خيارات الحقول (فئة السلوك، نوع
/// زيارة العيادة ونتيجتها، حالة الإعارة والتسجيل في النشاط، صلة القرابة…).
/// يُعرض مقابلها بلغة الشاشة، والرمز نفسه إن لم يكن معروفاً.
const serverCodeLabels = <String, L>{
  // العطلة الأسبوعية يسمّيها الخادم باسم اليوم بالإنجليزية.
  'Sunday': L('الأحد', 'Sunday'),
  'Monday': L('الإثنين', 'Monday'),
  'Tuesday': L('الثلاثاء', 'Tuesday'),
  'Wednesday': L('الأربعاء', 'Wednesday'),
  'Thursday': L('الخميس', 'Thursday'),
  'Friday': L('الجمعة', 'Friday'),
  'Saturday': L('السبت', 'Saturday'),
  // السلوك
  'Positive': L('إيجابي', 'Positive'),
  'Negative': L('سلبي', 'Negative'),
  'Participation': L('مشاركة', 'Participation'),
  'Helpfulness': L('تعاون', 'Helpfulness'),
  'Academic Excellence': L('تميّز أكاديمي', 'Academic excellence'),
  'Late Arrival': L('تأخّر', 'Late arrival'),
  'Disruption': L('إزعاج', 'Disruption'),
  'Uniform': L('الزيّ المدرسي', 'Uniform'),
  'Homework': L('الواجبات', 'Homework'),
  'Quiz': L('اختبار قصير', 'Quiz'),
  'Exam': L('امتحان', 'Exam'),
  'Other': L('أخرى', 'Other'),
  // العيادة
  'Illness': L('مرض', 'Illness'),
  'Injury': L('إصابة', 'Injury'),
  'Medication': L('دواء', 'Medication'),
  'Checkup': L('فحص', 'Check-up'),
  'Returned to Class': L('عاد إلى الصف', 'Returned to class'),
  'Sent Home': L('أُرسل إلى البيت', 'Sent home'),
  'Referred to Hospital': L('حُوّل إلى المستشفى', 'Referred to hospital'),
  'Rest in Clinic': L('استراحة في العيادة', 'Rested in the clinic'),
  // المكتبة
  'Issued': L('مُعار', 'On loan'),
  'Returned': L('مُرجَع', 'Returned'),
  'Overdue': L('متأخر', 'Overdue'),
  'Lost': L('مفقود', 'Lost'),
  // الأنشطة
  'Registered': L('مسجّل', 'Registered'),
  'Waitlisted': L('قائمة انتظار', 'Waitlisted'),
  'Confirmed': L('مؤكّد', 'Confirmed'),
  'Withdrawn': L('منسحب', 'Withdrawn'),
  'Not Required': L('غير مطلوبة', 'Not required'),
  'Pending': L('بانتظار الموافقة', 'Pending'),
  'Granted': L('موافَق', 'Granted'),
  'Declined': L('مرفوضة', 'Declined'),
  // القرابة
  'Father': L('الأب', 'Father'),
  'Mother': L('الأم', 'Mother'),
  'Guardian': L('وليّ الأمر', 'Guardian'),
  'Brother': L('الأخ', 'Brother'),
  'Sister': L('الأخت', 'Sister'),
  'Grandfather': L('الجد', 'Grandfather'),
  'Grandmother': L('الجدة', 'Grandmother'),
  'Uncle': L('العم/الخال', 'Uncle'),
  'Aunt': L('العمة/الخالة', 'Aunt'),
  // الحالة
  'Graded': L('مُصحّح', 'Graded'),
  'Submitted': L('مُسلَّم', 'Submitted'),
  'Late': L('متأخر', 'Late'),
  'In Progress': L('جارٍ', 'In progress'),
  'Present': L('حاضر', 'Present'),
  'Absent': L('غائب', 'Absent'),
  'Excused': L('غائب بعذر', 'Excused'),
  'Leave': L('غائب بعذر', 'Excused'),
  'Male': L('ذكر', 'Male'),
  'Female': L('أنثى', 'Female'),
  // بعض الحقول يرسلها الخادم بالعربية أصلاً.
  'ذكر': L('ذكر', 'Male'),
  'أنثى': L('أنثى', 'Female'),
};

/// الرمز بلغة الشاشة؛ والنص العربي أو المجهول يُعاد كما هو.
String codeLabel(BuildContext context, String? code) {
  if (code == null || code.isEmpty) return '';
  return serverCodeLabels[code]?.of(context) ?? code;
}
