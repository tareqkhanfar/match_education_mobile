/// Models mirroring the Match Schools backend payloads
/// (`src/lib/api/types.ts` in the web app).
library;

import '../l10n/strings.dart';

enum Role { admin, secretary, teacher, student, parent }

Role roleFromName(String? name) => switch (name) {
  'admin' => Role.admin,
  'secretary' => Role.secretary,
  'teacher' => Role.teacher,
  'parent' => Role.parent,
  _ => Role.student,
};

// تسميات الأدوار انتقلت إلى `Strings.roleLabel` لتتبع لغة الشاشة.

/// Personas that manage school-wide records, and therefore see the staff
/// variants of shared screens (a register rather than a personal record).
bool isBackOffice(Role role) => role == Role.admin || role == Role.secretary;
bool isStaff(Role role) => role == Role.teacher || isBackOffice(role);

class SessionScope {
  SessionScope({
    this.student,
    this.instructor,
    this.guardian,
    this.students = const [],
    this.children = const [],
  });

  factory SessionScope.fromJson(Map<String, dynamic>? json) {
    json ??= const {};
    return SessionScope(
      student: json['student'] as String?,
      instructor: json['instructor'] as String?,
      guardian: json['guardian'] as String?,
      students: (json['students'] as List?)?.cast<String>() ?? const [],
      children:
          (json['children'] as List?)
              ?.map((e) => ChildRef.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }

  final String? student;
  final String? instructor;
  final String? guardian;
  final List<String> students;
  final List<ChildRef> children;
}

class ChildRef {
  ChildRef({
    required this.id,
    required this.name,
    this.image,
    this.number,
    this.className,
  });

  factory ChildRef.fromJson(Map<String, dynamic> json) => ChildRef(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    image: json['image'] as String?,
    number: json['number'] as String?,
    className: json['class_name'] as String?,
  );

  final String id;
  final String name;

  /// مسار الصورة على الخادم، أو null — وأكثر الطلاب بلا صورة، فالبديل
  /// الحرفان الأولان من الاسم لا مربّع فارغ.
  final String? image;

  /// الرقم المدرسي، إن سُجّل.
  final String? number;

  /// اسم الشعبة الفعّالة.
  final String? className;

  /// الحرفان اللذان يمثّلان الاسم حين لا صورة — بالدالة نفسها التي
  /// تستعملها الجلسة، فلا يختلف شكل الحرفين بين شاشة وأخرى.
  String get initials => monogram(name);
}

class Session {
  Session({
    required this.user,
    required this.email,
    required this.role,
    required this.name,
    required this.scope,
    this.image,
    this.language = 'ar',
    this.mustChangePassword = false,
    this.academicYear,
    this.academicTerm,
  });

  factory Session.fromJson(Map<String, dynamic> json) {
    final context = json['context'] as Map<String, dynamic>? ?? const {};
    return Session(
      user: json['user'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: roleFromName(json['role'] as String?),
      name: json['name'] as String? ?? '',
      image: json['image'] as String?,
      language: json['language'] as String? ?? 'ar',
      mustChangePassword: json['mustChangePassword'] == true,
      scope: SessionScope.fromJson(json['scope'] as Map<String, dynamic>?),
      academicYear: context['academic_year'] as String?,
      academicTerm: context['academic_term'] as String?,
    );
  }

  final String user;
  final String email;
  final Role role;
  final String name;
  final String? image;
  final String language;

  /// True while the user is still on the password the school issued. The app
  /// shows a blocking prompt until it is changed.
  final bool mustChangePassword;
  final SessionScope scope;
  final String? academicYear;
  final String? academicTerm;

  /// Two-letter monogram for the avatar tile, matching the prototype's
  /// `initials` (which drops the "أ." honorific first).
  String get initials => monogram(name);

  /// نسخة بلا شرط تغيير كلمة المرور، بعد أن يغيّرها المستخدم فعلاً.
  Session withoutPasswordChange() => Session(
    user: user,
    email: email,
    role: role,
    name: name,
    scope: scope,
    image: image,
    language: language,
    academicYear: academicYear,
    academicTerm: academicTerm,
  );
}

/// First letter of the first two words — the prototype builds every avatar
/// tile this way. Honorifics are dropped so "أ. هيثم درويش" reads "هد".
String monogram(String value) {
  final cleaned = value.replaceAll('أ. ', '').trim();
  final parts = cleaned
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .take(2);
  return parts.map((p) => p.substring(0, 1)).join();
}

/// One lesson on a timetable.
class ScheduleSlot {
  ScheduleSlot({
    required this.id,
    required this.fromTime,
    required this.toTime,
    required this.subject,
    this.teacher,
    this.room,
    this.title,
    this.className,
    this.cancelled = false,
    this.hasPlan = false,
    this.hasHomework = false,
    this.planTitle,
  });

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) => ScheduleSlot(
    id: json['id'] as String? ?? '',
    fromTime: json['from_time'] as String? ?? '',
    toTime: json['to_time'] as String? ?? '',
    subject: (json['subject'] ?? json['course']) as String? ?? '',
    teacher: json['teacher'] as String?,
    room: json['room'] as String?,
    title: json['title'] as String?,
    className: json['class_name'] as String?,
    cancelled: json['cancelled'] == true,
    hasPlan: json['has_plan'] == true,
    hasHomework: json['has_homework'] == true,
    planTitle: json['plan_title'] as String?,
  );

  final String id;
  final String fromTime;
  final String toTime;
  final String subject;
  final String? teacher;
  final String? room;
  final String? title;
  final String? className;
  final bool cancelled;

  /// للحصة تحضير منشور يمكن للطالب فتحه.
  final bool hasPlan;

  /// التحضير يتضمّن واجباً.
  final bool hasHomework;

  /// عنوان التحضير، يُعرض تحت اسم المادة.
  final String? planTitle;

  /// `HH:MM` for display — the backend sends `HH:MM:SS`.
  String get start =>
      fromTime.length >= 5 ? fromTime.substring(0, 5) : fromTime;
  String get end => toTime.length >= 5 ? toTime.substring(0, 5) : toTime;

  /// Teacher and room on one line, as the prototype's slot subtitle.
  String get meta =>
      [teacher, room].where((v) => v != null && v.isNotEmpty).join(' · ');
}

class AssignmentRow {
  AssignmentRow({
    required this.id,
    required this.title,
    required this.subject,
    required this.due,
    this.description,
    this.status = '',
    this.submitted = 0,
    this.total,
    this.max,
    this.mine,
    this.studentGroup,
    this.instructor,
    this.assignedOn,
    this.statusRaw,
  });

  factory AssignmentRow.fromJson(Map<String, dynamic> json) => AssignmentRow(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    subject: json['subject'] as String? ?? '',
    due: json['due'] as String? ?? '',
    description: json['description'] as String?,
    status: json['status'] as String? ?? '',
    submitted: switch (json['submitted']) {
      final bool b => b ? 1 : 0,
      final num n => n.toInt(),
      _ => 0,
    },
    total: (json['total'] as num?)?.toInt(),
    max: (json['max'] as num?)?.toDouble(),
    // تسليم الطالب نفسه يأتي متداخلاً، لا في جذر الصف.
    mine: json['my_submission'] == null
        ? null
        : MySubmission.fromJson(
            (json['my_submission'] as Map).cast<String, dynamic>(),
          ),
    studentGroup: json['student_group'] as String?,
    instructor: json['instructor'] as String?,
    assignedOn: json['assigned_on'] as String?,
    statusRaw: json['status_raw'] as String?,
  );

  final String id;
  final String title;
  final String subject;
  final String due;
  final String? description;

  /// حالة الواجب نفسه بالعربية كما يرسلها الخادم («مفتوح»…).
  final String status;
  final String? statusRaw;

  /// ⚠ عدّاد **الشعبة كاملة**، لا حالة هذا الطالب. وقد صار يَعُدّ صفوف
  /// التسليم التي تُنشأ عند مجرّد الفتح، فلا يصلح مؤشراً على التسليم.
  final int submitted;
  final int? total;
  final double? max;

  /// تسليم الطالب المعروض — المصدر الوحيد لحالته.
  final MySubmission? mine;
  final String? studentGroup;
  final String? instructor;
  final String? assignedOn;

  /// هل سلّم هذا الطالب؟ لا يُسأل العدّاد عن ذلك.
  bool get hasSubmitted => mine?.didSubmit ?? false;

  /// فتح الواجب ولم يسلّمه — الحالة التي تستحق التنبيه.
  bool get seenNotDone => mine?.seenNotDone ?? false;

  /// العلامة إن رُصدت فعلاً.
  double? get score => mine?.effectiveScore;

  /// متأخر عن موعده ولم يُسلَّم بعد.
  bool get isOverdue {
    if (hasSubmitted) return false;
    final d = DateTime.tryParse(due);
    if (d == null) return false;
    final today = DateTime.now();
    return d.isBefore(DateTime(today.year, today.month, today.day));
  }
}

class GradeRow {
  GradeRow({
    required this.id,
    required this.subject,
    required this.score,
    required this.max,
    required this.percentage,
    this.grade,
    this.term,
  });

  factory GradeRow.fromJson(Map<String, dynamic> json) => GradeRow(
    id: json['id'] as String? ?? '',
    subject: json['subject'] as String? ?? '',
    score: (json['score'] as num?)?.toDouble() ?? 0,
    max: (json['max'] as num?)?.toDouble() ?? 100,
    percentage: (json['percentage'] as num?)?.toDouble() ?? 0,
    grade: json['grade'] as String?,
    term: json['term'] as String?,
  );

  final String id;
  final String subject;
  final double score;
  final double max;
  final double percentage;
  final String? grade;
  final String? term;
}

class FeeRow {
  FeeRow({
    required this.id,
    required this.date,
    required this.dueDate,
    required this.total,
    required this.paid,
    required this.outstanding,
    required this.status,
    this.statusLabel,
    this.term,
    this.studentName,
  });

  factory FeeRow.fromJson(Map<String, dynamic> json) => FeeRow(
    id: json['id'] as String? ?? '',
    date: json['date'] as String? ?? '',
    dueDate: json['due_date'] as String? ?? '',
    total: (json['total'] as num?)?.toDouble() ?? 0,
    paid: (json['paid'] as num?)?.toDouble() ?? 0,
    outstanding: (json['outstanding'] as num?)?.toDouble() ?? 0,
    status: json['status'] as String? ?? 'draft',
    statusLabel: json['status_label'] as String?,
    term: json['term'] as String?,
    studentName: json['student_name'] as String?,
  );

  final String id;
  final String date;
  final String dueDate;
  final double total;
  final double paid;
  final double outstanding;
  final String status;
  final String? statusLabel;
  final String? term;
  final String? studentName;
}

class AttendanceStudent {
  AttendanceStudent({
    required this.student,
    required this.studentName,
    this.status,
    this.rollNumber,
    this.submitted = false,
  });

  factory AttendanceStudent.fromJson(Map<String, dynamic> json) =>
      AttendanceStudent(
        student: json['student'] as String? ?? '',
        studentName: json['student_name'] as String? ?? '',
        status: json['status'] as String?,
        rollNumber: (json['roll_number'] as num?)?.toInt(),
        submitted: json['submitted'] == true,
      );

  final String student;
  final String studentName;
  final String? status;
  final int? rollNumber;
  final bool submitted;

  String get initials => monogram(studentName);
}

class AttendanceSheet {
  AttendanceSheet({
    required this.studentGroup,
    required this.date,
    required this.students,
    this.marked = 0,
    this.total = 0,
  });

  factory AttendanceSheet.fromJson(Map<String, dynamic> json) =>
      AttendanceSheet(
        studentGroup: json['student_group'] as String? ?? '',
        date: json['date'] as String? ?? '',
        students:
            (json['students'] as List?)
                ?.map(
                  (e) => AttendanceStudent.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const [],
        marked: (json['marked'] as num?)?.toInt() ?? 0,
        total: (json['total'] as num?)?.toInt() ?? 0,
      );

  final String studentGroup;
  final String date;
  final List<AttendanceStudent> students;
  final int marked;
  final int total;
}

class AnnouncementRow {
  AnnouncementRow({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    this.type = '',
    this.audience = '',
    this.typeRaw = 'Announcement',
    this.expiresOn,
  });

  factory AnnouncementRow.fromJson(Map<String, dynamic> json) =>
      AnnouncementRow(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        date: json['date'] as String? ?? '',
        type: json['type'] as String? ?? '',
        audience: json['audience'] as String? ?? '',
        typeRaw: json['type_raw'] as String? ?? 'Announcement',
        expiresOn: json['expires_on'] as String?,
      );

  final String id;

  final String title;

  /// Announcement bodies are stored as HTML (`<p>…</p>`). Screens should read
  /// [plainBody] rather than rendering the tags literally.
  final String body;
  final String date;
  final String type;
  final String audience;

  /// `Announcement` / `Event` / `Alert` — `type` is its Arabic label.
  final String typeRaw;
  final String? expiresOn;

  /// The body as readable text: tags stripped and the common entities
  /// resolved. Enough for a card; full rich text would need a HTML widget.
  String get plainBody => stripHtml(body);
}

/// Turn stored HTML into plain text for a card or a list row.
String stripHtml(String html) {
  if (html.isEmpty) return '';
  var text = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>|</div>|</li>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const entities = {
    '&nbsp;': ' ',
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
  };
  entities.forEach((k, v) => text = text.replaceAll(k, v));
  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

class MessageRow {
  MessageRow({
    required this.id,
    required this.thread,
    required this.preview,
    required this.from,
    required this.time,
    this.fromUser = '',
    this.subject,
    this.unread = false,
    this.unreadCount = 0,
    this.outgoing = false,
    this.aboutStudent,
  });

  factory MessageRow.fromJson(Map<String, dynamic> json) => MessageRow(
    id: json['id'] as String? ?? '',
    thread: json['thread'] as String? ?? '',
    preview: json['preview'] as String? ?? '',
    from: json['from'] as String? ?? '',
    fromUser: json['from_user'] as String? ?? '',
    time: json['time'] as String? ?? '',
    subject: json['subject'] as String?,
    unread: json['unread'] == true,
    unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
    outgoing: json['outgoing'] == true,
    aboutStudent: json['about_student'] as String?,
  );

  final String id;
  final String thread;
  final String preview;
  final String from;

  /// The user id behind `from` — what a reply is addressed to.
  final String fromUser;
  final String time;
  final String? subject;
  final bool unread;
  final int unreadCount;

  /// True when this user sent the last message, so the thread is their own.
  final bool outgoing;
  final String? aboutStudent;

  String get initials => monogram(from);
}

/// Someone this user may write to, from `communication.contacts`.
class ContactRef {
  ContactRef({required this.user, required this.name, this.role = ''});

  factory ContactRef.fromJson(Map<String, dynamic> json) => ContactRef(
    user: json['user'] as String? ?? '',
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? '',
  );

  final String user;
  final String name;

  /// Arabic role label the backend already resolved ("إدارة المدرسة", …).
  final String role;

  String get initials => monogram(name);
}

class AlertRow {
  AlertRow({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    this.severity = '',
    this.studentName,
    this.status,
  });

  factory AlertRow.fromJson(Map<String, dynamic> json) => AlertRow(
    id: json['id'] as String? ?? json['name'] as String? ?? '',
    title: (json['title'] ?? json['rule'] ?? json['subject']) as String? ?? '',
    body: (json['body'] ?? json['message'] ?? json['details']) as String? ?? '',
    date:
        (json['date'] ?? json['creation'] ?? json['modified']) as String? ?? '',
    severity: json['severity'] as String? ?? '',
    studentName: json['student_name'] as String?,
    status: json['status'] as String?,
  );

  final String id;
  final String title;
  final String body;
  final String date;
  final String severity;
  final String? studentName;
  final String? status;
}

class NotificationRow {
  NotificationRow({
    required this.id,
    required this.title,
    required this.body,
    required this.time,
    this.read = false,
    this.type = '',
    this.tone = '',
    this.categoryLabel = '',
  });

  factory NotificationRow.fromJson(Map<String, dynamic> json) =>
      NotificationRow(
        id: (json['id'] ?? json['name']) as String? ?? '',
        title: (json['title'] ?? json['subject']) as String? ?? '',
        body:
            (json['body'] ?? json['message'] ?? json['email_content'])
                as String? ??
            '',
        time: (json['time'] ?? json['creation']) as String? ?? '',
        read: json['read'] == true || json['read'] == 1,
        // The feed labels each item with `category` (fee, attendance,
        // announcement, …) and a `tone`; `type` was the older name.
        type: (json['category'] ?? json['type']) as String? ?? '',
        tone: json['tone'] as String? ?? '',
        categoryLabel: json['category_label'] as String? ?? '',
      );

  final String id;
  final String title;
  final String body;
  final String time;
  final bool read;
  final String type;

  /// Severity the backend already worked out: info / warning / danger.
  final String tone;

  /// Arabic label for the category, ready to show ("رسوم", "غياب", …).
  final String categoryLabel;
}

class QuizRow {
  QuizRow({
    required this.id,
    required this.title,
    required this.subject,
    this.questions = 0,
    this.minutes = 0,
    this.status = '',
    this.score,
    this.maxScore,
    this.dueDate,
  });

  factory QuizRow.fromJson(Map<String, dynamic> json) => QuizRow(
    id: (json['id'] ?? json['name']) as String? ?? '',
    title: json['title'] as String? ?? '',
    subject: (json['subject'] ?? json['course']) as String? ?? '',
    questions: (json['questions'] as num?)?.toInt() ?? 0,
    minutes: (json['duration'] as num?)?.toInt() ?? 0,
    status: json['status'] as String? ?? '',
    score: (json['score'] as num?)?.toDouble(),
    maxScore: (json['max_score'] as num?)?.toDouble(),
    dueDate: json['due_date'] as String?,
  );

  final String id;
  final String title;
  final String subject;
  final int questions;
  final int minutes;
  final String status;
  final double? score;
  final double? maxScore;
  final String? dueDate;
}

class GroupRef {
  GroupRef({
    required this.name,
    required this.label,
    this.students = 0,
    this.program,
  });

  factory GroupRef.fromJson(Map<String, dynamic> json) => GroupRef(
    name: (json['name'] ?? json['id']) as String? ?? '',
    label:
        (json['student_group_name'] ?? json['label'] ?? json['name'])
            as String? ??
        '',
    students: (json['students'] as num?)?.toInt() ?? 0,
    program: json['program'] as String?,
  );

  final String name;
  final String label;
  final int students;

  /// الصف (البرنامج) الذي تتبع له الشعبة.
  final String? program;
}

/// Currency formatting used across the finance screens (web app's `money()`).
String money(num? value) {
  final n = (value ?? 0).round();
  final digits = n.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '${n < 0 ? '-' : ''}$buffer ₪';
}

/// One behaviour note — a merit or a demerit recorded against a student.
class BehaviourRow {
  BehaviourRow({
    required this.id,
    required this.student,
    required this.studentName,
    required this.date,
    required this.type,
    required this.points,
    this.typeRaw = '',
    this.category,
    this.description,
    this.actionTaken,
    this.parentNotified = false,
  });

  factory BehaviourRow.fromJson(Map<String, dynamic> json) => BehaviourRow(
    id: json['id'] as String? ?? '',
    student: json['student'] as String? ?? '',
    studentName: json['student_name'] as String? ?? '',
    date: json['date'] as String? ?? '',
    // `type` is already Arabic ("إيجابي"); `type_raw` is the English key.
    type: json['type'] as String? ?? '',
    typeRaw: json['type_raw'] as String? ?? '',
    points: (json['points'] as num?)?.toInt() ?? 0,
    category: json['category'] as String?,
    description: json['description'] as String?,
    actionTaken: json['action_taken'] as String?,
    parentNotified: json['parent_notified'] == true,
  );

  final String id;
  final String student;
  final String studentName;
  final String date;
  final String type;
  final String typeRaw;
  final int points;
  final String? category;
  final String? description;
  final String? actionTaken;
  final bool parentNotified;

  /// Positive notes earn points, negative ones cost them.
  bool get isPositive =>
      typeRaw.toLowerCase() == 'positive' || (typeRaw.isEmpty && points >= 0);
}

/// صفحة ملاحظات سلوكية مع ملخّصها كما يرجعه `wellbeing.list_behaviour`.
class BehaviourPage {
  BehaviourPage({
    required this.rows,
    this.positive = 0,
    this.negative = 0,
    this.netPoints = 0,
    this.total = 0,
  });

  factory BehaviourPage.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    return BehaviourPage(
      rows: ((json['items'] as List?) ?? const [])
          .map((e) => BehaviourRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      positive: (summary['positive'] as num?)?.toInt() ?? 0,
      negative: (summary['negative'] as num?)?.toInt() ?? 0,
      netPoints: (summary['net_points'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }

  final List<BehaviourRow> rows;
  final int positive;
  final int negative;
  final int netPoints;
  final int total;

  /// الملخّص ذو معنى فقط حين يخصّ طالباً بعينه.
  bool get hasSummary => positive > 0 || negative > 0 || netPoints != 0;
}

/// A student's health file: the standing record, not one visit.
class HealthRecord {
  HealthRecord({
    required this.id,
    required this.student,
    required this.studentName,
    this.bloodGroup,
    this.chronicConditions,
    this.allergies,
    this.medications,
    this.emergencyContact,
    this.emergencyPhone,
    this.specialNeeds,
    this.lastCheckup,
    this.visits = 0,
    this.updated,
  });

  /// يقبل شكلي الرد: صف من `list_health_records`، أو الرد المفصّل من
  /// `get_health_record` الذي يضع الملف داخل `record` بأسماء حقول أطول.
  factory HealthRecord.fromJson(Map<String, dynamic> json) {
    final r = json['record'] as Map<String, dynamic>? ?? json;
    final visits = json['visits'];
    return HealthRecord(
      id: (r['id'] ?? r['name']) as String? ?? '',
      student: (r['student'] ?? json['student']) as String? ?? '',
      studentName: (r['student_name'] ?? json['student_name']) as String? ?? '',
      bloodGroup: r['blood_group'] as String?,
      chronicConditions: r['chronic_conditions'] as String?,
      allergies: r['allergies'] as String?,
      medications: r['medications'] as String?,
      specialNeeds: r['special_needs'] as String?,
      emergencyContact:
          (r['emergency_contact_name'] ?? r['emergency_contact']) as String?,
      emergencyPhone:
          (r['emergency_contact_phone'] ?? r['emergency_phone']) as String?,
      lastCheckup: r['last_checkup'] as String?,
      // في القائمة `visits` عدد؛ في الرد المفصّل قائمة زيارات.
      visits: visits is num
          ? visits.toInt()
          : (visits is List ? visits.length : 0),
      updated: r['updated'] as String?,
    );
  }

  final String id;
  final String student;
  final String studentName;
  final String? bloodGroup;
  final String? chronicConditions;
  final String? allergies;
  final String? medications;
  final String? emergencyContact;
  final String? emergencyPhone;
  final String? specialNeeds;
  final String? lastCheckup;
  final int visits;
  final String? updated;

  /// Whether there is anything a teacher must know before a trip or a lesson.
  bool get hasFlags =>
      (allergies?.trim().isNotEmpty ?? false) ||
      (chronicConditions?.trim().isNotEmpty ?? false) ||
      (medications?.trim().isNotEmpty ?? false) ||
      (specialNeeds?.trim().isNotEmpty ?? false);
}

/// نشاط أو رحلة مدرسية.
class ActivityRow {
  ActivityRow({
    required this.id,
    required this.title,
    required this.type,
    required this.typeLabel,
    required this.status,
    required this.statusLabel,
    this.startDate = '',
    this.endDate = '',
    this.fromTime = '',
    this.toTime = '',
    this.location,
    this.capacity = 0,
    this.fee = 0,
    this.supervisor,
    this.requiresConsent = false,
    this.registrations = 0,
    this.registered = false,
    this.consentGiven,
    this.enrolment,
  });

  factory ActivityRow.fromJson(Map<String, dynamic> json) => ActivityRow(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    type: json['type'] as String? ?? '',
    typeLabel: json['type_label'] as String? ?? '',
    status: json['status'] as String? ?? '',
    statusLabel: json['status_label'] as String? ?? '',
    startDate: json['start_date'] as String? ?? '',
    endDate: json['end_date'] as String? ?? '',
    fromTime: json['from_time'] as String? ?? '',
    toTime: json['to_time'] as String? ?? '',
    location: json['location'] as String?,
    capacity: (json['capacity'] as num?)?.toInt() ?? 0,
    fee: (json['fee'] as num?)?.toDouble() ?? 0,
    supervisor: json['supervisor'] as String?,
    requiresConsent: json['requires_consent'] == true,
    registrations: (json['registrations'] as num?)?.toInt() ?? 0,
    registered: json['registered'] == true || json['is_registered'] == true,
    consentGiven: json['consent_given'] as bool?,
    enrolment: (json['enrolment'] ?? json['enrollment']) as String?,
  );

  final String id;
  final String title;
  final String type;
  final String typeLabel;
  final String status;
  final String statusLabel;
  final String startDate;
  final String endDate;
  final String fromTime;
  final String toTime;
  final String? location;
  final int capacity;
  final double fee;
  final String? supervisor;
  final bool requiresConsent;
  final int registrations;
  final bool registered;
  final bool? consentGiven;

  /// معرّف تسجيل هذا المستخدم في النشاط — يلزم للإلغاء والموافقة.
  final String? enrolment;

  bool get isOpen => status.toLowerCase() == 'open';

  /// المقاعد المتبقية، أو null إن كانت السعة غير محدودة.
  int? get seatsLeft => capacity > 0 ? (capacity - registrations) : null;

  bool get isFull {
    final left = seatsLeft;
    return left != null && left <= 0;
  }

  /// التاريخ والوقت في سطر واحد.
  String get whenLabel {
    final parts = <String>[];
    if (startDate.isNotEmpty) {
      parts.add(
        endDate.isNotEmpty && endDate != startDate
            ? '$startDate → $endDate'
            : startDate,
      );
    }
    if (fromTime.isNotEmpty) {
      final from = fromTime.length >= 5 ? fromTime.substring(0, 5) : fromTime;
      final to = toTime.length >= 5 ? toTime.substring(0, 5) : toTime;
      parts.add(to.isNotEmpty ? '$from-$to' : from);
    }
    return parts.join(' · ');
  }
}

/// مصدر تعليمي: مستند أو فيديو أو ورقة عمل…
class ResourceRow {
  ResourceRow({
    required this.id,
    required this.title,
    required this.type,
    this.typeLabel = '',
    this.course,
    this.description,
    this.fileUrl,
    this.link,
    this.uploadedOn,
    this.instructor,
    this.topic,
    this.views = 0,
  });

  factory ResourceRow.fromJson(Map<String, dynamic> json) => ResourceRow(
    id: (json['id'] ?? json['name']) as String? ?? '',
    title: json['title'] as String? ?? '',
    type: json['type'] as String? ?? '',
    typeLabel: json['type_label'] as String? ?? '',
    course: (json['course'] ?? json['subject']) as String?,
    description: json['description'] as String?,
    // المرفوعات تصل في `files`؛ الروابط الخارجية في `url`.
    fileUrl: ((json['files'] as List?)?.isNotEmpty ?? false)
        ? ((json['files'] as List).first as Map)['file_url'] as String?
        : (json['file_url'] ?? json['file']) as String?,
    link: (json['url'] ?? json['link']) as String?,
    uploadedOn:
        (json['published_on'] ?? json['uploaded_on'] ?? json['creation'])
            as String?,
    instructor: json['instructor'] as String?,
    topic: json['topic'] as String?,
    views: (json['views'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String title;
  final String type;
  final String typeLabel;
  final String? course;
  final String? description;
  final String? fileUrl;
  final String? link;
  final String? uploadedOn;
  final String? instructor;
  final String? topic;
  final int views;

  /// ما يُفتح عند الضغط: ملف مرفوع أو رابط خارجي.
  String? get target =>
      (fileUrl != null && fileUrl!.isNotEmpty) ? fileUrl : link;

  /// الوصف مخزَّن HTML، فيُنظَّف قبل العرض.
  String get plainDescription => stripHtml(description ?? '');
}

/// استبيان موجّه للطلاب أو أولياء الأمور.
class SurveyRow {
  SurveyRow({
    required this.id,
    required this.title,
    this.audienceLabel = '',
    this.statusLabel = '',
    this.intro,
    this.opensOn,
    this.closesOn,
    this.anonymous = false,
    this.responses = 0,
    this.answered = false,
    this.open = false,
  });

  factory SurveyRow.fromJson(Map<String, dynamic> json) => SurveyRow(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    audienceLabel: json['audience_label'] as String? ?? '',
    statusLabel: json['status_label'] as String? ?? '',
    intro: json['intro'] as String?,
    opensOn: json['opens_on'] as String?,
    closesOn: json['closes_on'] as String?,
    anonymous: json['anonymous'] == true,
    responses: (json['responses'] as num?)?.toInt() ?? 0,
    answered: json['answered'] == true,
    open: json['open'] == true,
  );

  final String id;
  final String title;
  final String audienceLabel;
  final String statusLabel;
  final String? intro;
  final String? opensOn;
  final String? closesOn;
  final bool anonymous;
  final int responses;
  final bool answered;
  final bool open;
}

/// صف في سجل الطلاب (`students.list_students`).
/// طالب في روستر شعبة — ما يعيده `academics.class_students`.
class RosterStudent {
  RosterStudent({required this.id, required this.name, this.rollNumber});

  factory RosterStudent.fromJson(Map<String, dynamic> json) => RosterStudent(
    id: (json['id'] ?? json['student'] ?? json['name']) as String? ?? '',
    name:
        (json['name'] ?? json['student_name'] ?? json['label']) as String? ??
        '',
    rollNumber: (json['roll_number'] as num?)?.toInt(),
  );

  final String id;
  final String name;
  final int? rollNumber;

  String get initials => monogram(name);
}

class StudentRow {
  StudentRow({
    required this.id,
    required this.name,
    this.gender = '',
    this.image,
    this.email,
    this.phone,
    this.grade,
    this.section,
    this.guardian,
    this.guardianPhone,
    this.attendanceRate = 0,
    this.average = 0,
    this.feeTotal = 0,
    this.feePaid = 0,
    this.status = 'draft',
    this.active = true,
    this.enrolled = '',
  });

  factory StudentRow.fromJson(Map<String, dynamic> json) => StudentRow(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    gender: json['gender'] as String? ?? '',
    image: json['image'] as String?,
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    grade: json['grade'] as String?,
    section: json['section'] as String?,
    guardian: json['guardian'] as String?,
    guardianPhone: json['guardianPhone'] as String?,
    attendanceRate: (json['attendanceRate'] as num?)?.toDouble() ?? 0,
    average: (json['average'] as num?)?.toDouble() ?? 0,
    feeTotal: (json['feeTotal'] as num?)?.toDouble() ?? 0,
    feePaid: (json['feePaid'] as num?)?.toDouble() ?? 0,
    status: json['status'] as String? ?? 'draft',
    active: json['active'] != false,
    enrolled: json['enrolled'] as String? ?? '',
  );

  final String id;
  final String name;
  final String gender;
  final String? image;
  final String? email;
  final String? phone;
  final String? grade;
  final String? section;
  final String? guardian;
  final String? guardianPhone;
  final double attendanceRate;
  final double average;
  final double feeTotal;
  final double feePaid;

  /// حالة الرسوم لا حالة التسجيل.
  final String status;
  final bool active;
  final String enrolled;

  double get feeOutstanding => (feeTotal - feePaid).clamp(0, double.infinity);

  /// «الصف الأول - أ» للعرض في سطر واحد.
  String get classLabel =>
      [grade, section].where((v) => v != null && v.isNotEmpty).join(' - ');

  String get initials => monogram(name);
}

/// شعبة دراسية (`academics.list_classes`).
class ClassRow {
  ClassRow({
    required this.name,
    required this.label,
    this.program,
    this.batch,
    this.academicYear,
    this.students = 0,
    this.capacity = 0,
    this.homeroom,
    this.subjects = const [],
  });

  factory ClassRow.fromJson(Map<String, dynamic> json) => ClassRow(
    name: json['name'] as String? ?? '',
    label: (json['student_group_name'] ?? json['name']) as String? ?? '',
    program: json['program'] as String?,
    batch: json['batch'] as String?,
    academicYear: json['academic_year'] as String?,
    students: (json['students'] as num?)?.toInt() ?? 0,
    capacity: (json['capacity'] as num?)?.toInt() ?? 0,
    homeroom: json['homeroom'] as String?,
    subjects: ((json['subjects'] as List?) ?? const []).cast<String>(),
  );

  final String name;
  final String label;
  final String? program;
  final String? batch;
  final String? academicYear;
  final int students;
  final int capacity;
  final String? homeroom;
  final List<String> subjects;

  /// المقاعد الشاغرة، أو null حين لا سعة محدّدة.
  int? get seatsLeft => capacity > 0 ? capacity - students : null;

  /// نسبة الامتلاء لشريط التقدّم.
  double get fillRatio =>
      capacity > 0 ? (students / capacity).clamp(0.0, 1.0) : 0.0;
}

/// معلّم (`academics.list_teachers`).
class TeacherRow {
  TeacherRow({
    required this.id,
    required this.name,
    this.gender,
    this.image,
    this.status,
    this.department,
    this.classes = const [],
    this.phone,
    this.email,
  });

  factory TeacherRow.fromJson(Map<String, dynamic> json) => TeacherRow(
    id: (json['id'] ?? json['name']) as String? ?? '',
    name: (json['instructor_name'] ?? json['name']) as String? ?? '',
    gender: json['gender'] as String?,
    image: json['image'] as String?,
    status: json['status'] as String?,
    department: json['department'] as String?,
    classes: ((json['classes'] as List?) ?? const []).cast<String>(),
    phone: json['phone'] as String?,
    email: json['email'] as String?,
  );

  final String id;
  final String name;
  final String? gender;
  final String? image;
  final String? status;
  final String? department;
  final List<String> classes;
  final String? phone;
  final String? email;

  bool get isActive => (status ?? 'Active').toLowerCase() == 'active';
  String get initials => monogram(name);
}

/// مادة دراسية (`academics.list_subjects`).
class SubjectRow {
  SubjectRow({
    required this.id,
    required this.name,
    this.code,
    this.department,
    this.grades = const [],
    this.teacher,
  });

  factory SubjectRow.fromJson(Map<String, dynamic> json) => SubjectRow(
    id: (json['id'] ?? json['name']) as String? ?? '',
    name: (json['course_name'] ?? json['name']) as String? ?? '',
    code: json['code'] as String?,
    department: json['department'] as String?,
    grades: ((json['grades'] as List?) ?? const []).cast<String>(),
    teacher: json['teacher'] as String?,
  );

  final String id;
  final String name;
  final String? code;
  final String? department;
  final List<String> grades;
  final String? teacher;
}

/// ولي أمر (`students.list_guardians`).
class GuardianRow {
  GuardianRow({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.occupation,
    this.user,
    this.childrenCount = 0,
  });

  factory GuardianRow.fromJson(Map<String, dynamic> json) => GuardianRow(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    email: json['email'] as String?,
    phone: (json['phone'] ?? json['alternate_phone']) as String?,
    occupation: json['occupation'] as String?,
    user: json['user'] as String?,
    childrenCount: (json['children_count'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final String? email;
  final String? phone;
  final String? occupation;

  /// حساب الدخول المرتبط، إن وُجد.
  final String? user;
  final int childrenCount;

  bool get hasLogin => user != null && user!.isNotEmpty;
  String get initials => monogram(name);
}

/// طلب التحاق (`admissions.list_applicants`) — بأسماء camelCase.
class ApplicantRow {
  ApplicantRow({
    required this.id,
    required this.name,
    required this.status,
    required this.statusLabel,
    this.statusTone = '',
    this.idNumber,
    this.appliedOn,
    this.program,
    this.academicYear,
    this.email,
    this.mobile,
  });

  factory ApplicantRow.fromJson(Map<String, dynamic> json) => ApplicantRow(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    status: json['status'] as String? ?? '',
    statusLabel: json['statusLabel'] as String? ?? '',
    statusTone: json['statusTone'] as String? ?? '',
    idNumber: json['idNumber'] as String?,
    appliedOn: json['appliedOn'] as String?,
    program: json['program'] as String?,
    academicYear: json['academicYear'] as String?,
    email: json['email'] as String?,
    mobile: json['mobile'] as String?,
  );

  final String id;
  final String name;
  final String status;
  final String statusLabel;

  /// نبرة اللون التي حسمها الباك اند (success / warning / …).
  final String statusTone;
  final String? idNumber;
  final String? appliedOn;
  final String? program;
  final String? academicYear;
  final String? email;
  final String? mobile;

  String get initials => monogram(name);
}

/// تسجيل دراسي (`enrollment.list_enrollments`).
class EnrollmentRow {
  EnrollmentRow({
    required this.id,
    required this.student,
    required this.studentName,
    this.program,
    this.academicYear,
    this.academicTerm,
    this.batch,
    this.enrolledOn,
    this.status = '',
    this.docstatus = 0,
  });

  factory EnrollmentRow.fromJson(Map<String, dynamic> json) => EnrollmentRow(
    id: json['id'] as String? ?? '',
    student: json['student'] as String? ?? '',
    studentName: json['studentName'] as String? ?? '',
    program: json['program'] as String?,
    academicYear: json['academicYear'] as String?,
    academicTerm: json['academicTerm'] as String?,
    batch: json['batch'] as String?,
    enrolledOn: json['enrolledOn'] as String?,
    status: json['status'] as String? ?? '',
    docstatus: (json['docstatus'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String student;
  final String studentName;
  final String? program;
  final String? academicYear;
  final String? academicTerm;
  final String? batch;
  final String? enrolledOn;
  final String status;

  /// 0 مسودة · 1 معتمد · 2 ملغى — اصطلاح Frappe.
  final int docstatus;

  bool get isDraft => docstatus == 0;
  bool get isSubmitted => docstatus == 1;
  bool get isCancelled => docstatus == 2;
}

/// كتاب في المكتبة (`resources.list_books`).
class BookRow {
  BookRow({
    required this.id,
    required this.title,
    this.author,
    this.category,
    this.shelf,
    this.totalCopies = 0,
    this.availableCopies = 0,
  });

  factory BookRow.fromJson(Map<String, dynamic> json) => BookRow(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    author: json['author'] as String?,
    category: json['category'] as String?,
    shelf: json['shelf'] as String?,
    totalCopies: (json['total_copies'] as num?)?.toInt() ?? 0,
    availableCopies: (json['available_copies'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String title;
  final String? author;
  final String? category;
  final String? shelf;
  final int totalCopies;
  final int availableCopies;

  bool get isAvailable => availableCopies > 0;
}

/// استعارة كتاب (`resources.list_loans`).
class LoanRow {
  LoanRow({
    required this.id,
    required this.bookTitle,
    required this.status,
    this.statusRaw = '',
    this.studentName,
    this.issueDate,
    this.dueDate,
    this.returnDate,
  });

  factory LoanRow.fromJson(Map<String, dynamic> json) => LoanRow(
    id: json['id'] as String? ?? '',
    bookTitle: json['book_title'] as String? ?? '',
    // `status` عربي جاهز، و`status_raw` هو المفتاح الإنجليزي.
    status: json['status'] as String? ?? '',
    statusRaw: json['status_raw'] as String? ?? '',
    studentName: json['student_name'] as String?,
    issueDate: json['issue_date'] as String?,
    dueDate: json['due_date'] as String?,
    returnDate: json['return_date'] as String?,
  );

  final String id;
  final String bookTitle;
  final String status;
  final String statusRaw;
  final String? studentName;
  final String? issueDate;
  final String? dueDate;
  final String? returnDate;

  bool get isOverdue => statusRaw.toLowerCase() == 'overdue';
  bool get isReturned => statusRaw.toLowerCase() == 'returned';
}

/// خط نقل مدرسي (`resources.list_routes`).
class RouteRow {
  RouteRow({
    required this.id,
    required this.name,
    this.vehicleNumber,
    this.driverName,
    this.driverPhone,
    this.capacity = 0,
    this.assigned = 0,
    this.seatsLeft = 0,
    this.departureTime,
    this.returnTime,
  });

  factory RouteRow.fromJson(Map<String, dynamic> json) => RouteRow(
    id: json['id'] as String? ?? '',
    name: json['route_name'] as String? ?? '',
    vehicleNumber: json['vehicle_number'] as String?,
    driverName: json['driver_name'] as String?,
    driverPhone: json['driver_phone'] as String?,
    capacity: (json['capacity'] as num?)?.toInt() ?? 0,
    assigned: (json['assigned'] as num?)?.toInt() ?? 0,
    seatsLeft: (json['seats_left'] as num?)?.toInt() ?? 0,
    departureTime: json['departure_time'] as String?,
    returnTime: json['return_time'] as String?,
  );

  final String id;
  final String name;
  final String? vehicleNumber;
  final String? driverName;
  final String? driverPhone;
  final int capacity;
  final int assigned;
  final int seatsLeft;
  final String? departureTime;
  final String? returnTime;

  /// `7:00:00` → `7:00`
  static String _short(String? t) {
    if (t == null || t.isEmpty) return '';
    final parts = t.split(':');
    if (parts.length < 2) return t;
    return '${parts[0].padLeft(2, '0')}:${parts[1]}';
  }

  String get departure => _short(departureTime);
  String get back => _short(returnTime);
}

/// اشتراك طالب في خط نقل (`resources.list_transport_assignments`).
class TransportAssignment {
  TransportAssignment({
    required this.id,
    required this.student,
    required this.studentName,
    this.route,
    this.routeName,
    this.stop,
    this.active = true,
    this.startDate,
    this.endDate,
  });

  factory TransportAssignment.fromJson(Map<String, dynamic> json) =>
      TransportAssignment(
        id: json['id'] as String? ?? '',
        student: json['student'] as String? ?? '',
        studentName: json['student_name'] as String? ?? '',
        route: json['route'] as String?,
        routeName: json['route_name'] as String?,
        stop: json['stop'] as String?,
        active: json['active'] != false,
        startDate: json['start_date'] as String?,
        endDate: json['end_date'] as String?,
      );

  final String id;
  final String student;
  final String studentName;
  final String? route;
  final String? routeName;
  final String? stop;
  final bool active;
  final String? startDate;
  final String? endDate;
}

// ============================================================ المراسلات

/// مجلد في صندوق البريد. التسميات تصل عربية جاهزة من الخادم.
class MailFolder {
  MailFolder({required this.key, required this.label, this.count = 0});

  factory MailFolder.fromJson(Map<String, dynamic> json) => MailFolder(
    key: json['key'] as String? ?? '',
    label: json['label'] as String? ?? '',
    count: (json['count'] as num?)?.toInt() ?? 0,
  );

  final String key;
  final String label;
  final int count;
}

/// رسالة في القائمة أو مفتوحة.
///
/// `id` هو المعرّف الذي تمرّره لـ `get_message` و`set_flags`.
class MailMessage {
  MailMessage({
    required this.id,
    required this.thread,
    required this.sender,
    required this.senderName,
    required this.sentOn,
    this.subject,
    this.preview = '',
    this.body,
    this.isDraft = false,
    this.replyTo,
    this.aboutStudent,
    this.recipients = const [],
    this.audienceKey,
    this.audienceLabel,
    this.audienceCount = 0,
    this.attachments = const [],
    this.outgoing = false,
    this.isRead = false,
    this.isStarred = false,
    this.isArchived = false,
    this.isDeleted = false,
    this.threadMessages = const [],
    this.noReply = false,
    this.copyGuardians = false,
    this.scheduledFor,
    this.isScheduled = false,
    this.sendFailedReason,
  });

  factory MailMessage.fromJson(Map<String, dynamic> json) => MailMessage(
    id: json['id'] as String? ?? '',
    thread: json['thread'] as String? ?? '',
    sender: json['sender'] as String? ?? '',
    senderName: json['sender_name'] as String? ?? '',
    sentOn: json['sent_on'] as String? ?? '',
    subject: json['subject'] as String?,
    preview: json['preview'] as String? ?? '',
    body: json['body'] as String?,
    isDraft: json['is_draft'] == true,
    replyTo: json['reply_to'] as String?,
    aboutStudent: json['about_student'] as String?,
    recipients: ((json['recipients'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
    audienceKey: json['audience_key'] as String?,
    audienceLabel: json['audience_label'] as String?,
    audienceCount: (json['audience_count'] as num?)?.toInt() ?? 0,
    attachments: ((json['attachments'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
    outgoing: json['outgoing'] == true,
    isRead: json['is_read'] == true,
    isStarred: json['is_starred'] == true,
    isArchived: json['is_archived'] == true,
    isDeleted: json['is_deleted'] == true,
    threadMessages: ((json['thread_messages'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
    noReply: json['no_reply'] == true,
    copyGuardians: json['copy_guardians'] == true,
    scheduledFor: json['scheduled_for'] as String?,
    isScheduled: json['is_scheduled'] == true,
    sendFailedReason: json['send_failed_reason'] as String?,
  );

  final String id;
  final String thread;
  final String sender;
  final String senderName;
  final String sentOn;
  final String? subject;

  /// مقتطف النص للقائمة؛ `body` يصل مع `get_message` فقط.
  final String preview;
  final String? body;
  final bool isDraft;
  final String? replyTo;
  final String? aboutStudent;
  final List<Map<String, dynamic>> recipients;

  /// رسالة موجّهة لجمهور: نعرض بطاقة الجمهور بدل قائمة الأسماء.
  final String? audienceKey;
  final String? audienceLabel;
  final int audienceCount;
  final List<Map<String, dynamic>> attachments;
  final bool outgoing;
  final bool isRead;
  final bool isStarred;
  final bool isArchived;

  /// في المحذوفات — عند المستلم أو في نسخة المُرسِل.
  final bool isDeleted;
  final List<Map<String, dynamic>> threadMessages;

  /// رسالة لا تُردّ عليها. الخادم يرفض الرد أيضاً، فإخفاء الزر راحةٌ لا حاجز.
  final bool noReply;

  /// نسخة تلقائية ذهبت لولي الأمر مع الطالب.
  final bool copyGuardians;

  /// رسالة مجدولة لم تُرسل بعد — لا تصل الأسرة إطلاقاً، ويراها المرسِل فقط.
  final String? scheduledFor;
  final bool isScheduled;
  final String? sendFailedReason;

  bool get toAudience => audienceKey != null && audienceKey!.isNotEmpty;
  bool get canReply => !noReply && !isDraft && !isScheduled;
  String get initials => monogram(senderName);

  /// النص المعروض في القائمة: الموضوع، وإلا المقتطف.
  String get titleLine =>
      (subject?.trim().isNotEmpty ?? false) ? subject!.trim() : preview;

  /// نص الرسالة بلا وسوم HTML.
  String get plainBody => stripHtml(body ?? '');
}

/// جمهور مسموح للمستخدم الحالي (`mail_policy.my_audiences`).
class MailAudience {
  MailAudience({
    required this.key,
    required this.label,
    this.scope = '',
    this.kind = '',
  });

  factory MailAudience.fromJson(Map<String, dynamic> json) => MailAudience(
    key: json['key'] as String? ?? '',
    label: json['label'] as String? ?? '',
    scope: json['scope'] as String? ?? '',
    kind: json['kind'] as String? ?? '',
  );

  final String key;
  final String label;

  /// `all` أو `mine` — يحدّد إن كان الجمهور قابلاً للتضييق بالشعب.
  final String scope;

  /// teacher / parent / student / office.
  final String kind;

  bool get canNarrow => scope == 'mine';
}

// ==================================================== طلبات الطباعة

class PrintRequest {
  PrintRequest({
    required this.id,
    required this.title,
    required this.status,
    this.statusLabel = '',
    this.documentType = '',
    this.typeLabel = '',
    this.priority = 'Normal',
    this.neededBy,
    this.studentGroup,
    this.course,
    this.notes,
    this.copies = 1,
    this.attachments = const [],
    this.requestedBy,
    this.requestedOn,
    this.statusTone = 'muted',
    this.secretaryNotes,
    this.handledByName,
    this.completedOn,
    this.canEdit = false,
    this.canHandle = false,
  });

  factory PrintRequest.fromJson(Map<String, dynamic> json) => PrintRequest(
    id: (json['id'] ?? json['name']) as String? ?? '',
    title: json['title'] as String? ?? '',
    status: json['status'] as String? ?? '',
    statusLabel: json['status_label'] as String? ?? '',
    documentType: json['document_type'] as String? ?? '',
    typeLabel: json['type_label'] as String? ?? '',
    priority: json['priority'] as String? ?? 'Normal',
    neededBy: json['needed_by'] as String?,
    studentGroup: json['student_group'] as String?,
    course: json['course'] as String?,
    notes: json['notes'] as String?,
    copies: (json['copies'] as num?)?.toInt() ?? 1,
    attachments: ((json['attachments'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
    requestedBy: (json['requested_by_name'] ?? json['requested_by']) as String?,
    requestedOn: (json['requested_on'] ?? json['creation']) as String?,
    statusTone: json['status_tone'] as String? ?? 'muted',
    secretaryNotes: json['secretary_notes'] as String?,
    handledByName: json['handled_by_name'] as String?,
    completedOn: json['completed_on'] as String?,
    canEdit: json['can_edit'] == true,
    canHandle: json['can_handle'] == true,
  );

  final String id;
  final String title;
  final String status;
  final String statusLabel;
  final String documentType;
  final String typeLabel;
  final String priority;
  final String? neededBy;
  final String? studentGroup;
  final String? course;
  final String? notes;
  final int copies;
  final List<Map<String, dynamic>> attachments;
  final String? requestedBy;
  final String? requestedOn;

  /// نبرة لون الحالة كما يحدّدها الخادم — تتغيّر مع حالاته لا مع جدول عندنا.
  final String statusTone;

  /// ملاحظة السكرتارية على الطلب — سبب الرفض مثلاً.
  final String? secretaryNotes;
  final String? handledByName;
  final String? completedOn;

  /// التعديل وتغيير الحالة: قرار الخادم لكل طلب، لا استنتاج من الدور.
  final bool canEdit;
  final bool canHandle;

  bool get isUrgent => priority == 'Urgent';
  bool get isDone => status == 'Collected' || status == 'Rejected';
}

// ========================================================== المجتمع

class CommunityPost {
  CommunityPost({
    required this.id,
    required this.title,
    required this.body,
    this.postType = '',
    this.typeLabel = '',
    this.audience = '',
    this.audienceLabel = '',
    this.studentGroup,
    this.className,
    this.studentName,
    this.program,
    this.audienceStudents = const [],
    this.course,
    this.courseName,
    this.authorName = '',
    this.postedOn = '',
    this.photos = const [],
    this.likes = 0,
    this.comments = 0,
    this.likedByMe = false,
    this.canEdit = false,
    this.pinned = false,
    this.allowComments = true,
    this.isPublished = true,
  });

  factory CommunityPost.fromJson(Map<String, dynamic> json) => CommunityPost(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    body: json['body'] as String? ?? '',
    postType: json['post_type'] as String? ?? '',
    typeLabel: json['type_label'] as String? ?? '',
    audience: json['audience'] as String? ?? '',
    audienceLabel: json['audience_label'] as String? ?? '',
    studentGroup: json['student_group'] as String?,
    className: json['class_name'] as String?,
    studentName: json['student_name'] as String?,
    program: json['program'] as String?,
    audienceStudents: ((json['audience_students'] as List?) ?? const [])
        .map(
          (e) => (
            id: (e as Map)['student'] as String? ?? '',
            name: (e['student_name'] ?? e['student'] ?? '') as String,
          ),
        )
        .toList(),
    course: json['course'] as String?,
    courseName: json['course_name'] as String?,
    authorName: json['author_name'] as String? ?? '',
    postedOn: json['posted_on'] as String? ?? '',
    photos: ((json['photos'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
    likes: (json['like_count'] as num?)?.toInt() ?? 0,
    comments: (json['comment_count'] as num?)?.toInt() ?? 0,
    likedByMe: json['liked_by_me'] == true,
    canEdit: json['can_edit'] == true,
    pinned: json['pinned'] == true,
    allowComments: json['allow_comments'] != false,
    isPublished: json['is_published'] != false,
  );

  final String id;
  final String title;
  final String body;
  final String postType;
  final String typeLabel;
  final String audience;
  final String audienceLabel;
  final String? studentGroup;
  final String? className;
  final String? studentName;

  /// الصف المستهدف في منشور «صف كامل».
  final String? program;

  /// الطلاب المستهدفون في منشور «طلاب محدّدون».
  final List<({String id, String name})> audienceStudents;

  /// المادة التي يخصّها المنشور، إن كان يخصّ واحدة.
  ///
  /// الطالب يدرس ثماني مواد، ولكل واحدة أخبارها. الحائط الواحد يعني أن منشور
  /// الرياضيات يمرّ وهو يبحث عنه، فالخلاصة تُقسَّم بهذا الحقل.
  final String? course;
  final String? courseName;
  final String authorName;
  final String postedOn;
  final List<Map<String, dynamic>> photos;
  final int likes;
  final int comments;
  final bool likedByMe;

  /// صلاحية التعديل/الحذف تأتي من الخادم لكل منشور — لا نستنتجها من الدور.
  final bool canEdit;
  final bool pinned;
  final bool allowComments;
  final bool isPublished;

  String get plainBody => stripHtml(body);
  String get initials => monogram(authorName);

  /// السطر الذي يوضّح لمن نُشر: شعبة، طالب، أو الجميع.
  String get scopeLine {
    final where = className ?? studentGroup;
    if (studentName != null && studentName!.isNotEmpty) return studentName!;
    if (where != null && where.isNotEmpty) return where;
    return audienceLabel;
  }
}

// ========================================================== المعرض

class GalleryAlbum {
  GalleryAlbum({
    required this.id,
    required this.title,
    this.studentGroup,
    this.className,
    this.eventDate,
    this.description,
    this.isPublished = true,
    this.coverImage,
    this.photoCount = 0,
    this.photos = const [],
    this.academicYear,
    this.academicTerm,
    this.canManage = false,
  });

  factory GalleryAlbum.fromJson(Map<String, dynamic> json) => GalleryAlbum(
    id: (json['id'] ?? json['name']) as String? ?? '',
    title: json['title'] as String? ?? '',
    studentGroup: json['student_group'] as String?,
    className: json['class_name'] as String?,
    eventDate: json['event_date'] as String?,
    description: json['description'] as String?,
    isPublished: json['is_published'] != false && json['is_published'] != 0,
    coverImage: json['cover_image'] as String?,
    photoCount:
        (json['photo_count'] as num?)?.toInt() ??
        ((json['photos'] as List?)?.length ?? 0),
    photos: ((json['photos'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
    academicYear: json['academic_year'] as String?,
    academicTerm: json['academic_term'] as String?,
    canManage: json['can_manage'] == true,
  );

  final String id;
  final String title;
  final String? studentGroup;
  final String? className;
  final String? eventDate;
  final String? description;

  /// مسودة: لا تظهر لغير من يديرها.
  final bool isPublished;
  final String? coverImage;
  final int photoCount;
  final List<Map<String, dynamic>> photos;

  /// السنة والفصل — تُعرض مع كل بيانات تاريخية حتى لا يُقرأ ألبومٌ قديم
  /// على أنه من هذا العام.
  final String? academicYear;
  final String? academicTerm;

  /// إدارة الألبوم مسموحة لهذا المستخدم — يقرّرها الخادم لكل ألبوم.
  final bool canManage;

  List<String> get photoUrls => photos
      .map((p) => (p['file_url'] ?? '') as String)
      .where((u) => u.isNotEmpty)
      .toList();

  String get term =>
      [?academicYear, ?academicTerm].where((x) => x.isNotEmpty).join(' — ');
}

// ===================================================== تسليم الواجب

/// تسليم الطالب نفسه لواجب — `my_submission` في `list_assignments`.
///
/// ⚠ وجود هذا الكائن **لا يعني التسليم**. الخادم صار ينشئ صفّ تسليم لحظة
/// فتح الطالب للواجب (`Viewed`)، وهو ما يتيح للمعلّم التمييز بين «لم
/// يطّلع» و«اطّلع ولم يُسلّم». اسأل [didSubmit] لا وجود الصف.
class MySubmission {
  MySubmission({
    required this.id,
    required this.statusRaw,
    this.serverLabel = '',
    this.score,
    this.submittedOn,
    this.feedback,
  });

  factory MySubmission.fromJson(Map<String, dynamic> json) => MySubmission(
    id: (json['id'] ?? '') as String,
    statusRaw: (json['status_raw'] ?? json['status'] ?? '') as String,
    serverLabel: (json['status'] ?? '') as String,
    score: (json['score'] as num?)?.toDouble(),
    submittedOn: json['submitted_on'] as String?,
    feedback: json['feedback'] as String?,
  );

  final String id;
  final String statusRaw;

  /// تسمية الخادم — احتياط حين تأتي حالة لا نعرفها.
  final String serverLabel;
  final double? score;
  final String? submittedOn;
  final String? feedback;

  /// هل سلّم الطالب فعلاً؟
  bool get didSubmit => submittedStatuses.contains(statusRaw);

  /// هل اطّلع دون أن يسلّم؟ هذه هي الحالة التي تستحق تنبيه الأهل.
  bool get seenNotDone => statusRaw == 'Viewed';

  /// هل رُصدت العلامة؟
  ///
  /// لا يصلح `score != null`: Frappe يخزّن الـFloat صفراً لا NULL، فالواجب
  /// غير المصحّح يصل بعلامة 0.0. والخادم لا يرسل `graded_on` في هذه
  /// النقطة، فنعتمد الحالة — وهي ما يضبطه التصحيح نفسه.
  bool get isGraded => gradedStatuses.contains(statusRaw);

  /// العلامة إن رُصدت فعلاً، وإلا `null` مهما كان الرقم القادم.
  double? get effectiveScore => isGraded ? score : null;

  bool get isLate => statusRaw == 'Late';
}

/// استفسار طالب عن واجب.
class AssignmentQuestion {
  AssignmentQuestion({
    required this.id,
    required this.body,
    this.studentName,
    this.askedOn = '',
    this.answer,
    this.answeredOn,
    this.isPublic = false,
    this.mine = false,
    this.answered = false,
  });

  factory AssignmentQuestion.fromJson(Map<String, dynamic> json) =>
      AssignmentQuestion(
        id: (json['id'] ?? '') as String,
        body: (json['body'] ?? '') as String,
        studentName: json['student_name'] as String?,
        askedOn: (json['asked_on'] ?? '') as String,
        answer: json['answer'] as String?,
        answeredOn: json['answered_on'] as String?,
        isPublic: json['is_public'] == true,
        mine: json['mine'] == true,
        answered: json['answered'] == true,
      );

  final String id;
  final String body;
  final String? studentName;
  final String askedOn;
  final String? answer;
  final String? answeredOn;

  /// جعله المعلّم عاماً — يراه بقية الطلاب، وقد يغنيهم عن سؤال جديد.
  final bool isPublic;
  final bool mine;
  final bool answered;
}

/// حلّ الواجب. غير المنشور يصل بجسم فارغ مهما طُلب.
class AssignmentSolution {
  AssignmentSolution({
    this.published = false,
    this.body,
    this.publishedOn,
    this.files = const [],
  });

  factory AssignmentSolution.fromJson(Map<String, dynamic> json) =>
      AssignmentSolution(
        published: json['published'] == true,
        body: json['body'] as String?,
        publishedOn: json['published_on'] as String?,
        files: ((json['files'] as List?) ?? const [])
            .cast<Map<String, dynamic>>(),
      );

  final bool published;
  final String? body;
  final String? publishedOn;
  final List<Map<String, dynamic>> files;

  String get plainBody => stripHtml(body ?? '');
}

// ======================================================== التقييمات

/// بند واحد داخل نموذج تقييم.
class EvaluationAnswer {
  EvaluationAnswer({
    required this.category,
    required this.item,
    required this.value,
    this.score,
    this.note,
  });

  factory EvaluationAnswer.fromJson(Map<String, dynamic> json) =>
      EvaluationAnswer(
        category: (json['category'] ?? '') as String,
        item: (json['item'] ?? '') as String,
        value: (json['value'] ?? '') as String,
        score: (json['score'] as num?)?.toDouble(),
        note: json['note'] as String?,
      );

  final String category;
  final String item;

  /// تقدير المعلّم بنصّه: «دائماً»، «أحياناً»… وهو الرسالة، لا الرقم.
  final String value;
  final double? score;
  final String? note;
}

/// تقييم طالب بنموذج تعرّفه المدرسة.
///
/// النسبة وحدها لا تكفي: «٦٦٪» تقول أقل بكثير من «دائماً يرتّب أدواته،
/// أحياناً يشارك». لذلك تُعرض البنود مجمّعة حسب [byCategory].
class StudentEvaluation {
  StudentEvaluation({
    required this.id,
    required this.form,
    required this.formTitle,
    required this.formType,
    this.course,
    this.studentGroup,
    this.total = 0,
    this.max = 0,
    this.percent = 0,
    this.notes,
    this.isPublished = true,
    this.evaluatedOn = '',
    this.answers = const [],
  });

  factory StudentEvaluation.fromJson(Map<String, dynamic> json) =>
      StudentEvaluation(
        id: (json['id'] ?? '') as String,
        form: (json['form'] ?? '') as String,
        formTitle: (json['form_title'] ?? '') as String,
        formType: (json['form_type'] ?? '') as String,
        course: json['course'] as String?,
        studentGroup: json['student_group'] as String?,
        total: (json['total'] as num?)?.toDouble() ?? 0,
        max: (json['max'] as num?)?.toDouble() ?? 0,
        percent: (json['percent'] as num?)?.toDouble() ?? 0,
        notes: json['notes'] as String?,
        isPublished: json['is_published'] != false,
        evaluatedOn: (json['evaluated_on'] ?? '') as String,
        answers: ((json['answers'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(EvaluationAnswer.fromJson)
            .toList(),
      );

  final String id;
  final String form;
  final String formTitle;

  /// «سلوك» يُعرض في شاشة السلوك، والباقي في شاشة التقييمات.
  final String formType;
  final String? course;
  final String? studentGroup;
  final double total;
  final double max;
  final double percent;
  final String? notes;
  final bool isPublished;
  final String evaluatedOn;
  final List<EvaluationAnswer> answers;

  bool get isBehaviour => formType == 'سلوك';

  /// البنود مجمّعة حسب المجال، بترتيب ورودها من النموذج.
  Map<String, List<EvaluationAnswer>> get byCategory {
    final out = <String, List<EvaluationAnswer>>{};
    for (final a in answers) {
      out.putIfAbsent(a.category, () => []).add(a);
    }
    return out;
  }
}

// ====================================================== دفتر الحصص

/// حصة موثّقة: ما جرى فيها وما طُلب بعدها.
class ClassLogEntry {
  ClassLogEntry({
    required this.id,
    required this.date,
    this.studentGroup,
    this.groupName,
    this.course,
    this.topic = '',
    this.whatWasDone,
    this.homework,
    this.fromTime,
    this.toTime,
    this.periodOrder,
    this.attachments = const [],
  });

  factory ClassLogEntry.fromJson(Map<String, dynamic> json) => ClassLogEntry(
    id: (json['id'] ?? json['name'] ?? '') as String,
    date: (json['date'] ?? '') as String,
    studentGroup: json['student_group'] as String?,
    groupName: json['group_name'] as String?,
    course: json['course'] as String?,
    topic: (json['topic'] ?? '') as String,
    whatWasDone: json['what_was_done'] as String?,
    homework: json['homework'] as String?,
    fromTime: json['from_time'] as String?,
    toTime: json['to_time'] as String?,
    periodOrder: (json['period_order'] as num?)?.toInt(),
    attachments: ((json['attachments'] as List?) ?? const [])
        .cast<Map<String, dynamic>>(),
  );

  final String id;
  final String date;
  final String? studentGroup;
  final String? groupName;
  final String? course;
  final String topic;

  /// HTML من محرّر Frappe — يمرّ عبر [stripHtml] قبل العرض.
  final String? whatWasDone;
  final String? homework;
  final String? fromTime;
  final String? toTime;
  final int? periodOrder;
  final List<Map<String, dynamic>> attachments;

  String get doneText => stripHtml(whatWasDone ?? '');
  String get homeworkText => stripHtml(homework ?? '');
  bool get hasHomework => homeworkText.trim().isNotEmpty;

  String get timeRange {
    final f = fromTime, t = toTime;
    if (f == null || f.isEmpty || t == null || t.isEmpty) return '';
    return '${f.substring(0, 5)} – ${t.substring(0, 5)}';
  }
}

// ======================================================== المواعيد

/// موظّف يمكن حجز موعد معه.
class StaffMember {
  StaffMember({
    required this.user,
    required this.name,
    this.hasHours = false,
    this.subjects = const [],
  });

  factory StaffMember.fromJson(Map<String, dynamic> json) => StaffMember(
    user: (json['user'] ?? '') as String,
    name: (json['name'] ?? '') as String,
    hasHours: json['has_hours'] == true,
    subjects: ((json['subjects'] as List?) ?? const [])
        .map((e) => '$e')
        .toList(),
  );

  final String user;
  final String name;

  /// من لم يحدّد ساعات استقبال لا يمكن حجزه — نقول ذلك قبل فتح أسبوع فارغ.
  final bool hasHours;
  final List<String> subjects;

  String get initials => monogram(name);
}

/// وقت شاغر واحد.
class AvailabilitySlot {
  AvailabilitySlot({required this.from, this.to});

  factory AvailabilitySlot.fromJson(Map<String, dynamic> json) =>
      AvailabilitySlot(
        from: (json['from_time'] ?? json['from'] ?? '') as String,
        to: (json['to_time'] ?? json['to']) as String?,
      );

  final String from;
  final String? to;

  String get label => to == null || to!.isEmpty
      ? from.substring(0, from.length >= 5 ? 5 : from.length)
      : '${from.substring(0, 5)} – ${to!.substring(0, 5)}';
}

/// يوم في نافذة التوفّر.
class AvailabilityDay {
  AvailabilityDay({required this.date, this.label = '', this.slots = const []});

  factory AvailabilityDay.fromJson(Map<String, dynamic> json) =>
      AvailabilityDay(
        date: (json['date'] ?? '') as String,
        label: (json['label'] ?? json['day_label'] ?? '') as String,
        slots: ((json['slots'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(AvailabilitySlot.fromJson)
            .toList(),
      );

  final String date;
  final String label;
  final List<AvailabilitySlot> slots;
}

/// موعد محجوز.
class Appointment {
  Appointment({
    required this.id,
    required this.status,
    this.statusLabel = '',
    this.statusTone = 'muted',
    this.staffName,
    this.requesterName,
    this.date = '',
    this.fromTime,
    this.toTime,
    this.subject = '',
    this.notes,
    this.studentName,
    this.reason,
    this.canCancel = false,
    this.canDecide = false,
    this.isStaff = false,
    this.location,
    this.dayLabel,
  });

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
    id: (json['id'] ?? json['name'] ?? '') as String,
    status: (json['status'] ?? '') as String,
    statusLabel: (json['status_label'] ?? '') as String,
    statusTone: (json['status_tone'] ?? 'muted') as String,
    staffName: (json['staff_name'] ?? json['staff']) as String?,
    requesterName:
        (json['requested_by_name'] ?? json['requester_name']) as String?,
    date: (json['date'] ?? '') as String,
    fromTime: json['from_time'] as String?,
    toTime: json['to_time'] as String?,
    subject: (json['subject'] ?? '') as String,
    notes: json['notes'] as String?,
    studentName: json['student_name'] as String?,
    // الخادم يرسل سبب الاعتذار في `decline_reason`؛ `reason` كان لا يصل أبداً.
    reason: (json['decline_reason'] ?? json['reason']) as String?,
    canCancel: json['can_cancel'] == true,
    canDecide: json['can_decide'] == true,
    isStaff: json['is_staff'] == true,
    location: json['location'] as String?,
    dayLabel: json['day_label'] as String?,
  );

  final String id;
  final String status;
  final String statusLabel;
  final String statusTone;
  final String? staffName;
  final String? requesterName;
  final String date;
  final String? fromTime;
  final String? toTime;
  final String subject;
  final String? notes;
  final String? studentName;
  final String? reason;
  final bool canCancel;

  /// الموعد مطلوب من المستخدم (هو الموظّف) وما زال بانتظار ردّه.
  final bool canDecide;

  /// المستخدم هو الموظّف في هذا الموعد لا طالبه.
  final bool isStaff;
  final String? location;
  final String? dayLabel;

  bool get isOpen => status == 'Requested' || status == 'Confirmed';

  String get timeLabel {
    final f = fromTime;
    if (f == null || f.isEmpty) return '';
    final t = toTime;
    return t == null || t.isEmpty
        ? f.substring(0, 5)
        : '${f.substring(0, 5)} – ${t.substring(0, 5)}';
  }
}

// ======================================================== المقارنة

/// موقع الطالب من شعبته في مادة واحدة.
class SubjectComparison {
  SubjectComparison({
    required this.course,
    required this.courseName,
    required this.studentPercent,
    this.classAverage,
    this.classHigh,
    this.gap,
    this.band = '',
    this.bandLabel = '',
    this.tone = 'muted',
    this.sample = 0,
    this.assessments = 0,
    this.rank,
    this.of,
    this.percentile,
  });

  factory SubjectComparison.fromJson(Map<String, dynamic> json) =>
      SubjectComparison(
        course: (json['course'] ?? '') as String,
        courseName: (json['course_name'] ?? json['course'] ?? '') as String,
        studentPercent: (json['student_percent'] as num?)?.toDouble() ?? 0,
        classAverage: (json['class_average'] as num?)?.toDouble(),
        classHigh: (json['class_high'] as num?)?.toDouble(),
        gap: (json['gap'] as num?)?.toDouble(),
        band: (json['band'] ?? '') as String,
        bandLabel: (json['band_label'] ?? '') as String,
        tone: (json['tone'] ?? 'muted') as String,
        sample: (json['sample'] as num?)?.toInt() ?? 0,
        assessments: (json['assessments'] as num?)?.toInt() ?? 0,
        rank: (json['rank'] as num?)?.toInt(),
        of: (json['of'] as num?)?.toInt(),
        percentile: (json['percentile'] as num?)?.toInt(),
      );

  final String course;
  final String courseName;
  final double studentPercent;

  /// `null` يعني عيّنة أصغر من الحد الأدنى: لا مقارنة ولا رسم.
  final double? classAverage;
  final double? classHigh;
  final double? gap;
  final String band;
  final String bandLabel;
  final String tone;
  final int sample;
  final int assessments;
  final int? rank;
  final int? of;
  final int? percentile;

  bool get comparable => classAverage != null;
}

/// قناة في خلاصة المجتمع: الكل، أو عام المدرسة، أو مادة بعينها.
///
/// العدّاد جزء من التعريف لا زينة: قناة فارغة تبويب يُهدر ضغطة.
class FeedChannel {
  const FeedChannel({
    required this.key,
    required this.label,
    this.count = 0,
    this.kind = 'course',
  });

  factory FeedChannel.fromJson(Map<String, dynamic> json) => FeedChannel(
    key: json['key'] as String? ?? '',
    label: json['label'] as String? ?? '',
    count: (json['count'] as num?)?.toInt() ?? 0,
    kind: json['kind'] as String? ?? 'course',
  );

  final String key;
  final String label;
  final int count;

  /// `all` أو `general` أو `course`.
  final String kind;
}

/// شخص اختار هذا المستخدم ألّا يرى ما يكتبه.
class BlockedUser {
  const BlockedUser({
    required this.user,
    required this.name,
    this.blockedOn = '',
    this.reason,
  });

  factory BlockedUser.fromJson(Map<String, dynamic> json) => BlockedUser(
    user: json['user'] as String? ?? '',
    name: json['name'] as String? ?? '',
    blockedOn: json['blocked_on'] as String? ?? '',
    reason: json['reason'] as String?,
  );

  final String user;
  final String name;
  final String blockedOn;
  final String? reason;
}

/// المبلغ كما هو، بكسوره إن وُجدت — لكشف الحساب.
///
/// `money` يقرّب إلى الشيكل، وهذا يكفي للبطاقات؛ أما كشف الحساب فرصيده
/// الجاري يجب أن يطابق الإيصالات حتى الأغورة.
String moneyExact(num? value) {
  final v = (value ?? 0).toDouble();
  final cents = (v.abs() * 100).round();
  final whole = cents ~/ 100;
  final frac = cents % 100;
  final digits = whole.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  if (frac != 0) buffer.write('.${frac.toString().padLeft(2, '0')}');
  return '${v < -0.004 ? '-' : ''}$buffer ₪';
}

/// موقف ابن واحد المالي — أو مجموع الأبناء حين يكون `student` فارغاً.
///
/// الأرقام من دفتر الأستاذ لحساب زبون الطالب: `balance` هو رصيده في
/// الدفاتر حرفياً، بما فيه الدفعات غير المخصّصة والمرتجعات والقيود.
class ChildFinance {
  ChildFinance({
    required this.student,
    required this.studentName,
    required this.billed,
    required this.discounts,
    required this.returns,
    required this.paid,
    required this.refunds,
    required this.advances,
    required this.balance,
    required this.overdue,
    required this.invoices,
    required this.paymentsCount,
    required this.creditNotesOpen,
    this.lastPayment,
  });

  factory ChildFinance.fromJson(Map<String, dynamic> json) {
    double d(String k, [String? alt]) =>
        ((json[k] ?? (alt == null ? null : json[alt])) as num?)?.toDouble() ??
        0;
    final last = json['last_payment'] as String?;
    return ChildFinance(
      student: json['student'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      billed: d('billed') + d('opening'),
      discounts: d('discounts'),
      returns: d('returns', 'credited'),
      paid: d('paid'),
      refunds: d('refunds'),
      advances: d('advances'),
      balance: d('balance', 'outstanding'),
      overdue: d('overdue'),
      invoices: (json['invoices'] as num?)?.toInt() ?? 0,
      paymentsCount: (json['payments_count'] as num?)?.toInt() ?? 0,
      creditNotesOpen: d('credit_notes_open'),
      lastPayment: (last == null || last.isEmpty) ? null : last,
    );
  }

  final String student;
  final String studentName;
  final double billed;
  final double discounts;
  final double returns;
  final double paid;
  final double refunds;
  final double advances;
  final double balance;
  final double overdue;
  final int invoices;
  final int paymentsCount;
  final double creditNotesOpen;
  final String? lastPayment;

  /// الاسم الذي تقرؤه الشاشات: المتبقّي على الحساب.
  double get outstanding => balance;

  /// نسبة ما سُدّد مما طُلب فعلاً (بعد المرتجعات)، بين ٠ و١.
  double get paidShare {
    final due = billed - returns;
    if (due <= 0.004) return balance <= 0.004 ? 1 : 0;
    return ((due - balance.clamp(0, due)) / due).clamp(0, 1).toDouble();
  }
}

/// صنف في فاتورة: الكمية والسعر والخصم والمبلغ.
class InvoiceLine {
  InvoiceLine.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String? ?? '',
      qty = (j['qty'] as num?)?.toDouble() ?? 0,
      uom = j['uom'] as String?,
      listRate = (j['list_rate'] as num?)?.toDouble() ?? 0,
      discountPercent = (j['discount_percent'] as num?)?.toDouble() ?? 0,
      discount = (j['discount'] as num?)?.toDouble() ?? 0,
      rate = (j['rate'] as num?)?.toDouble() ?? 0,
      amount = (j['amount'] as num?)?.toDouble() ?? 0,
      isDiscount = j['is_discount'] == true;

  final String name;
  final double qty;
  final String? uom;
  final double listRate;
  final double discountPercent;
  final double discount;
  final double rate;
  final double amount;

  /// سطر خصم مكتوب كصنف سالب («خصم إخوة»).
  final bool isDiscount;
}

/// قسط من أقساط فاتورة.
class Installment {
  Installment.fromJson(Map<String, dynamic> j)
    : number = (j['number'] as num?)?.toInt() ?? 1,
      of = (j['of'] as num?)?.toInt() ?? 1,
      dueDate = j['due_date'] as String? ?? '',
      amount = (j['amount'] as num?)?.toDouble() ?? 0,
      paid = (j['paid'] as num?)?.toDouble() ?? 0,
      outstanding = (j['outstanding'] as num?)?.toDouble() ?? 0,
      status = j['status'] as String? ?? 'due',
      invoice = j['invoice'] as String?,
      period = j['period'] as String?,
      description = j['description'] as String?;

  final int number;
  final int of;
  final String dueDate;
  final double amount;
  final double paid;
  final double outstanding;

  /// `paid` · `partly` · `due` · `overdue`
  final String status;
  final String? invoice;
  final String? period;
  final String? description;
}

/// فاتورة (أو مرتجع) بكل تفاصيلها.
class InvoiceDetail {
  InvoiceDetail.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String? ?? '',
      date = j['date'] as String? ?? '',
      dueDate = j['due_date'] as String? ?? '',
      isReturn = j['is_return'] == true,
      returnAgainst = j['return_against'] as String?,
      isOpening = j['is_opening'] == true,
      year = j['year'] as String?,
      term = j['term'] as String?,
      items = ((j['items'] as List?) ?? const [])
          .map((e) => InvoiceLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      gross = (j['gross'] as num?)?.toDouble() ?? 0,
      itemDiscount = (j['item_discount'] as num?)?.toDouble() ?? 0,
      invoiceDiscount = (j['invoice_discount'] as num?)?.toDouble() ?? 0,
      invoiceDiscountPercent =
          (j['invoice_discount_percent'] as num?)?.toDouble() ?? 0,
      taxes = ((j['taxes'] as List?) ?? const [])
          .map(
            (e) => (
              description: (e as Map)['description'] as String? ?? '',
              amount: (e['amount'] as num?)?.toDouble() ?? 0,
            ),
          )
          .toList(),
      rounding = (j['rounding'] as num?)?.toDouble() ?? 0,
      total = (j['total'] as num?)?.toDouble() ?? 0,
      outstanding = (j['outstanding'] as num?)?.toDouble() ?? 0,
      paidAtSale = (j['paid_at_sale'] as num?)?.toDouble() ?? 0,
      installments = ((j['installments'] as List?) ?? const [])
          .map((e) => Installment.fromJson(e as Map<String, dynamic>))
          .toList(),
      remarks = j['remarks'] as String? ?? '';

  final String name;
  final String date;
  final String dueDate;
  final bool isReturn;
  final String? returnAgainst;
  final bool isOpening;
  final String? year;
  final String? term;
  final List<InvoiceLine> items;
  final double gross;
  final double itemDiscount;
  final double invoiceDiscount;
  final double invoiceDiscountPercent;
  final List<({String description, double amount})> taxes;
  final double rounding;
  final double total;
  final double outstanding;
  final double paidAtSale;
  final List<Installment> installments;
  final String remarks;

  double get totalDiscount => itemDiscount + invoiceDiscount;
}

/// ما خُصّص من دفعة لفاتورة.
class Allocation {
  Allocation.fromJson(Map<String, dynamic> j)
    : invoice = j['invoice'] as String? ?? '',
      amount = (j['amount'] as num?)?.toDouble() ?? 0,
      period = j['period'] as String? ?? '';

  final String invoice;
  final double amount;
  final String period;
}

/// دفعة: كيف ومتى وبأي مرجع، وأين ذهب كل شيكل منها.
class PaymentDetail {
  PaymentDetail.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String? ?? '',
      date = j['date'] as String? ?? '',
      type = j['type'] as String? ?? 'Receive',
      mode = j['mode'] as String?,
      referenceNo = j['reference_no'] as String?,
      referenceDate = j['reference_date'] as String? ?? '',
      amount = (j['amount'] as num?)?.toDouble() ?? 0,
      unallocated = (j['unallocated'] as num?)?.toDouble() ?? 0,
      atSale = j['at_sale'] == true,
      allocations = ((j['allocations'] as List?) ?? const [])
          .map((e) => Allocation.fromJson(e as Map<String, dynamic>))
          .toList();

  final String name;
  final String date;
  final String type;
  final String? mode;
  final String? referenceNo;
  final String referenceDate;
  final double amount;

  /// ما بقي من الدفعة رصيداً دائناً لم يُخصَّص لفاتورة بعد.
  final double unallocated;

  /// دُفعت عند الشراء (فاتورة نقطة بيع).
  final bool atSale;
  final List<Allocation> allocations;
}

/// سطر في كشف الحساب.
class LedgerRow {
  LedgerRow({
    required this.date,
    required this.kind,
    required this.reference,
    required this.description,
    required this.period,
    required this.dueDate,
    required this.debit,
    required this.credit,
    required this.balance,
    this.invoice,
    this.payment,
    this.journalRemark,
  });

  factory LedgerRow.fromJson(Map<String, dynamic> json) {
    final inv = json['invoice'];
    final pay = json['payment'];
    final je = json['journal'];
    return LedgerRow(
      date: json['date'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      description: json['description'] as String? ?? '',
      period: json['period'] as String? ?? '',
      dueDate: json['due_date'] as String? ?? '',
      debit: (json['debit'] as num?)?.toDouble() ?? 0,
      credit: (json['credit'] as num?)?.toDouble() ?? 0,
      balance: (json['balance'] as num?)?.toDouble() ?? 0,
      invoice: inv is Map<String, dynamic> ? InvoiceDetail.fromJson(inv) : null,
      payment: pay is Map<String, dynamic> ? PaymentDetail.fromJson(pay) : null,
      journalRemark: je is Map ? je['remark'] as String? : null,
    );
  }

  final String date;

  /// `invoice` · `opening` · `return` · `payment` · `refund` · `journal` · `other`
  final String kind;
  final String reference;
  final String description;
  final String period;
  final String dueDate;
  final double debit;
  final double credit;
  final double balance;
  final InvoiceDetail? invoice;
  final PaymentDetail? payment;
  final String? journalRemark;
}

/// موقف فصل دراسي: ما طُلب وما خُصم وما رُدّ وما دُفع وما بقي.
class PeriodFinance {
  PeriodFinance.fromJson(Map<String, dynamic> j)
    : key = j['key'] as String? ?? '',
      label = j['label'] as String? ?? '',
      billed = (j['billed'] as num?)?.toDouble() ?? 0,
      discounts = (j['discounts'] as num?)?.toDouble() ?? 0,
      returns = (j['returns'] as num?)?.toDouble() ?? 0,
      paid = (j['paid'] as num?)?.toDouble() ?? 0,
      adjustments = (j['adjustments'] as num?)?.toDouble() ?? 0,
      outstanding = (j['outstanding'] as num?)?.toDouble() ?? 0,
      overdue = (j['overdue'] as num?)?.toDouble() ?? 0,
      invoices = ((j['invoices'] as List?) ?? const []).cast<String>();

  final String key;
  final String label;
  final double billed;
  final double discounts;
  final double returns;
  final double paid;
  final double adjustments;
  final double outstanding;
  final double overdue;
  final List<String> invoices;
}

/// فاتورة باسم الطالب لكنها على حساب زبون آخر — للعلم، خارج هذا الرصيد.
class ElsewhereInvoice {
  ElsewhereInvoice.fromJson(Map<String, dynamic> j)
    : invoice = j['invoice'] as String? ?? '',
      customer = j['customer'] as String? ?? '',
      date = j['date'] as String? ?? '',
      total = (j['total'] as num?)?.toDouble() ?? 0,
      outstanding = (j['outstanding'] as num?)?.toDouble() ?? 0;

  final String invoice;
  final String customer;
  final String date;
  final double total;
  final double outstanding;
}

/// كشف حساب العائلة: موقف كل ابن، ومجموعهم، وتفصيل الابن المختار كاملاً.
class FamilyStatement {
  FamilyStatement({
    required this.children,
    required this.overall,
    required this.ledger,
    required this.closingBalance,
    this.summary,
    this.periods = const [],
    this.installments = const [],
    this.payments = const [],
    this.elsewhere = const [],
    this.notice,
    this.student,
    this.studentName,
  });

  factory FamilyStatement.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        ((json[k] as List?) ?? const [])
            .map((e) => f(e as Map<String, dynamic>))
            .toList();
    final summary = json['summary'];
    return FamilyStatement(
      children: list('children', ChildFinance.fromJson),
      overall: ChildFinance.fromJson(
        (json['overall'] as Map<String, dynamic>?) ?? const {},
      ),
      ledger: list('ledger', LedgerRow.fromJson),
      closingBalance: (json['closing_balance'] as num?)?.toDouble() ?? 0,
      summary: summary is Map<String, dynamic>
          ? ChildFinance.fromJson({
              ...summary,
              'student': json['student'],
              'student_name': json['student_name'],
            })
          : null,
      periods: list('periods', PeriodFinance.fromJson),
      installments: list('installments', Installment.fromJson),
      payments: list('payments', PaymentDetail.fromJson),
      elsewhere: list('elsewhere', ElsewhereInvoice.fromJson),
      notice: json['notice'] as String?,
      student: json['student'] as String?,
      studentName: json['student_name'] as String?,
    );
  }

  final List<ChildFinance> children;
  final ChildFinance overall;
  final List<LedgerRow> ledger;
  final double closingBalance;

  /// أرقام الابن المختار (من الخادم نفسه، لا مجموعاً في الهاتف).
  final ChildFinance? summary;
  final List<PeriodFinance> periods;
  final List<Installment> installments;
  final List<PaymentDetail> payments;
  final List<ElsewhereInvoice> elsewhere;
  final String? notice;
  final String? student;
  final String? studentName;
}
