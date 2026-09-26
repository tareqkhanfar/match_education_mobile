import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/teacher_api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// شعبة ومادة مختارتان في شاشات المعلّم.
class ClassChoice {
  const ClassChoice({
    required this.group,
    required this.groupLabel,
    required this.program,
    required this.students,
    this.course,
  });

  final String group;
  final String groupLabel;
  final String? program;
  final int students;
  final String? course;

  ClassChoice withCourse(String? value) => ClassChoice(
    group: group,
    groupLabel: groupLabel,
    program: program,
    students: students,
    course: value,
  );
}

/// آخر اختيار، يبقى بين شاشات المعلّم: من رصد علامات الرياضيات في «العاشر
/// - أ» وانتقل إلى الواجبات يتوقّع أن يجد الشعبة نفسها مختارة.
String? _lastGroup;
String? _lastCourse;

/// يفتح المُختار التالي على شعبة ومادة بعينهما (مثلاً من «ترحيل علاماتي»).
void preselectClass(String group, String? course) {
  _lastGroup = group;
  _lastCourse = course;
}

/// اختيار الشعبة ثم المادة، من شعب المعلّم في الفترة الحالية وما يدرّسه في
/// كل منها. [needSubject] بـ false لشاشات يكفيها الشعبة (الحضور، دفتر الصف).
class ClassSubjectPicker extends StatefulWidget {
  const ClassSubjectPicker({
    super.key,
    required this.onChanged,
    this.needSubject = true,
  });

  final ValueChanged<ClassChoice?> onChanged;
  final bool needSubject;

  @override
  State<ClassSubjectPicker> createState() => _ClassSubjectPickerState();
}

class _ClassSubjectPickerState extends State<ClassSubjectPicker> {
  late Future<List<Map<String, dynamic>>> _classes;
  final Map<String, List<String>> _subjects = {};
  String? _group;
  String? _course;
  bool _loadingSubjects = false;

  @override
  void initState() {
    super.initState();
    _classes = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await context.read<Api>().teacherClasses();
    if (!mounted) return rows;
    for (final r in rows) {
      final taught = r.strs('taught_subjects');
      if (taught.isNotEmpty) _subjects[r.str('name')] = taught;
    }
    final names = rows.map((r) => r.str('name')).toList();
    final focus = ClassFocus.of(context);
    final group = names.contains(focus)
        ? focus
        : names.contains(_lastGroup)
        ? _lastGroup
        : names.firstOrNull;
    if (group != null) await _selectGroup(rows, group, keepCourse: true);
    return rows;
  }

  Future<void> _selectGroup(
    List<Map<String, dynamic>> rows,
    String group, {
    bool keepCourse = false,
  }) async {
    _group = group;
    _lastGroup = group;
    if (widget.needSubject && !_subjects.containsKey(group)) {
      setState(() => _loadingSubjects = true);
      try {
        final list = await context.read<Api>().subjectsOf(group);
        _subjects[group] = list
            .map((s) => s.str('id', s.str('name')))
            .where((s) => s.isNotEmpty)
            .toList();
      } catch (_) {
        _subjects[group] = const [];
      }
      if (!mounted) return;
      _loadingSubjects = false;
    }
    final subjects = _subjects[group] ?? const <String>[];
    _course = widget.needSubject
        ? (keepCourse && subjects.contains(_lastCourse)
              ? _lastCourse
              : subjects.firstOrNull)
        : null;
    if (_course != null) _lastCourse = _course;
    if (mounted) setState(() {});
    _emit(rows);
  }

  void _emit(List<Map<String, dynamic>> rows) {
    final row = rows.firstWhere(
      (r) => r.str('name') == _group,
      orElse: () => const {},
    );
    if (row.isEmpty) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(
      ClassChoice(
        group: row.str('name'),
        groupLabel: row.str('student_group_name', row.str('name')),
        program: row.strOr('program'),
        students: row.integer('students'),
        course: _course,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _classes,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 84, radius: 18);
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L(
              'تعذّر تحميل شعبك',
              'Could not load your classes',
            ).of(context),
            onRetry: () => setState(() {
              _classes = _load();
            }),
          );
        }
        final rows = snap.data ?? const [];
        if (rows.isEmpty) {
          return AppCard(
            child: Text(
              L(
                'لا شعب مسندة إليك في هذه الفترة. تأكّد من الفترة الدراسية المختارة، أو راجع الإدارة.',
                'No classes are assigned to you in this period. Check the selected term, or ask the office.',
              ).of(context),
              style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.6),
            ),
          );
        }
        final subjects = _subjects[_group] ?? const <String>[];
        return AppCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          radius: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Caption(L('الشعبة', 'Section').of(context)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          // الاسم والعدد نصّان منفصلان: في سطر واحد يختلط
                          // اتجاههما في الواجهة الإنجليزية.
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(r.str('student_group_name', r.str('name'))),
                              const SizedBox(width: 6),
                              Text(
                                '${r.integer('students')}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.c.muted,
                                ),
                              ),
                            ],
                          ),
                          selected: _group == r.str('name'),
                          onSelected: (_) => _selectGroup(rows, r.str('name')),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.needSubject) ...[
                const SizedBox(height: 8),
                _Caption(L('المادة', 'Subject').of(context)),
                if (_loadingSubjects)
                  const LinearProgressIndicator(minHeight: 2)
                else if (subjects.isEmpty)
                  Text(
                    L(
                      'لا مواد تدرّسها في هذه الشعبة.',
                      'You teach no subject in this section.',
                    ).of(context),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final subject in subjects)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoiceChip(
                              label: Text(subject),
                              selected: _course == subject,
                              onSelected: (_) {
                                setState(() {
                                  _course = subject;
                                  _lastCourse = subject;
                                });
                                _emit(rows);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        color: context.c.muted,
      ),
    ),
  );
}

/// شعبة «مركّزة»: صفحة تُفتح من مركز الشعبة تُلفّ بهذا فتبدأ عليها بدل أن
/// يبحث المعلّم عن الشعبة نفسها مرة أخرى. الشاشات داخل الواجهة الرئيسية بلا
/// تركيز فتبقى كما هي.
class ClassFocus extends InheritedWidget {
  const ClassFocus({super.key, required this.group, required super.child});

  final String group;

  /// يُقرأ في `initState` أيضاً (بلا ارتباط)، فالتركيز لا يتغيّر بعد الفتح.
  static String? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ClassFocus>()?.group;

  @override
  bool updateShouldNotify(ClassFocus old) => group != old.group;
}
