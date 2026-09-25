import '../models/models.dart';
import 'client.dart';

/// Typed wrappers over the `match_schools.api` endpoints the mobile app uses.
///
/// Method names below map one-to-one onto the backend's whitelisted functions;
/// anything not listed here has no endpoint yet and is handled in the UI as a
/// "next phase" action rather than being faked.
class Api {
  Api(this.client);

  final ApiClient client;

  // ---------------------------------------------------------------- auth

  /// آخر ما أعاده الخادم عن الجلسة — `login` أو `me` — كما هو، ليُحفظ
  /// على الجهاز فيفتح التطبيق على حساب صاحبه حتى دون اتصال.
  Map<String, dynamic>? lastSessionJson;

  Future<Session> login(String email, String password) async {
    final data = await client.post<Map<String, dynamic>>('auth.login', {
      'email': email,
      'password': password,
    });
    lastSessionJson = data;
    return Session.fromJson(data);
  }

  Future<Session> me() async {
    final data = await client.get<Map<String, dynamic>>('auth.me');
    lastSessionJson = data;
    return Session.fromJson(data);
  }

  Future<void> logout() async {
    try {
      await client.post<dynamic>('auth.logout');
    } finally {
      // Even if the round trip fails the local session must go, otherwise the
      // app would keep showing a signed-in shell it cannot refresh.
      await client.clearSession();
    }
  }

  // ----------------------------------------------------------- dashboard

  /// Role-aware home payload. The backend picks the shape from the caller's
  /// persona, so the same call serves all five roles.
  Future<Map<String, dynamic>> summary() =>
      client.get<Map<String, dynamic>>('dashboard.summary');

  /// Everything about one child — what a guardian's home screen is built from.
  Future<Map<String, dynamic>> childOverview(String student) =>
      client.get<Map<String, dynamic>>('dashboard.child_overview', {
        'student': student,
      });

  // ------------------------------------------------------------ schedule

  /// The whole school week as `{day: [slots]}`, already scoped to the caller's
  /// persona — a teacher gets their lessons, a student their class's.
  ///
  /// `week_start` is normalised to the Sunday of that week by the backend.
  /// Pass `student` to look at one child of a guardian.
  Future<Map<String, List<ScheduleSlot>>> weekTimetable({
    String? weekStart,
    String? student,
    String? studentGroup,
  }) async {
    final data = await client.get<Map<String, dynamic>>('academics.timetable', {
      'week_start': ?weekStart,
      'student': ?student,
      'student_group': ?studentGroup,
    });
    final days = data['days'] as Map<String, dynamic>? ?? const {};
    return days.map(
      (day, slots) => MapEntry(
        day,
        (slots as List?)
                ?.map((e) => ScheduleSlot.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <ScheduleSlot>[],
      ),
    );
  }

  // ---------------------------------------------------------- attendance

  Future<List<GroupRef>> myGroups() async {
    final data = await client.get<dynamic>('attendance.my_groups');
    if (data is List) {
      return data
          .map((e) => GroupRef.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return const [];
  }

  /// تصحيح حضور طالب واحد.
  ///
  /// ⚠ سجل الحضور معتمد (submitted)، فتغييره يعني إلغاءه وإنشاء بديل.
  /// إرسال الشعبة كاملة عبر [markAttendance] لتصحيح طالب واحد كان يُلغي
  /// ويعيد إنشاء **كل** سجلات الصف. استعمل هذه للتصحيح، وتلك للرصد الأول.
  Future<void> markOne({
    required String student,
    required String studentGroup,
    required String date,
    required String status,
  }) => client.post<dynamic>('attendance.mark_one', {
    'student': student,
    'student_group': studentGroup,
    'date': date,
    'status': status,
  });

  Future<AttendanceSheet> groupSheet(
    String studentGroup, {
    String? date,
  }) async {
    final data = await client.get<Map<String, dynamic>>(
      'attendance.get_group_sheet',
      {'student_group': studentGroup, 'date': ?date},
    );
    return AttendanceSheet.fromJson(data);
  }

  /// Save the register. `entries` is `[{student, status}, ...]`.
  Future<void> markAttendance({
    required String studentGroup,
    required String date,
    required List<Map<String, String>> entries,
  }) => client.post<dynamic>('attendance.mark_attendance', {
    'student_group': studentGroup,
    'date': date,
    'entries': entries,
  });

  /// The family-facing attendance view: totals plus a day-by-day log.
  Future<Map<String, dynamic>> attendanceReport({String? student}) =>
      client.get<Map<String, dynamic>>('attendance.attendance_report', {
        'student': ?student,
      });

  // -------------------------------------------------------------- grades

  Future<Map<String, dynamic>> termGrades({String? student}) =>
      client.get<Map<String, dynamic>>('gradebook.term_grades', {
        'student': ?student,
      });

  Future<Map<String, dynamic>> academicRecord({String? student}) =>
      client.get<Map<String, dynamic>>('gradebook.academic_record', {
        'student': ?student,
      });

  /// Where a student stands against their section — the "الترتيب 4 من 28" line.
  Future<Map<String, dynamic>> classStanding({String? student}) =>
      client.get<Map<String, dynamic>>('gradebook.class_standing', {
        'student': ?student,
      });

  // --------------------------------------------------------- assignments

  Future<List<AssignmentRow>> listAssignments({
    String? student,
    String? studentGroup,
    String? status,
  }) async {
    final data = await client.get<dynamic>('assignments.list_assignments', {
      'student': ?student,
      'student_group': ?studentGroup,
      'status': ?status,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => AssignmentRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// يسجّل أن الطالب — أو وليّ أمره — فتح الواجب.
  ///
  /// ⚠ نادِها عند فتح صفحة الواجب. الخادم يميّز الطالب من وليّ الأمر بالدور،
  /// ويحفظ أول فتح فقط. عليها يقوم تمييز المعلّم بين «لم يطّلع» و«اطّلع ولم
  /// يُسلّم»، وهما محادثتان مختلفتان مع الأهل — فلا تتجاهلها.
  Future<void> recordAssignmentView(String assignment, {String? student}) =>
      client.post<dynamic>('assignments.record_view', {
        'assignment': assignment,
        'student': ?student,
      });

  /// استفسارات هذا الواجب: أسئلة الطالب وما جعله المعلّم عاماً.
  Future<({List<AssignmentQuestion> questions, int unanswered})>
  assignmentQuestions(String assignment) async {
    final d = await client.get<Map<String, dynamic>>('assignments.questions', {
      'assignment': assignment,
    });
    return (
      questions: ((d['questions'] as List?) ?? const [])
          .map((e) => AssignmentQuestion.fromJson(e as Map<String, dynamic>))
          .toList(),
      unanswered: (d['unanswered'] as num?)?.toInt() ?? 0,
    );
  }

  /// يرفض الخادم سؤالاً ثانياً ما دام الأول بلا ردّ، برسالة عربية تُعرض كما هي.
  Future<void> askAssignmentQuestion(
    String assignment,
    String body, {
    String? student,
  }) => client.post<dynamic>('assignments.ask_question', {
    'assignment': assignment,
    'body': body,
    'student': ?student,
  });

  /// حلّ الواجب. غير المنشور يصل فارغاً مهما طُلب — لا تحاول الالتفاف.
  Future<AssignmentSolution> assignmentSolution(String assignment) async {
    final d = await client.get<Map<String, dynamic>>('assignments.solution', {
      'assignment': assignment,
    });
    return AssignmentSolution.fromJson(d);
  }

  /// تسليم الطالب لواجب واحد، مع تفاصيل الواجب ومرفقاته.
  Future<Map<String, dynamic>> getSubmission(
    String assignment, {
    String? student,
  }) => client.get<Map<String, dynamic>>('assignments.get_submission', {
    'assignment': assignment,
    'student': ?student,
  });

  // ---------------------------------------------------------- التقييمات

  /// تقييمات الطالب بالنماذج. للأسرة يُرجع الخادم المنشور فقط.
  Future<List<StudentEvaluation>> studentEvaluations({
    String? student,
    String? formType,
  }) async {
    final d = await client.get<Map<String, dynamic>>(
      'evaluations.student_evaluations',
      {'student': ?student, 'form_type': ?formType},
    );
    return ((d['entries'] as List?) ?? const [])
        .map((e) => StudentEvaluation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // --------------------------------------------------------- دفتر الحصص

  Future<List<ClassLogEntry>> classLogs({
    String? studentGroup,
    String? course,
    String? fromDate,
    String? toDate,
    int limit = 40,
  }) async {
    final d = await client.get<Map<String, dynamic>>('class_log.list_logs', {
      'student_group': ?studentGroup,
      'course': ?course,
      'from_date': ?fromDate,
      'to_date': ?toDate,
      'limit': limit,
    });
    return ((d['logs'] as List?) ?? const [])
        .map((e) => ClassLogEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ClassLogEntry> classLog(String log) async => ClassLogEntry.fromJson(
    await client.get<Map<String, dynamic>>('class_log.get_log', {'log': log}),
  );

  // ----------------------------------------------------------- المواعيد

  Future<List<StaffMember>> appointmentStaff({String? search}) async {
    final d = await client.get<Map<String, dynamic>>(
      'appointments.staff_directory',
      {'search': ?search},
    );
    return ((d['staff'] as List?) ?? const [])
        .map((e) => StaffMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// التوفّر يُحسب لحظياً — لا تخزّنه، فهو يتغيّر بين اللحظة والأخرى.
  Future<({List<AvailabilityDay> days, bool hasHours, String staffName})>
  availability(String staff, {String? fromDate, int days = 14}) async {
    final d = await client.get<Map<String, dynamic>>(
      'appointments.availability',
      {'staff': staff, 'from_date': ?fromDate, 'days': days},
    );
    return (
      days: ((d['days'] as List?) ?? const [])
          .map((e) => AvailabilityDay.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasHours: d['has_hours'] == true,
      staffName: (d['staff_name'] ?? '') as String,
    );
  }

  Future<void> bookAppointment(Map<String, dynamic> payload) =>
      client.post<dynamic>('appointments.book', {'payload': payload});

  Future<({List<Appointment> appointments, Map<String, dynamic> counts})>
  listAppointments({
    String scope = 'all',
    String? status,
    bool? upcoming,
  }) async {
    final d = await client
        .get<Map<String, dynamic>>('appointments.list_appointments', {
          'scope': scope,
          'status': ?status,
          if (upcoming != null) 'upcoming': upcoming ? 1 : 0,
        });
    return (
      appointments: ((d['appointments'] as List?) ?? const [])
          .map((e) => Appointment.fromJson(e as Map<String, dynamic>))
          .toList(),
      counts: d['counts'] as Map<String, dynamic>? ?? const {},
    );
  }

  Future<void> setAppointmentStatus(
    String appointment,
    String status, {
    String? reason,
  }) => client.post<dynamic>('appointments.set_status', {
    'appointment': appointment,
    'status': status,
    'reason': ?reason,
  });

  /// أبناء ولي الأمر، لاختيار «بخصوص الطالب» عند الحجز.
  Future<List<Map<String, dynamic>>> appointmentStudents() async {
    final d = await client.get<Map<String, dynamic>>(
      'appointments.my_students',
    );
    return ((d['students'] as List?) ?? const []).cast<Map<String, dynamic>>();
  }

  // ----------------------------------------------------------- المقارنة

  /// المواد تأتي **مرتّبة من الأضعف** — ترتيبها هو الرسالة، فلا تُعِد ترتيبها.
  Future<
    ({
      List<SubjectComparison> subjects,
      Map<String, dynamic> overall,
      String? academicYear,
      String? academicTerm,
      int minSample,
    })
  >
  overallComparison({String? student, String? academicTerm}) async {
    final d = await client.get<Map<String, dynamic>>(
      'comparison.overall_comparison',
      {'student': ?student, 'academic_term': ?academicTerm},
    );
    return (
      subjects: ((d['subjects'] as List?) ?? const [])
          .map((e) => SubjectComparison.fromJson(e as Map<String, dynamic>))
          .toList(),
      overall: d['overall'] as Map<String, dynamic>? ?? const {},
      academicYear: d['academic_year'] as String?,
      academicTerm: d['academic_term'] as String?,
      minSample: (d['min_sample'] as num?)?.toInt() ?? 3,
    );
  }

  Future<Map<String, dynamic>> subjectComparison(
    String course, {
    String? student,
    String? academicTerm,
  }) => client.get<Map<String, dynamic>>('comparison.subject_comparison', {
    'course': course,
    'student': ?student,
    'academic_term': ?academicTerm,
  });

  // ------------------------------------------------------- ملفات الشعبة

  /// الباب الوحيد للأسرة إلى مساحة ملفات المعلّم: المنشور لشعبتها فقط.
  /// ملفات الشعبة. الطالب وولي الأمر يتركان `studentGroup` فارغاً فيستنتجه
  /// الخادم من الجلسة — وحدهما الموظفون يحدّدون شعبةً بعينها.
  Future<List<Map<String, dynamic>>> classFiles([String? studentGroup]) async {
    final d = await client.get<dynamic>('drive.class_files', {
      'student_group': ?studentGroup,
    });
    final items = d is Map ? (d['files'] ?? d['items']) as List? : d as List?;
    return items?.cast<Map<String, dynamic>>() ?? const [];
  }

  // ---------------------------------------------------------------------

  Future<void> submitAssignment({
    required String assignment,
    String? content,
    List<String>? files,
  }) => client.post<dynamic>('assignments.submit_assignment', {
    'assignment': assignment,
    'content': ?content,
    'files': ?files,
  });

  /// Upload one attachment, returning the stored file URL to pass to
  /// [submitAssignment].
  Future<String> uploadFile(String path) async {
    final data = await client.upload<dynamic>('assignments.upload_file', path);
    if (data is Map) return (data['file_url'] ?? data['url']) as String? ?? '';
    return data as String? ?? '';
  }

  // ---------------------------------------------------------------- fees

  Future<Map<String, dynamic>> listFees({String? student, String? status}) =>
      client.get<Map<String, dynamic>>('fees.list_fees', {
        'student': ?student,
        'status': ?status,
      });

  // ------------------------------------------------------------ messages

  /// The signed-in user's conversations.
  ///
  /// `communication.inbox` is the one messaging endpoint open to all five
  /// personas — `messaging.student_conversations` is back-office only and
  /// answers 403 for a teacher or a family.
  Future<List<MessageRow>> conversations({String? student}) async {
    final data = await client.get<dynamic>('communication.inbox', {
      'student': ?student,
    });
    final items = data is Map
        ? (data['items'] ?? data['rows']) as List?
        : data as List?;
    return items
            ?.map((e) => MessageRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  Future<Map<String, dynamic>> conversation(String thread) => client
      .get<Map<String, dynamic>>('communication.thread', {'thread': thread});

  /// Announcements the school has published to this persona.
  Future<List<AnnouncementRow>> announcements({int limit = 25}) async {
    final data = await client.get<dynamic>('communication.list_announcements', {
      'limit': limit,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => AnnouncementRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// People this user may message, for the compose picker.
  Future<List<ContactRef>> contacts() async {
    final data = await client.get<dynamic>('communication.contacts');
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => ContactRef.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// Send one message. The backend takes a single `recipient` user id — a
  /// broadcast is several calls, not a list.
  Future<void> sendMessage({
    required String recipient,
    required String body,
    String? thread,
    String? subject,
    String? aboutStudent,
  }) => client.post<dynamic>('communication.send_message', {
    'recipient': recipient,
    'body': body,
    'thread': ?thread,
    'subject': ?subject,
    'about_student': ?aboutStudent,
  });

  // -------------------------------------------------------------- alerts

  /// Alerts addressed to the signed-in user (a family's own warnings).
  Future<List<AlertRow>> myAlerts() async {
    final data = await client.get<dynamic>('alerts.my_alerts');
    // الرد الحقيقي {alerts, count}؛ `items` شكل أقدم.
    final items = data is Map
        ? (data['alerts'] ?? data['items']) as List?
        : data as List?;
    return items
            ?.map((e) => AlertRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// School-wide alert register — the staff view.
  Future<List<AlertRow>> listAlerts({String? student, String? status}) async {
    final data = await client.get<dynamic>('alerts.list_alerts', {
      'student': ?student,
      'status': ?status,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => AlertRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  Future<void> acknowledgeAlert(String alert) =>
      client.post<dynamic>('alerts.acknowledge_alert', {'alert': alert});

  // ----------------------------------------------------------- wellbeing

  /// Behaviour notes. Staff see the register; a family sees only their own,
  /// which the backend scopes for them.
  /// الملاحظات السلوكية مع ملخّص النقاط.
  ///
  /// `list_behaviour` يعيد `summary` جاهزاً ضمن الرد، فلا داعي لنداء
  /// `behaviour_summary` المنفصل — وهو يفشل على الخادم حالياً.
  Future<BehaviourPage> listBehaviour({
    String? student,
    String? type,
    int page = 1,
    int pageSize = 25,
  }) async {
    final filters = <String, dynamic>{'student': ?student, 'type': ?type};
    final data = await client.get<Map<String, dynamic>>(
      'wellbeing.list_behaviour',
      {
        if (filters.isNotEmpty) 'filters': filters,
        'page': page,
        'page_size': pageSize,
      },
    );
    return BehaviourPage.fromJson(data);
  }

  /// Record or update a behaviour note. Staff only.
  Future<void> saveBehaviour(Map<String, dynamic> payload) =>
      client.post<dynamic>('wellbeing.save_behaviour', {'payload': payload});

  /// The health register — staff only.
  Future<List<HealthRecord>> listHealthRecords({
    String? search,
    int page = 1,
    int pageSize = 20,
  }) async {
    final data = await client.get<dynamic>('wellbeing.list_health_records', {
      'search': ?search,
      'page': page,
      'page_size': pageSize,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => HealthRecord.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// One student's health file, including clinic visits. Families may read
  /// their own child's.
  Future<Map<String, dynamic>> healthRecord(String student) =>
      client.get<Map<String, dynamic>>('wellbeing.get_health_record', {
        'student': student,
      });

  // ---------------------------------------------------------- activities

  /// الأنشطة والرحلات المتاحة لهذا المستخدم.
  Future<List<ActivityRow>> listActivities({
    String? activityType,
    String? status,
    String? search,
    int page = 1,
    int pageSize = 25,
  }) async {
    final data = await client.get<dynamic>('activities.list_activities', {
      'activity_type': ?activityType,
      'status': ?status,
      'search': ?search,
      'page': page,
      'page_size': pageSize,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => ActivityRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// تسجيل طالب في نشاط. الطالب يسجّل نفسه، وولي الأمر يمرّر `student`.
  Future<void> registerActivity(String activity, {String? student}) =>
      client.post<dynamic>('activities.register', {
        'activity': activity,
        'student': ?student,
      });

  /// إلغاء التسجيل. `enrolment` هو معرّف التسجيل لا النشاط.
  Future<void> withdrawActivity(String enrolment) =>
      client.post<dynamic>('activities.withdraw', {'enrolment': enrolment});

  /// موافقة ولي الأمر على مشاركة ابنه.
  Future<void> giveConsent(
    String enrolment, {
    bool granted = true,
    String? notes,
  }) => client.post<dynamic>('activities.give_consent', {
    'enrolment': enrolment,
    'granted': granted ? 1 : 0,
    'notes': ?notes,
  });

  /// المشاركون في نشاط — للكادر.
  /// قوائم نموذج النشاط: الأنواع، والشعب والصفوف المتاحة لهذا المستخدم،
  /// ولمن يحقّ له فتح النشاط.
  Future<Map<String, dynamic>> activityFormOptions() =>
      client.get<Map<String, dynamic>>('activities.form_options');

  /// إنشاء نشاط أو تعديله.
  Future<Map<String, dynamic>> saveActivity(Map<String, dynamic> payload) =>
      client.post<Map<String, dynamic>>('activities.save_activity', {
        'payload': payload,
      });

  Future<Map<String, dynamic>> activityParticipants(String activity) =>
      client.get<Map<String, dynamic>>('activities.participants', {
        'activity': activity,
      });

  // ------------------------------------------------------------ resources

  /// مصادر المواد، مجمّعة حسب المادة كما يرجعها الباك اند.
  Future<Map<String, dynamic>> listResources({
    String? course,
    String? resourceType,
    String? search,
    String? student,
  }) => client.get<Map<String, dynamic>>('resources_hub.list_resources', {
    'course': ?course,
    'resource_type': ?resourceType,
    'search': ?search,
    'student': ?student,
  });

  /// يسجّل فتح المصدر ويعيد رابطه.
  Future<Map<String, dynamic>> openResource(String resource) =>
      client.post<Map<String, dynamic>>('resources_hub.open_resource', {
        'resource': resource,
      });

  // -------------------------------------------------------------- surveys

  Future<List<SurveyRow>> listSurveys({String? status}) async {
    final data = await client.get<dynamic>('surveys.list_surveys', {
      'status': ?status,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => SurveyRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// الاستبيانات الإلزامية التي لم يجب عليها بعد.
  Future<List<SurveyRow>> pendingSurveys() async {
    final data = await client.get<dynamic>('surveys.pending_required');
    // الرد الحقيقي {surveys, count}.
    final items = data is Map
        ? (data['surveys'] ?? data['items']) as List?
        : data as List?;
    return items
            ?.map((e) => SurveyRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  Future<Map<String, dynamic>> getSurvey(String survey) => client
      .get<Map<String, dynamic>>('surveys.get_survey', {'survey': survey});

  /// `answers` خريطة من معرّف السؤال إلى الإجابة.
  /// إرسال إجابات استبيان.
  ///
  /// الخادم ينتظر قائمة `[{idx, answer}]` وهي الصيغة التي يرسلها الويب.
  /// كان التطبيق يرسل خريطة `{idx: answer}` فيردّ الخادم 417 ويسقط الإرسال
  /// كلّه — أي أن الاستبيانات لم تكن تُرسَل من الهاتف إطلاقاً.
  Future<void> submitSurvey(String survey, Map<String, dynamic> answers) =>
      client.post<dynamic>('surveys.submit_response', {
        'survey': survey,
        'answers': [
          for (final e in answers.entries)
            {'idx': int.tryParse(e.key) ?? e.key, 'answer': '${e.value ?? ''}'},
        ],
      });

  // --------------------------------------------------------- certificates

  /// الوثائق التي يمكن إصدارها لهذا الطالب.
  Future<Map<String, dynamic>> availableDocuments({String? student}) =>
      client.get<Map<String, dynamic>>('certificates.available_documents', {
        'student': ?student,
      });

  // -------------------------------------------------------------- الطلاب

  /// سجل الطلاب. الكادر يرى المدرسة كاملة، والعائلة أبناءها فقط —
  /// الباك اند هو من يحصر النطاق.
  Future<({List<StudentRow> items, int total})> listStudents({
    String? search,
    String? program,
    String? batch,
    String? paymentStatus,
    String? enrolmentStatus,
    int page = 1,
    int pageSize = 25,
  }) async {
    final data = await client
        .get<Map<String, dynamic>>('students.list_students', {
          'search': ?search,
          'program': ?program,
          'batch': ?batch,
          'payment_status': ?paymentStatus,
          'enrolment_status': ?enrolmentStatus,
          'page': page,
          'page_size': pageSize,
        });
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => StudentRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// الملف الكامل لطالب واحد.
  Future<Map<String, dynamic>> getStudent(String student) => client
      .get<Map<String, dynamic>>('students.get_student', {'student': student});

  /// القيم التي يمكن الترشيح بها، محسوبة من السجلات الموجودة.
  Future<Map<String, dynamic>> studentFilterOptions() =>
      client.get<Map<String, dynamic>>('students.filter_options');

  Future<({List<GuardianRow> items, int total})> listGuardians({
    String? search,
    int page = 1,
    int pageSize = 25,
  }) async {
    final data = await client.get<Map<String, dynamic>>(
      'students.list_guardians',
      {'search': ?search, 'page': page, 'page_size': pageSize},
    );
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => GuardianRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  // ------------------------------------------------------------ الأكاديمي

  Future<List<ClassRow>> listClasses({
    String? program,
    String? academicYear,
    String? search,
  }) async {
    final data = await client.get<dynamic>('academics.list_classes', {
      'program': ?program,
      'academic_year': ?academicYear,
      'search': ?search,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => ClassRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// روستر شعبة واحدة.
  ///
  /// الخادم يردّ قائمة مجرّدة، لا غلافاً فيه `students` — وقد أعاد الشكلَ
  /// السابق صفحةً فارغة دائماً.
  Future<List<RosterStudent>> classStudents(String studentGroup) async {
    final data = await client.get<dynamic>('academics.class_students', {
      'student_group': studentGroup,
    });
    final items = data is Map
        ? (data['students'] ?? data['items']) as List?
        : data as List?;
    return items
            ?.map((e) => RosterStudent.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  Future<List<TeacherRow>> listTeachers({
    String? search,
    String? department,
  }) async {
    final data = await client.get<dynamic>('academics.list_teachers', {
      'search': ?search,
      'department': ?department,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => TeacherRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  Future<List<SubjectRow>> listSubjects({
    String? search,
    String? department,
  }) async {
    final data = await client.get<dynamic>('academics.list_subjects', {
      'search': ?search,
      'department': ?department,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => SubjectRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// جدول الامتحانات — خطط التقييم تلعب دور جدول الامتحانات.
  ///
  /// `{exams: [...], upcoming: n, past: n, types: [...]}`؛ كل امتحان يحمل
  /// `upcoming` و`days_away` ولون نوعه. [student] يحصر وليّ الأمر في ابنٍ واحد.
  Future<Map<String, dynamic>> examSchedule({String? student}) =>
      client.get<Map<String, dynamic>>('exams.schedule', {'student': ?student});

  // ------------------------------------------------------- طلبات الالتحاق

  Future<({List<ApplicantRow> items, int total, Map<String, dynamic> counts})>
  listApplicants({String? status, String? search, int page = 1}) async {
    final data = await client.get<Map<String, dynamic>>(
      'admissions.list_applicants',
      {'status': ?status, 'search': ?search, 'page': page},
    );
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => ApplicantRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
      counts: data['counts'] as Map<String, dynamic>? ?? const {},
    );
  }

  Future<Map<String, dynamic>> getApplicant(String applicant) =>
      client.get<Map<String, dynamic>>('admissions.get_applicant', {
        'applicant': applicant,
      });

  /// نقل الطلب إلى حالة أخرى في مسار القبول.
  ///
  /// الباك اند يرفض القفزات غير المسموحة، والانتقال إلى «مُسجَّل» يتم عبر
  /// [admitApplicant] لأنه ينشئ الطالب وحساباته.
  Future<void> transitionApplicant(
    String applicant,
    String toStatus, {
    String? reason,
  }) => client.post<dynamic>('admissions.transition', {
    'applicant': applicant,
    'to_status': toStatus,
    'reason': ?reason,
  });

  /// تسجيل طلب مقبول: ينشئ سجل الطالب وحسابات الدخول.
  ///
  /// يعيد كلمات المرور — وهي اللحظة الوحيدة التي تكون فيها مقروءة.
  Future<Map<String, dynamic>> admitApplicant(String applicant) => client
      .post<Map<String, dynamic>>('admissions.admit', {'applicant': applicant});

  // -------------------------------------------------------- التسجيل الدراسي

  Future<({List<EnrollmentRow> items, int total})> listEnrollments({
    String? student,
    String? program,
    int page = 1,
    int pageSize = 25,
  }) async {
    final data = await client.get<Map<String, dynamic>>(
      'enrollment.list_enrollments',
      {
        'student': ?student,
        'program': ?program,
        'page': page,
        'page_size': pageSize,
      },
    );
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => EnrollmentRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Map<String, dynamic>> enrollmentDetail(String enrollment) =>
      client.get<Map<String, dynamic>>('enrollment.enrollment_detail', {
        'enrollment': enrollment,
      });

  // -------------------------------------------------------------- المكتبة

  /// كتب المكتبة المتاحة.
  Future<({List<BookRow> items, int total})> listBooks({
    String? search,
    String? category,
    int page = 1,
    int pageSize = 25,
  }) async {
    final data = await client.get<Map<String, dynamic>>(
      'resources.list_books',
      {
        'search': ?search,
        'category': ?category,
        'page': page,
        'page_size': pageSize,
      },
    );
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => BookRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// الاستعارات. العائلة ترى استعاراتها فقط — الباك اند يحصر النطاق.
  Future<({List<LoanRow> items, int total, Map<String, dynamic> summary})>
  listLoans({String? student, String? status, int page = 1}) async {
    final data = await client.get<Map<String, dynamic>>(
      'resources.list_loans',
      {'student': ?student, 'status': ?status, 'page': page},
    );
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => LoanRow.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
      summary: data['summary'] as Map<String, dynamic>? ?? const {},
    );
  }

  // ------------------------------------------------------- النقل المدرسي

  Future<List<RouteRow>> listRoutes() async {
    final data = await client.get<dynamic>('resources.list_routes');
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => RouteRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// اشتراك الطالب في خط النقل.
  Future<({List<TransportAssignment> items, int total})> transportAssignments({
    String? student,
    int page = 1,
  }) async {
    final data = await client.get<Map<String, dynamic>>(
      'resources.list_transport_assignments',
      {'student': ?student, 'page': page},
    );
    return (
      items: ((data['items'] as List?) ?? const [])
          .map((e) => TransportAssignment.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  // ------------------------------------------------------- التقويم الدراسي

  /// عطل العام الدراسي.
  Future<Map<String, dynamic>> holidays({String? academicYear}) =>
      client.get<Map<String, dynamic>>('academic_context.holidays', {
        'academic_year': ?academicYear,
      });

  /// العطل القادمة خلال المدة المحدّدة، مع معرفة إن كان اليوم عطلة.
  Future<Map<String, dynamic>> upcomingHolidays({int days = 60}) =>
      client.get<Map<String, dynamic>>('academic_context.upcoming_holidays', {
        'days': days,
      });

  // ---------------------------------------------------------- أمان الحساب

  /// حالة الجلسة الحالية ومدّة بقائها.
  Future<Map<String, dynamic>> sessionStatus() =>
      client.get<Map<String, dynamic>>('security.session_status');

  /// سجل عمليات الدخول ومحاولات الفشل.
  Future<Map<String, dynamic>> signInHistory() =>
      client.get<Map<String, dynamic>>('security.sign_in_history');

  /// الأجهزة التي فُتحت منها جلسات.
  Future<Map<String, dynamic>> activeSessions() =>
      client.get<Map<String, dynamic>>('security.active_sessions');

  /// إنهاء كل الجلسات الأخرى — يُستخدم عند الشك في وصول غير مصرّح.
  Future<void> revokeOtherSessions() =>
      client.post<dynamic>('security.revoke_other_sessions');

  // ------------------------------------------------------- كلمة المرور

  /// تغيير كلمة المرور للمستخدم الحالي.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => client.post<dynamic>('settings.change_password', {
    'current_password': currentPassword,
    'new_password': newPassword,
  });

  // ========================================================= المراسلات
  //
  // `mail` حلّت محلّ `messaging` القديمة: صندوق بريد كامل بمجلدات وأعلام
  // وجمهور موسَّع على الخادم.

  /// المجلدات مع عدّاداتها. التسميات تصل عربية جاهزة.
  Future<({List<MailFolder> folders, int unread})> mailFolders() async {
    final d = await client.get<Map<String, dynamic>>('mail.folders');
    return (
      folders: ((d['folders'] as List?) ?? const [])
          .map((e) => MailFolder.fromJson(e as Map<String, dynamic>))
          .toList(),
      unread: (d['unread'] as num?)?.toInt() ?? 0,
    );
  }

  /// رسائل مجلد واحد.
  Future<({List<MailMessage> messages, String label, int total})> listMessages({
    String folder = 'inbox',
    String? search,
    bool unreadOnly = false,
    int limit = 50,
  }) async {
    final d = await client.get<Map<String, dynamic>>('mail.list_messages', {
      'folder': folder,
      'search': ?search,
      if (unreadOnly) 'unread_only': 1,
      'limit': limit,
    });
    return (
      messages: ((d['messages'] as List?) ?? const [])
          .map((e) => MailMessage.fromJson(e as Map<String, dynamic>))
          .toList(),
      label: d['folder_label'] as String? ?? '',
      total: (d['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// رسالة واحدة مع نصّها وسلسلتها ومرفقاتها.
  Future<MailMessage> getMessage(String message) async {
    final d = await client.get<Map<String, dynamic>>('mail.get_message', {
      'message': message,
    });
    return MailMessage.fromJson(d);
  }

  /// إنشاء أو تعديل مسودة أو إرسال.
  ///
  /// الجمهور يُرسل كمفتاح (`audience`) ولا يُفكّ إلى عناوين — الخادم هو من
  /// يوسّعه، وهذا ما يحفظ سياسة المدرسة ويمنع تسريب القوائم.
  Future<Map<String, dynamic>> saveMessage(Map<String, dynamic> payload) =>
      client.post<Map<String, dynamic>>('mail.save_message', {
        'payload': payload,
      });

  /// أعلام صندوق المستلم: مقروء/مميّز/مؤرشف/محذوف.
  Future<void> setMailFlags(
    String message, {
    bool? isRead,
    bool? isStarred,
    bool? isArchived,
    bool? isDeleted,
  }) => client.post<dynamic>('mail.set_flags', {
    'message': message,
    if (isRead != null) 'is_read': isRead ? 1 : 0,
    if (isStarred != null) 'is_starred': isStarred ? 1 : 0,
    if (isArchived != null) 'is_archived': isArchived ? 1 : 0,
    if (isDeleted != null) 'is_deleted': isDeleted ? 1 : 0,
  });

  /// كشف الحساب: موقف كل الأبناء، وحركات الابن المختار إن حُدّد.
  Future<FamilyStatement> familyStatement({String? student}) async {
    final d = await client.get<Map<String, dynamic>>('fees.statement', {
      'student': ?student,
    });
    return FamilyStatement.fromJson(d);
  }

  Future<void> markAllMailRead() => client.post<dynamic>('mail.mark_all_read');

  Future<void> deleteDraft(String message) =>
      client.post<dynamic>('mail.delete_draft', {'message': message});

  /// بحث المستلمين بالاسم أو الرقم أو معرّف النظام.
  Future<List<ContactRef>> searchRecipients(String q, {int limit = 25}) async {
    final d = await client.get<dynamic>('mail.search_recipients', {
      'q': q,
      'limit': limit,
    });
    final items = d is Map
        ? (d['recipients'] ?? d['items']) as List?
        : d as List?;
    return items
            ?.map((e) => ContactRef.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  /// الشعب المتاحة لتضييق الجمهور — للكادر فقط.
  Future<List<Map<String, dynamic>>> recipientGroups() async {
    final d = await client.get<Map<String, dynamic>>('mail.recipient_groups');
    return ((d['groups'] as List?) ?? const []).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> uploadMailAttachment(String path) =>
      client.upload<Map<String, dynamic>>('mail.upload_attachment', path);

  /// الأجمهرة المسموحة للمستخدم الحالي.
  ///
  /// تُقرأ في كل جلسة: المدير قد يغيّر السياسة، فلا نُضمّن الجدول محلياً.
  Future<({List<MailAudience> audiences, List<Map<String, dynamic>> groups})>
  myAudiences() async {
    final d = await client.get<Map<String, dynamic>>(
      'mail_policy.my_audiences',
    );
    return (
      audiences: ((d['audiences'] as List?) ?? const [])
          .map((e) => MailAudience.fromJson(e as Map<String, dynamic>))
          .toList(),
      groups: ((d['groups'] as List?) ?? const []).cast<Map<String, dynamic>>(),
    );
  }

  // ==================================================== طلبات الطباعة

  /// الحالات والأنواع تأتي من الخادم مع كل قائمة — لا نُضمّن جداولها هنا،
  /// فالمدرسة قد تغيّرها.
  Future<
    ({
      List<PrintRequest> requests,
      Map<String, dynamic> counts,
      List<Map<String, dynamic>> statuses,
      List<Map<String, dynamic>> types,
    })
  >
  listPrintRequests({String? status, bool mine = false}) async {
    final d = await client.get<Map<String, dynamic>>(
      'print_requests.list_requests',
      {'status': ?status, if (mine) 'mine': 1},
    );
    return (
      requests: ((d['requests'] as List?) ?? const [])
          .map((e) => PrintRequest.fromJson(e as Map<String, dynamic>))
          .toList(),
      counts: d['counts'] as Map<String, dynamic>? ?? const {},
      statuses: ((d['statuses'] as List?) ?? const [])
          .cast<Map<String, dynamic>>(),
      types: ((d['types'] as List?) ?? const []).cast<Map<String, dynamic>>(),
    );
  }

  Future<Map<String, dynamic>> getPrintRequest(String request) =>
      client.get<Map<String, dynamic>>('print_requests.get_request', {
        'request': request,
      });

  Future<Map<String, dynamic>> savePrintRequest(Map<String, dynamic> payload) =>
      client.post<Map<String, dynamic>>('print_requests.save_request', {
        'payload': payload,
      });

  /// تغيير حالة الطلب — للإدارة والسكرتارية فقط.
  ///
  /// اسم المعامل `notes` كما يقبله الخادم (وليس `note`).
  Future<void> setPrintStatus(String request, String status, {String? notes}) =>
      client.post<dynamic>('print_requests.set_status', {
        'request': request,
        'status': status,
        'notes': ?notes,
      });

  Future<void> deletePrintRequest(String request) => client.post<dynamic>(
    'print_requests.delete_request',
    {'request': request},
  );

  Future<Map<String, dynamic>> uploadPrintAttachment(String path) => client
      .upload<Map<String, dynamic>>('print_requests.upload_attachment', path);

  // ========================================================== المجتمع

  /// خلاصة المدرسة. `can_post` يأتي من الخادم — لا نُقرّر النشر محلياً.
  Future<({List<CommunityPost> posts, bool canPost})> communityFeed({
    String? studentGroup,
    String? course,
    int limit = 30,
  }) async {
    final d = await client.get<Map<String, dynamic>>('community.feed', {
      'student_group': ?studentGroup,
      'course': ?course,
      'limit': limit,
    });
    return (
      posts: ((d['posts'] as List?) ?? const [])
          .map((e) => CommunityPost.fromJson(e as Map<String, dynamic>))
          .toList(),
      canPost: d['can_post'] == true,
    );
  }

  /// القنوات التي تنقسم إليها خلاصة هذا المستخدم، بعدّاداتها.
  Future<List<FeedChannel>> communityChannels() async {
    final d = await client.get<Map<String, dynamic>>(
      'community.channels',
      const {},
    );
    return ((d['channels'] as List?) ?? const [])
        .map((e) => FeedChannel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> getPost(String post) =>
      client.get<Map<String, dynamic>>('community.get_post', {'post': post});

  Future<Map<String, dynamic>> savePost(Map<String, dynamic> payload) => client
      .post<Map<String, dynamic>>('community.save_post', {'payload': payload});

  Future<void> deletePost(String post) =>
      client.post<dynamic>('community.delete_post', {'post': post});

  Future<void> toggleLike(String post) =>
      client.post<dynamic>('community.toggle_like', {'post': post});

  Future<void> addComment(String post, String body, {String? parentComment}) =>
      client.post<dynamic>('community.add_comment', {
        'post': post,
        'body': body,
        'parent_comment': ?parentComment,
      });

  Future<void> deleteComment(String comment) =>
      client.post<dynamic>('community.delete_comment', {'comment': comment});

  Future<void> hideComment(
    String comment, {
    String? reason,
    bool hidden = true,
  }) => client.post<dynamic>('community.hide_comment', {
    'comment': comment,
    'reason': ?reason,
    'hidden': hidden ? 1 : 0,
  });

  // ================================================ الإبلاغ والحظر

  /// بلاغ إلى إدارة المدرسة عن تعليق أو منشور أو رسالة.
  ///
  /// `contentType` من `comment` / `post` / `message`، و`reason` من المفاتيح
  /// التي يعرفها الخادم. الردّ يحمل `already` حين يكون المستخدم قد أبلغ عن
  /// المحتوى نفسه سابقاً — الشاشة تقول له ذلك بدل أن تدّعي بلاغاً جديداً.
  Future<Map<String, dynamic>> reportContent({
    required String contentType,
    required String reference,
    required String reason,
    String? details,
  }) => client.post<Map<String, dynamic>>('moderation.report_content', {
    'content_type': contentType,
    'reference': reference,
    'reason': reason,
    'details': ?details,
  });

  Future<void> blockUser(String user, {String? reason}) => client.post<dynamic>(
    'moderation.block_user',
    {'user': user, 'reason': ?reason},
  );

  Future<void> unblockUser(String user) =>
      client.post<dynamic>('moderation.unblock_user', {'user': user});

  Future<List<BlockedUser>> myBlocks() async {
    final d = await client.get<Map<String, dynamic>>(
      'moderation.my_blocks',
      const {},
    );
    return ((d['blocks'] as List?) ?? const [])
        .map((e) => BlockedUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> uploadPostPhoto(String path) =>
      client.upload<Map<String, dynamic>>('community.upload_photo', path);

  // ========================================================== المعرض

  Future<({List<GalleryAlbum> albums, bool canManage})> listAlbums({
    String? studentGroup,
    String? academicYear,
    String? academicTerm,
  }) async {
    final d = await client.get<Map<String, dynamic>>('gallery.list_albums', {
      'student_group': ?studentGroup,
      'academic_year': ?academicYear,
      'academic_term': ?academicTerm,
    });
    return (
      albums: ((d['albums'] as List?) ?? const [])
          .map((e) => GalleryAlbum.fromJson(e as Map<String, dynamic>))
          .toList(),
      canManage: d['can_manage'] == true,
    );
  }

  Future<Map<String, dynamic>> getAlbum(String album) =>
      client.get<Map<String, dynamic>>('gallery.get_album', {'album': album});

  Future<Map<String, dynamic>> saveAlbum(Map<String, dynamic> payload) => client
      .post<Map<String, dynamic>>('gallery.save_album', {'payload': payload});

  Future<void> deleteAlbum(String album) =>
      client.post<dynamic>('gallery.delete_album', {'album': album});

  Future<Map<String, dynamic>> uploadAlbumPhoto(String path) =>
      client.upload<Map<String, dynamic>>('gallery.upload_photo', path);

  // ------------------------------------------------------- notifications

  Future<List<NotificationRow>> notifications({int limit = 20}) async {
    final data = await client.get<dynamic>('notifications.feed', {
      'limit': limit,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => NotificationRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  Future<int> unreadCount() async {
    final data = await client.get<dynamic>('notifications.unread_count');
    if (data is num) return data.toInt();
    // The live backend answers {"unread": 5}; older shapes used "count".
    if (data is Map) {
      return ((data['unread'] ?? data['count']) as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<void> markAllRead() =>
      client.post<dynamic>('notifications.mark_read', {'all': 1});

  /// تسجيل رمز جهاز Firebase لاستقبال إشعارات الدفع.
  Future<void> registerDevice({
    required String token,
    String platform = 'android',
  }) => client.post<dynamic>('notifications.register_device', {
    'token': token,
    'platform': platform,
  });

  /// إلغاء تسجيل الجهاز — عند تسجيل الخروج.
  Future<void> unregisterDevice({required String token}) =>
      client.post<dynamic>('notifications.unregister_device', {'token': token});

  /// تحضير حصة بعينها — ما أعدّه المعلّم وما جرى فيها.
  ///
  /// الطالب وولي الأمر يريان المنشور فقط؛ الخادم يحجب غير المنشور من تلقاء
  /// نفسه، فالتحضير الجاري إعداده يوم الأربعاء لحصة الأحد ليس إعلاناً.
  Future<Map<String, dynamic>> lessonPlan(String courseSchedule) =>
      client.get<Map<String, dynamic>>('lesson_plans.get_lesson_plan', {
        'course_schedule': courseSchedule,
      });

  /// ملف المستخدم الحالي — بياناته وما يرتبط به بحسب دوره.
  Future<Map<String, dynamic>> myProfile() =>
      client.get<Map<String, dynamic>>('settings.my_profile');

  /// تحديث ما يُسمح للمستخدم بتغييره من بياناته.
  Future<void> saveMyProfile(Map<String, dynamic> payload) =>
      client.post<dynamic>('settings.save_my_profile', {'payload': payload});

  // ------------------------------------------------------------- quizzes

  Future<List<QuizRow>> listQuizzes({String? student, String? status}) async {
    final data = await client.get<dynamic>('quizzes.list_quizzes', {
      'student': ?student,
      'status': ?status,
    });
    final items = data is Map ? data['items'] as List? : data as List?;
    return items
            ?.map((e) => QuizRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
  }

  // ------------------------------------------------------------- reports

  Future<Map<String, dynamic>> reportsOverview() =>
      client.get<Map<String, dynamic>>('reports.overview');

  Future<Map<String, dynamic>> attendanceSummary({int months = 6}) =>
      client.get<Map<String, dynamic>>('reports.attendance_summary', {
        'months': months,
      });

  Future<Map<String, dynamic>> academicReport() =>
      client.get<Map<String, dynamic>>('reports.academic_report');
}
