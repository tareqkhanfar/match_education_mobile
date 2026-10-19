import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api.dart';
import '../../api/staff_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/record_attachments.dart';
import '../../widgets/account_card.dart';
import 'record_editor.dart';
import '../../widgets/teacher_kit.dart';
import 'evaluations_screen.dart';
import 'specialist_forms_screen.dart' show printFormHtml;
import '../../widgets/bidi_text.dart';

/// ملف الطالب للطاقم — نظير صفحة الطالب في الويب، بأقسامها كلها.
///
/// نداء واحد (`dossier.student_dossier`) يحمل كل شيء، والخادم يقرّر ما يراه
/// كل دور: المالية تصل `null` لغير الإدارة، والمعلّم لا يرى إلا طلابه.
class StudentDossierScreen extends StatefulWidget {
  const StudentDossierScreen({super.key, required this.student, this.name});

  final String student;
  final String? name;

  @override
  State<StudentDossierScreen> createState() => _StudentDossierScreenState();
}

enum _Tab {
  academics,
  attendance,
  work,
  behaviour,
  billing,
  services,
  timetable,
  family,
  documents,
  forms,
}

class _StudentDossierScreenState extends State<StudentDossierScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  _Tab _tab = _Tab.academics;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().studentDossier(widget.student);

  void _reload() => setState(() {
    _future = _load();
  });

  String _tabLabel(_Tab t) => switch (t) {
    _Tab.academics => L('الدرجات', 'Marks'),
    _Tab.attendance => L('الحضور', 'Attendance'),
    _Tab.work => L('الواجبات والاختبارات', 'Homework & quizzes'),
    _Tab.behaviour => L('السلوك', 'Behaviour'),
    _Tab.billing => L('المالية', 'Fees'),
    _Tab.services => L('الخدمات', 'Services'),
    _Tab.timetable => L('الجدول', 'Timetable'),
    _Tab.family => L('الأسرة والتسجيل', 'Family & enrolment'),
    _Tab.documents => L('المستندات', 'Documents'),
    _Tab.forms => L('النماذج', 'Forms'),
  }.of(context);

  @override
  Widget build(BuildContext context) {
    return TeacherPage(
      title: widget.name ?? L('ملف الطالب', 'Student file').of(context),
      actions: [
        IconButton(
          tooltip: L('تقييم بنموذج', 'Assess with a form').of(context),
          onPressed: () => pushPage<bool>(
            context,
            StudentEvaluationScreen(student: widget.student, name: widget.name),
          ),
          icon: Icon(Icons.fact_check_rounded, color: context.c.primary),
        ),
        // Only the office reaches this file; its record is theirs to edit.
        IconButton(
          tooltip: L('تعديل البيانات', 'Edit details').of(context),
          onPressed: () async {
            final saved = await pushPage<bool>(
              context,
              RecordEditorScreen(
                doctype: 'Student',
                name: widget.student,
                title:
                    widget.name ??
                    L('بيانات الطالب', 'Pupil details').of(context),
              ),
            );
            if (saved == true) _reload();
          },
          icon: Icon(Icons.edit_note_rounded, color: context.c.primary),
        ),
      ],
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Skeleton(height: 150, radius: 20),
                SizedBox(height: 12),
                Skeleton(height: 44, radius: 14),
                SizedBox(height: 12),
                Skeleton(height: 220, radius: 20),
              ],
            );
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L(
                'تعذّر تحميل ملف الطالب',
                'Could not load the student file',
              ).of(context),
              onRetry: _reload,
            );
          }
          final d = snap.data!;
          final tabs = [
            for (final t in _Tab.values)
              if (t != _Tab.billing || d['billing'] != null) t,
          ];
          if (!tabs.contains(_tab)) _tab = _Tab.academics;
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future.then((_) {}, onError: (_) {});
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _Identity(data: d),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, t) in tabs.indexed) ...[
                        if (i > 0) const SizedBox(width: 6),
                        ChoiceChip(
                          label: Text(_tabLabel(t)),
                          selected: _tab == t,
                          onSelected: (_) => setState(() => _tab = t),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ...switch (_tab) {
                  _Tab.academics => _academics(d),
                  _Tab.attendance => _attendance(d),
                  _Tab.work => _work(d),
                  _Tab.behaviour => _behaviour(d),
                  _Tab.billing => _billing(d),
                  _Tab.services => _services(d),
                  _Tab.timetable => _timetable(d),
                  _Tab.family => _family(d),
                  _Tab.documents => [
                    const SizedBox(height: 8),
                    AccountCard(doctype: 'Student', name: widget.student),
                    const SizedBox(height: 12),
                    RecordAttachments(doctype: 'Student', name: widget.student),
                  ],
                  _Tab.forms => [
                    const SizedBox(height: 8),
                    _StudentForms(student: widget.student),
                  ],
                },
              ],
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------- الدرجات

  List<Widget> _academics(Map<String, dynamic> d) {
    final grades = d.obj('grades');
    final results = grades.objs('results');
    final book = grades.objs('gradebook');
    final byCourse = <String, List<Map<String, dynamic>>>{};
    for (final g in book) {
      byCourse.putIfAbsent(g.str('course'), () => []).add(g);
    }
    final courses = d.objs('courses');
    return [
      SectionLabel(L('نتائج التقييم', 'Assessment results').of(context)),
      if (results.isEmpty)
        _Empty(L('لا توجد نتائج بعد', 'No results yet').of(context)),
      for (final r in results)
        _Line(
          title: r.str('course'),
          subtitle: [
            r.str('plan'),
            r.str('academicTerm'),
          ].where((x) => x.isNotEmpty).join(' · ').bidi,
          value: '${fmtNum(r.dblOr('score'))} / ${fmtNum(r.dblOr('maxScore'))}',
          percent: r.dblOr('percentage'),
          pill: r.strOr('grade'),
        ),
      SectionLabel(L('سجل الدرجات التفصيلي', 'Detailed marks').of(context)),
      if (book.isEmpty) _Empty(L('لا توجد مدخلات', 'No entries').of(context)),
      for (final e in byCourse.entries) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 2, 6),
          child: Text(
            e.key,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: context.c.primary,
            ),
          ),
        ),
        for (final g in e.value)
          _Line(
            title: g.str('component'),
            subtitle: codeLabel(context, g.strOr('type')),
            value:
                '${fmtNum(g.dblOr('score'))} / ${fmtNum(g.dblOr('maxScore'))}',
            percent: g.dblOr('percentage'),
          ),
      ],
      SectionLabel(
        '${L('المواد المسجّلة', 'Enrolled subjects').of(context)} (${courses.length})',
      ),
      if (courses.isEmpty)
        _Empty(L('لا توجد مواد', 'No subjects').of(context))
      else
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in courses) Pill(c.str('course'), tone: Tone.muted),
          ],
        ),
    ];
  }

  // -------------------------------------------------------------- الحضور

  List<Widget> _attendance(Map<String, dynamic> d) {
    final a = d.obj('attendance');
    final recent = a.objs('recent');
    return [
      const SizedBox(height: 8),
      StatRow(
        tiles: [
          StatTile(
            value: '${a.integer('present')}',
            label: L('حاضر', 'Present').of(context),
            tone: Tone.success,
          ),
          StatTile(
            value: '${a.integer('absent')}',
            label: L('غائب', 'Absent').of(context),
            tone: Tone.danger,
          ),
          StatTile(
            value: '${a.integer('excused')}',
            label: L('بعذر', 'Excused').of(context),
            tone: Tone.warm,
          ),
          StatTile(
            value: a.dblOr('rate') == null
                ? '—'
                : '${fmtNum(a.dblOr('rate'))}%',
            label: L('النسبة', 'Rate').of(context),
          ),
        ],
      ),
      SectionLabel(L('آخر سجلات الحضور', 'Latest records').of(context)),
      if (recent.isEmpty) _Empty(L('لا توجد سجلات', 'No records').of(context)),
      for (final r in recent)
        _Line(
          title: weekdayDate(context, r.str('date')),
          subtitle: [
            r.str('group'),
            if (r.str('reason').isNotEmpty) r.str('reason'),
          ].where((x) => x.isNotEmpty).join(' · ').bidi,
          pill: codeLabel(context, r.strOr('status')),
          pillTone: switch (r.str('status')) {
            'Present' => Tone.success,
            'Absent' => Tone.danger,
            _ => Tone.warm,
          },
        ),
    ];
  }

  // ---------------------------------------------------- الواجبات والاختبارات

  List<Widget> _work(Map<String, dynamic> d) {
    final a = d.obj('assignments');
    final items = a.objs('items');
    final quizzes = d.objs('quizzes');
    return [
      const SizedBox(height: 8),
      StatRow(
        tiles: [
          StatTile(
            value: '${a.integer('submitted')}',
            label: L('مُسلّمة', 'Handed in').of(context),
          ),
          StatTile(
            value: '${a.integer('graded')}',
            label: L('مُصحّحة', 'Graded').of(context),
            tone: Tone.success,
          ),
          StatTile(
            value: a.dblOr('averagePercent') == null
                ? '—'
                : '${fmtNum(a.dblOr('averagePercent'))}%',
            label: L('المتوسط', 'Average').of(context),
            tone: Tone.info,
          ),
        ],
      ),
      SectionLabel(L('الواجبات', 'Homework').of(context)),
      if (items.isEmpty) _Empty(L('لا توجد واجبات', 'No homework').of(context)),
      for (final w in items)
        _Line(
          title: w.str('title', w.str('assignment')),
          subtitle: [
            w.str('status'),
            if (w.str('submittedOn').length >= 10)
              w.str('submittedOn').substring(0, 10),
          ].where((x) => x.isNotEmpty).join(' · ').bidi,
          value: w.dblOr('maxScore') == null || w.dbl('maxScore') == 0
              ? null
              : '${fmtNum(w.dblOr('score'))} / ${fmtNum(w.dblOr('maxScore'))}',
          note: w.strOr('feedback'),
        ),
      SectionLabel(
        L('محاولات الاختبارات القصيرة', 'Quiz attempts').of(context),
      ),
      if (quizzes.isEmpty)
        _Empty(L('لا توجد محاولات', 'No attempts').of(context)),
      for (final q in quizzes)
        _Line(
          title: q.str('title', q.str('quiz')),
          subtitle: [
            L(
              'المحاولة ${q.integer('attempt')}',
              'Attempt ${q.integer('attempt')}',
            ).of(context),
            if (q.str('submittedOn').length >= 10)
              q.str('submittedOn').substring(0, 10),
          ].join(' · ').bidi,
          value: '${fmtNum(q.dblOr('score'))} / ${fmtNum(q.dblOr('total'))}',
          percent: q.dblOr('percentage'),
          pill: q.flag('passed')
              ? L('ناجح', 'Passed').of(context)
              : L('راسب', 'Failed').of(context),
          pillTone: q.flag('passed') ? Tone.success : Tone.danger,
        ),
    ];
  }

  // -------------------------------------------------------------- السلوك

  List<Widget> _behaviour(Map<String, dynamic> d) {
    final b = d.obj('behaviour');
    final records = b.objs('records');
    return [
      const SizedBox(height: 8),
      StatRow(
        tiles: [
          StatTile(
            value: '\u200E+${b.integer('positivePoints')}',
            label: L('نقاط إيجابية', 'Positive').of(context),
            tone: Tone.success,
          ),
          StatTile(
            value: '\u200E${b.integer('negativePoints')}',
            label: L('نقاط سلبية', 'Negative').of(context),
            tone: Tone.danger,
          ),
          StatTile(
            value: '\u200E${b.integer('net')}',
            label: L('الصافي', 'Net').of(context),
          ),
        ],
      ),
      SectionLabel(L('سجل السلوك', 'Behaviour log').of(context)),
      if (records.isEmpty)
        _Empty(L('لا توجد ملاحظات سلوكية', 'No behaviour notes').of(context)),
      for (final r in records)
        _Line(
          title: codeLabel(context, r.strOr('category') ?? r.strOr('type')),
          subtitle: [
            r.str('date'),
            r.str('reportedBy'),
            if (r.flag('parentNotified'))
              L('أُبلغ ولي الأمر', 'Parent notified').of(context),
          ].where((x) => x.isNotEmpty).join(' · ').bidi,
          note: r.strOr('description'),
          pill: r.integer('points') > 0
              ? '\u200E+${r.integer('points')}'
              : '\u200E${r.integer('points')}',
          pillTone: r.integer('points') >= 0 ? Tone.success : Tone.danger,
        ),
    ];
  }

  // --------------------------------------------------------------- الصحة

  // -------------------------------------------------------------- المالية

  List<Widget> _billing(Map<String, dynamic> d) {
    final b = d.obj('billing');
    final invoices = b.objs('invoices');
    return [
      const SizedBox(height: 8),
      StatRow(
        tiles: [
          StatTile(
            value: fmtNum(b.dblOr('billed')),
            label: L('المفوتر', 'Billed').of(context),
          ),
          StatTile(
            value: fmtNum(b.dblOr('paid')),
            label: L('المدفوع', 'Paid').of(context),
            tone: Tone.success,
          ),
          StatTile(
            value: fmtNum(b.dblOr('outstanding')),
            label: L('المتبقي', 'Outstanding').of(context),
            tone: b.dbl('outstanding') > 0 ? Tone.danger : Tone.success,
          ),
        ],
      ),
      SectionLabel(L('الفواتير', 'Invoices').of(context)),
      if (invoices.isEmpty)
        _Empty(L('لا توجد فواتير', 'No invoices').of(context)),
      for (final i in invoices)
        _Line(
          title: i.str('id'),
          subtitle: [
            i.str('date'),
            if (i.str('dueDate').isNotEmpty)
              L(
                'يستحق ${i.str('dueDate')}',
                'Due ${i.str('dueDate')}',
              ).of(context),
            if (i.integer('overdueDays') > 0)
              L(
                'متأخر ${i.integer('overdueDays')} يوم',
                '${i.integer('overdueDays')} days late',
              ).of(context),
          ].join(' · ').bidi,
          value:
              '${fmtNum(i.dblOr('outstanding'))} / ${fmtNum(i.dblOr('total'))}',
          pill: i.flag('draft')
              ? L('مسودة', 'Draft').of(context)
              : i.dbl('outstanding') > 0
              ? L('غير مسدد', 'Unpaid').of(context)
              : L('مسدد', 'Paid').of(context),
          pillTone: i.dbl('outstanding') > 0 ? Tone.warm : Tone.success,
        ),
    ];
  }

  // ------------------------------------------------------------- الخدمات

  List<Widget> _services(Map<String, dynamic> d) {
    final s = d.obj('services');
    final library = s.objs('library');
    final transport = s.objs('transport');
    final activities = s.objs('activities');
    return [
      SectionLabel(L('المكتبة', 'Library').of(context)),
      if (library.isEmpty) _Empty(L('لا توجد إعارات', 'No loans').of(context)),
      for (final l in library)
        _Line(
          title: l.str('book'),
          subtitle: [
            L('أُعير ${l.str('issued')}', 'Out ${l.str('issued')}').of(context),
            if (l.str('due').isNotEmpty)
              L('يُرجع ${l.str('due')}', 'Due ${l.str('due')}').of(context),
            if (l.str('returned').isNotEmpty)
              L(
                'أُرجع ${l.str('returned')}',
                'Back ${l.str('returned')}',
              ).of(context),
          ].join(' · ').bidi,
          pill: l.flag('overdue')
              ? L('متأخر', 'Overdue').of(context)
              : codeLabel(context, l.strOr('status')),
          pillTone: l.flag('overdue') ? Tone.danger : Tone.muted,
        ),
      SectionLabel(L('النقل', 'Transport').of(context)),
      if (transport.isEmpty)
        _Empty(L('غير مشترك في النقل', 'Not on school transport').of(context)),
      for (final t in transport)
        _Line(
          title: t.str('route'),
          subtitle: [
            t.str('stop'),
            [t.str('from'), t.str('to')].where((x) => x.isNotEmpty).join(' → '),
          ].where((x) => x.isNotEmpty).join(' · ').bidi,
          pill: t.flag('active')
              ? L('نشط', 'Active').of(context)
              : L('منتهٍ', 'Ended').of(context),
          pillTone: t.flag('active') ? Tone.success : Tone.muted,
        ),
      SectionLabel(L('الأنشطة', 'Activities').of(context)),
      if (activities.isEmpty)
        _Empty(L('لا توجد أنشطة', 'No activities').of(context)),
      for (final a in activities)
        _Line(
          title: a.str('activity'),
          subtitle: [
            L(
              'موافقة ولي الأمر: ${codeLabel(context, a.strOr('consent'))}',
              'Consent: ${codeLabel(context, a.strOr('consent'))}',
            ).of(context),
            if (a.flag('attended')) L('حضر', 'Attended').of(context),
          ].join(' · ').bidi,
          pill: codeLabel(context, a.strOr('status')),
        ),
    ];
  }

  // -------------------------------------------------------------- الجدول

  List<Widget> _timetable(Map<String, dynamic> d) {
    final grid = d.obj('timetableGrid');
    final cells = grid.objs('cells');
    final days = grid.objs('days');
    final c = context.c;
    return [
      SectionLabel(L('الجدول الأسبوعي', 'Weekly timetable').of(context)),
      if (cells.isEmpty) _Empty(L('لا توجد حصص', 'No lessons').of(context)),
      for (final day in days) ...[
        if (cells.any((x) => x.str('day') == day.str('value'))) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
            child: Text(
              Strings.of(context).isArabic
                  ? day.str('label', day.str('value'))
                  : day.str('value'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
          ),
          for (final x in cells.where((x) => x.str('day') == day.str('value')))
            _Line(
              title: x.str('course'),
              subtitle: [
                x.str('instructor'),
                x.str('room'),
              ].where((v) => v.isNotEmpty).join(' · ').bidi,
              value: '‎${x.str('from')}–${x.str('to')}',
              pill: x.flag('cancelled')
                  ? L('ملغاة', 'Cancelled').of(context)
                  : null,
              pillTone: Tone.danger,
            ),
        ],
      ],
    ];
  }

  // ------------------------------------------------------ الأسرة والتسجيل

  List<Widget> _family(Map<String, dynamic> d) {
    final guardians = d.objs('guardians');
    final enrollments = d.objs('enrollments');
    final alerts = d.objs('alerts');
    final c = context.c;
    return [
      SectionLabel(L('أولياء الأمور', 'Guardians').of(context)),
      if (guardians.isEmpty)
        _Empty(
          L('لا يوجد أولياء أمور مرتبطين', 'No linked guardians').of(context),
        ),
      for (final g in guardians)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.str('name'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (g.str('relation').isNotEmpty)
                            Pill(
                              codeLabel(context, g.str('relation')),
                              tone: Tone.info,
                            ),
                          if (g.flag('hasLogin'))
                            Pill(
                              L('لديه حساب', 'Has an account').of(context),
                              tone: Tone.success,
                            ),
                        ],
                      ),
                      if (g.str('phone').isNotEmpty ||
                          g.str('occupation').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            [
                              if (g.str('phone').isNotEmpty)
                                '‎${g.str('phone')}',
                              g.str('occupation'),
                            ].where((x) => x.isNotEmpty).join(' · ').bidi,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                if (g.str('phone').isNotEmpty)
                  IconButton(
                    tooltip: L('اتصال', 'Call').of(context),
                    onPressed: () =>
                        launchUrl(Uri(scheme: 'tel', path: g.str('phone'))),
                    icon: Icon(Icons.call_rounded, color: c.success),
                  ),
                if (g.str('email').isNotEmpty)
                  IconButton(
                    tooltip: L('بريد', 'Email').of(context),
                    onPressed: () =>
                        launchUrl(Uri(scheme: 'mailto', path: g.str('email'))),
                    icon: Icon(Icons.alternate_email_rounded, color: c.primary),
                  ),
              ],
            ),
          ),
        ),
      SectionLabel(L('سجل التسجيل', 'Enrolment history').of(context)),
      if (enrollments.isEmpty)
        _Empty(L('لا توجد تسجيلات', 'No enrolments').of(context)),
      for (final e in enrollments)
        _Line(
          title: [
            e.str('program'),
            e.str('batch'),
          ].where((x) => x.isNotEmpty).join(' — '),
          subtitle: [
            e.str('academicTerm', e.str('academicYear')),
            e.str('date'),
          ].where((x) => x.isNotEmpty).join(' · ').bidi,
          pill: e.flag('submitted')
              ? L('معتمد', 'Confirmed').of(context)
              : L('مسودة', 'Draft').of(context),
          pillTone: e.flag('submitted') ? Tone.success : Tone.muted,
        ),
      if (alerts.isNotEmpty) ...[
        SectionLabel(L('التنبيهات', 'Alerts').of(context)),
        for (final a in alerts)
          _Line(
            title: a.str('title', a.str('rule')),
            subtitle: [
              a.str('severity'),
              a.str('raisedOn'),
              if (a.str('resolvedOn').isNotEmpty) '→ ${a.str('resolvedOn')}',
            ].where((x) => x.isNotEmpty).join(' · ').bidi,
            pill: a.str('status'),
            pillTone: a.str('status').toLowerCase() == 'resolved'
                ? Tone.success
                : Tone.warm,
          ),
      ],
    ];
  }
}

/// بطاقة الهوية: الصورة والاسم والصف والحالة، وأهمّ البيانات.
class _Identity extends StatelessWidget {
  const _Identity({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = data.obj('profile');
    final openAlerts = data
        .objs('alerts')
        .where((a) => a.str('status').toLowerCase() != 'resolved')
        .length;
    final name = p.str('name');
    final initials = name
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.characters.first)
        .join();
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(initials: initials, image: p.strOr('image'), size: 58),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Text(
                      [
                        p.str('grade'),
                        if (p.str('section').isNotEmpty)
                          L(
                            'شعبة ${p.str('section')}',
                            'Section ${p.str('section')}',
                          ).of(context),
                        p.str('id'),
                      ].where((x) => x.isNotEmpty).join(' · ').bidi,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Pill(
                          p.flag('active')
                              ? L('نشط', 'Active').of(context)
                              : L('غير نشط', 'Inactive').of(context),
                          tone: p.flag('active') ? Tone.success : Tone.muted,
                        ),
                        if (p.flag('hasLogin'))
                          Pill(
                            L('لديه حساب دخول', 'Has a login').of(context),
                            tone: Tone.info,
                          ),
                        if (openAlerts > 0)
                          Pill(
                            L(
                              '$openAlerts تنبيه مفتوح',
                              '$openAlerts open alerts',
                            ).of(context),
                            tone: Tone.danger,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Fields(
            fields: [
              (L('الجنس', 'Gender'), codeLabel(context, p.strOr('gender'))),
              (
                L('تاريخ الميلاد', 'Date of birth'),
                p.strOr('birthDate') == null
                    ? null
                    : '${p.str('birthDate')}${p.intOr('age') == null ? '' : ' (${p.integer('age')})'}',
              ),
              (
                L('الهاتف', 'Phone'),
                p.strOr('phone') == null ? null : '‎${p.str('phone')}',
              ),
              (
                L('جوال الأب', "Father's mobile"),
                p.strOr('fatherMobile') == null ? null : '‎${p.str('fatherMobile')}',
              ),
              (
                L('جوال الأم', "Mother's mobile"),
                p.strOr('motherMobile') == null ? null : '‎${p.str('motherMobile')}',
              ),
              (L('البريد', 'Email'), p.strOr('email')),
              (L('العنوان', 'Address'), p.strOr('address')),
              (L('المدينة', 'City'), p.strOr('city')),
              (L('الجنسية', 'Nationality'), p.strOr('nationality')),
              (L('فصيلة الدم', 'Blood group'), p.strOr('bloodGroup')),
              (L('تاريخ الالتحاق', 'Joined'), p.strOr('joined')),
              (L('العام الدراسي', 'Academic year'), p.strOr('academicYear')),
            ],
          ),
        ],
      ),
    );
  }
}

/// بيانات بعنوان وقيمة في عمودين؛ الفارغ منها لا يظهر.
class _Fields extends StatelessWidget {
  const _Fields({required this.fields});

  final List<(L, String?)> fields;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final shown = fields.where((f) => (f.$2 ?? '').trim().isNotEmpty).toList();
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            for (final (label, value) in shown)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.of(context),
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    Text(
                      value!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// سطر في قائمة: عنوان وتفاصيل، وقيمة أو نسبة أو شارة في الطرف.
class _Line extends StatelessWidget {
  const _Line({
    required this.title,
    this.subtitle = '',
    this.value,
    this.percent,
    this.pill,
    this.pillTone = Tone.info,
    this.note,
  });

  final String title;
  final String subtitle;
  final String? value;
  final double? percent;
  final String? pill;
  final Tone pillTone;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                    ],
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 8),
                  Num(
                    value!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                ],
                if (pill != null && pill!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Pill(pill!, tone: pillTone),
                ],
              ],
            ),
            if (percent != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Meter(
                      value: (percent! / 100).clamp(0, 1),
                      color: percent! >= 50 ? c.primary : c.danger,
                      height: 6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Num(
                    '${fmtNum(percent)}%',
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
            ],
            if (note != null && note!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                note!.trim(),
                style: TextStyle(fontSize: 12.5, height: 1.55, color: c.fg),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(14),
    child: Text(text, style: TextStyle(fontSize: 12.5, color: context.c.muted)),
  );
}

/// «النماذج»: كل نموذج عُبّئ للطالب، وتقييماته الدورية وتقييمات المهارات
/// والسلوك، وطلبات النقل والمتسع — كلٌّ يُعرض ويُطبع كما تطبعه شاشته.
class _StudentForms extends StatefulWidget {
  const _StudentForms({required this.student});

  final String student;

  @override
  State<_StudentForms> createState() => _StudentFormsState();
}

class _StudentFormsState extends State<_StudentForms> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .studentDocuments(widget.student);
  String? _kind;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 160, radius: 18);
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
          );
        }
        final d = snap.data!;
        final kinds = d.obj('kinds');
        final counts = d.obj('counts');
        final items = [
          for (final i in d.objs('items'))
            if (_kind == null || i.str('kind') == _kind) i,
        ];
        Tone toneOf(String k) => switch (k) {
          'periodic' => Tone.success,
          'evaluation' => Tone.info,
          'request' => Tone.warm,
          _ => Tone.primary,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(
                    '${L('الكل', 'All').of(context)} (${d.objs('items').length})',
                  ),
                  selected: _kind == null,
                  onSelected: (_) => setState(() => _kind = null),
                ),
                for (final k in kinds.keys)
                  if (counts.integer(k) > 0)
                    ChoiceChip(
                      label: Text('${kinds.str(k)} (${counts.integer(k)})'),
                      selected: _kind == k,
                      onSelected: (_) => setState(() => _kind = k),
                    ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              EmptyState(
                icon: Icons.description_outlined,
                title: L(
                  'لا توجد نماذج لهذا الطالب بعد',
                  'No forms for this pupil yet',
                ).of(context),
              ),
            for (final i in items)
              AppCard(
                radius: 14,
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i.str('title'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Pill(
                                kinds.str(i.str('kind')),
                                tone: toneOf(i.str('kind')),
                              ),
                              if (i.str('status').isNotEmpty)
                                Pill(i.str('status'), tone: Tone.muted),
                              Text(
                                [
                                  i.str('subtitle'),
                                  i.str('by'),
                                  i.str('date'),
                                ].where((x) => x.isNotEmpty).join(' · ').bidi,
                                style: TextStyle(fontSize: 11, color: c.muted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: L('عرض وطباعة', 'View & print').of(context),
                      icon: Icon(Icons.print_rounded, color: c.primary),
                      onPressed: () => printFormHtml(
                        context,
                        () => api.callPrint(
                          i.obj('print').str('method'),
                          i.obj('print').obj('params'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
