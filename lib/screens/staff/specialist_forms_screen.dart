import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' hide Text;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/client.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show isBackOffice;
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension FormsApi on Api {
  Future<Map<String, dynamic>> formCategories() async =>
      asMap(await client.get<dynamic>('forms.categories'));

  Future<Map<String, dynamic>> formTemplates(String category) async => asMap(
    await client.get<dynamic>('forms.list_templates', {'category': category}),
  );

  Future<Map<String, dynamic>> formTemplate(String template) async => asMap(
    await client.get<dynamic>('forms.get_template', {'template': template}),
  );

  /// الطلاب الذين ينطبق عليهم النموذج، أو تلاميذ شعبة.
  Future<Map<String, dynamic>> formStudents({
    String search = '',
    String? template,
    String? group,
  }) async => asMap(
    await client.get<dynamic>('forms.students', {
      'search': search,
      'limit': 200,
      'template': ?template,
      'group': ?group,
    }),
  );

  Future<Map<String, dynamic>> formEntries(String category) async => asMap(
    await client.get<dynamic>('forms.list_entries', {
      'category': category,
      'limit': 100,
    }),
  );

  Future<Map<String, dynamic>> formEntry(String entry) async =>
      asMap(await client.get<dynamic>('forms.get_entry', {'entry': entry}));

  Future<Map<String, dynamic>> saveFormEntry(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('forms.save_entry', {'payload': payload}),
  );

  /// الإدارة فقط.
  Future<void> deleteFormEntry(String entry) =>
      client.post<dynamic>('forms.delete_entry', {'entry': entry});

  /// `{html, title}` — النموذج المعبّأ جاهزاً للطباعة.
  Future<Map<String, dynamic>> printFormEntry(String entry) async =>
      asMap(await client.get<dynamic>('forms.print_entry', {'entry': entry}));

  /// النموذج فارغاً بخطوط منقّطة، ليُطبع ويُعبّأ باليد.
  Future<Map<String, dynamic>> printBlankForm(String template) async => asMap(
    await client.get<dynamic>('forms.print_blank', {'template': template}),
  );
}

const _categoryIcons = {
  'nursing': Icons.medical_services_rounded,
  'counselling': Icons.psychology_rounded,
  'special_needs': Icons.accessible_rounded,
  'learning_difficulties': Icons.menu_book_rounded,
  'speech_language': Icons.record_voice_over_rounded,
  'school': Icons.school_rounded,
};

const _categoryEn = {
  'nursing': 'Nursing',
  'counselling': 'Counselling',
  'special_needs': 'Special needs',
  'learning_difficulties': 'Learning difficulties',
  'speech_language': 'Speech and language',
  'school': 'School forms',
};

String _categoryLabel(BuildContext context, String key, String ar) =>
    Strings.of(context).isArabic ? ar : (_categoryEn[key] ?? ar);

/// يطبع HTML النموذج عبر نافذة الطباعة في الجهاز (تحويله إلى PDF يتمّ في
/// WebView الجهاز نفسه، فيبقى التصميم كما صُمّم للطابعة).
Future<void> printFormHtml(
  BuildContext context,
  Future<Map<String, dynamic>> Function() fetch,
) async {
  final s = Strings.of(context);
  try {
    final res = await fetch();
    final html = res.str('html');
    if (html.isEmpty) {
      if (context.mounted) {
        showAppToast(
          context,
          serverMessage(context, res) ??
              L('تعذّرت الطباعة', 'Could not print').of(context),
        );
      }
      return;
    }
    await Printing.layoutPdf(
      name: res.str('title', 'form'),
      // convertHtml هي الطريقة الوحيدة في الحزمة لتحويل HTML بمحرّك WebView
      // الجهاز (فيبقى تصميم الطباعة كما صُمّم). مُعلَّمة «قديمة» لا محذوفة،
      // والنسخة مثبّتة في pubspec.
      // ignore: deprecated_member_use
      onLayout: (format) => Printing.convertHtml(format: format, html: html),
    );
  } on ApiError catch (e) {
    if (context.mounted) showAppToast(context, e.displayIn(s.isArabic));
  } catch (_) {
    if (context.mounted) {
      showAppToast(context, L('تعذّرت الطباعة', 'Could not print').of(context));
    }
  }
}

/// الملفات التخصصية: التمريض، الإرشاد، الاحتياجات الخاصة، صعوبات التعلم،
/// النطق واللغة — كل ملف بعدد نماذجه.
class SpecialistFormsHub extends StatefulWidget {
  const SpecialistFormsHub({super.key});

  @override
  State<SpecialistFormsHub> createState() => _SpecialistFormsHubState();
}

class _SpecialistFormsHubState extends State<SpecialistFormsHub> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .formCategories();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
            onRetry: () => setState(() {
              _future = context.read<Api>().formCategories();
            }),
          );
        }
        final cats = snap.data!.objs('categories');
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            for (final cat in cats)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => pushPage<void>(
                    context,
                    SpecialistFormsScreen(
                      category: cat.str('key'),
                      label: _categoryLabel(
                        context,
                        cat.str('key'),
                        cat.str('label'),
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _categoryIcons[cat.str('key')] ??
                              Icons.description_rounded,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _categoryLabel(
                                context,
                                cat.str('key'),
                                cat.str('label'),
                              ),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            Text(
                              L(
                                '${cat.integer('forms')} نموذج',
                                '${cat.integer('forms')} forms',
                              ).of(context),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// ملف واحد: تعبئة نموذج لطالب أو لشعبة أو عام، والنماذج المعبّأة وطباعتها.
class SpecialistFormsScreen extends StatefulWidget {
  const SpecialistFormsScreen({
    super.key,
    required this.category,
    required this.label,
  });

  final String category;
  final String label;

  @override
  State<SpecialistFormsScreen> createState() => _SpecialistFormsScreenState();
}

class _SpecialistFormsScreenState extends State<SpecialistFormsScreen> {
  late Future<Map<String, dynamic>> _templates = _loadTemplates();
  late Future<Map<String, dynamic>> _entries = _loadEntries();
  int _tab = 0;

  // التعبئة
  String? _templateName;
  Future<Map<String, dynamic>>? _template;
  Map<String, dynamic>? _student; // {id, name, group}
  String? _section;
  Future<Map<String, dynamic>>? _sectionPupils;
  final Map<String, String> _values = {};
  final Map<String, TextEditingController> _fields = {};
  final _notes = TextEditingController();
  String? _entryName;
  String _studentSearch = '';
  Timer? _debounce;
  bool _saving = false;

  Future<Map<String, dynamic>> _loadTemplates() =>
      context.read<Api>().formTemplates(widget.category);
  Future<Map<String, dynamic>> _loadEntries() =>
      context.read<Api>().formEntries(widget.category);

  @override
  void dispose() {
    _debounce?.cancel();
    _notes.dispose();
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _clearValues() {
    _values.clear();
    for (final f in _fields.values) {
      f.dispose();
    }
    _fields.clear();
  }

  void _pickTemplate(String name) {
    setState(() {
      _templateName = name;
      _template = context.read<Api>().formTemplate(name);
      _student = null;
      _section = null;
      _sectionPupils = null;
      _entryName = null;
      _notes.clear();
      _clearValues();
    });
  }

  void _pickSection(String group) {
    setState(() {
      _section = group;
      _sectionPupils = context.read<Api>().formStudents(group: group);
      // جدول الطلاب يُبنى من تلاميذ الشعبة الجديدة.
      _values.removeWhere((k, v) => v.startsWith('[{"student"'));
    });
  }

  void _newCopy() => setState(() {
    _entryName = null;
    _student = null;
    _section = null;
    _sectionPupils = null;
    _notes.clear();
    _clearValues();
  });

  Future<void> _openEntry(String entry) async {
    final api = context.read<Api>();
    final e = await runAction(context, () => api.formEntry(entry));
    if (e == null || !mounted) return;
    setState(() {
      _tab = 0;
      _templateName = e.str('template');
      _template = api.formTemplate(e.str('template'));
      _entryName = e.str('name');
      _clearValues();
      for (final v in e.obj('values').entries) {
        _values[v.key] = '${v.value ?? ''}';
      }
      _notes.text = e.str('notes');
      _student = e.strOr('student') == null
          ? null
          : {
              'id': e.str('student'),
              'name': e.str('studentName'),
              'group': e.strOr('studentGroup'),
            };
      _section = e.strOr('student') == null ? e.strOr('studentGroup') : null;
      _sectionPupils = _section == null
          ? null
          : api.formStudents(group: _section);
    });
  }

  Future<void> _save(Map<String, dynamic> template, bool complete) async {
    final entryFor = template.str('entryFor', 'Student');
    if (entryFor == 'Student' && _student == null) {
      showAppToast(context, L('اختر الطالب', 'Pick the pupil').of(context));
      return;
    }
    if (entryFor == 'Section' && _section == null) {
      showAppToast(context, L('اختر الشعبة', 'Pick the section').of(context));
      return;
    }
    final payload = {
      'name': ?_entryName,
      'template': _templateName,
      if (entryFor == 'Student') 'student': _student!['id'],
      'studentGroup': switch (entryFor) {
        'Student' => _student!['group'],
        'Section' => _section,
        _ => null,
      },
      'status': complete ? 'مكتمل' : 'مسودة',
      'values': Map<String, String>.from(_values),
      'notes': _notes.text,
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveFormEntry(payload),
      success: complete
          ? L('تم حفظ النموذج مكتملاً', 'Saved as complete').of(context)
          : L('حُفظ كمسودة', 'Saved as a draft').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) {
        _entryName = res.str('name', _entryName ?? '');
        _entries = _loadEntries();
      }
    });
  }

  Future<void> _deleteEntry(Map<String, dynamic> e) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف هذا النموذج المعبّأ؟',
        'Delete this filled form?',
      ).of(context),
      body:
          '${e.str('templateTitle')} — ${e.str('studentName', e.str('studentGroupLabel'))}',
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(context, () async {
      await api.deleteFormEntry(e.str('name'));
      return true;
    }, success: L('تم الحذف', 'Deleted').of(context));
    if (done == true && mounted) {
      setState(() {
        _entries = _loadEntries();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.label,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _templates,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
              onRetry: () => setState(() {
                _templates = _loadTemplates();
              }),
            );
          }
          final meta = snap.data!;
          final backOffice = isBackOffice(context.read<AppState>().role);
          final mayFill = backOffice || meta.flag('teachersMayFill');
          final tabs = [
            if (mayFill) (0, L('تعبئة نموذج', 'Fill in')),
            (1, L('النماذج المعبّأة', 'Filled forms')),
          ];
          if (!mayFill && _tab == 0) _tab = 1;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    for (final (i, (key, label)) in tabs.indexed) ...[
                      if (i > 0) const SizedBox(width: 7),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _tab == key ? c.primarySoft : c.card,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: _tab == key ? c.primary : c.border,
                              ),
                            ),
                            child: Text(
                              label.of(context),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _tab == key ? c.primary : c.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: _tab == 0
                    ? _fillTab(meta.objs('templates'))
                    : _recordsTab(backOffice),
              ),
            ],
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------- التعبئة

  Widget _fillTab(List<Map<String, dynamic>> templates) {
    final c = context.c;
    final active = templates.where((t) => t.integer('isActive') == 1).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        if (_entryName != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: _newCopy,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(L('نسخة جديدة', 'New copy').of(context)),
            ),
          ),
        FieldLabel(L('النموذج', 'Form').of(context)),
        if (active.isEmpty)
          Text(
            L(
              'لا توجد نماذج مفعّلة في هذا القسم — راجع الإدارة.',
              'No active forms in this file — ask the office.',
            ).of(context),
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
        for (final t in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              onTap: () => _pickTemplate(t.str('name')),
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              borderColor: _templateName == t.str('name') ? c.primary : null,
              color: _templateName == t.str('name') ? c.primarySoft : null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.str('title'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                        Text(
                          switch (t.str('entryFor', 'Student')) {
                            'Section' => L(
                              'لشعبة كاملة',
                              'For a whole section',
                            ),
                            'General' => L('عام — لا يخصّ طالباً', 'General'),
                            _ => L('لطالب', 'For a pupil'),
                          }.of(context),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: L('طباعة فارغ', 'Print blank').of(context),
                    onPressed: () => printFormHtml(
                      context,
                      () => context.read<Api>().printBlankForm(t.str('name')),
                    ),
                    icon: Icon(Icons.print_outlined, color: c.muted, size: 20),
                  ),
                ],
              ),
            ),
          ),
        if (_template != null)
          FutureBuilder<Map<String, dynamic>>(
            key: ValueKey(_templateName),
            future: _template,
            builder: (context, ts) {
              if (ts.connectionState == ConnectionState.waiting) {
                return const Skeleton(height: 160, radius: 18);
              }
              if (ts.hasError) {
                return ErrorView(
                  error: ts.error,
                  title: L(
                    'تعذّر تحميل النموذج',
                    'Could not load the form',
                  ).of(context),
                );
              }
              return _form(ts.data!);
            },
          ),
      ],
    );
  }

  Widget _form(Map<String, dynamic> template) {
    final c = context.c;
    final entryFor = template.str('entryFor', 'Student');
    final fields = template.objs('fields');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (entryFor == 'Student') ..._studentPicker(),
        if (entryFor == 'Section') _sectionPicker(),
        const SizedBox(height: 6),
        FutureBuilder<Map<String, dynamic>>(
          future: _sectionPupils,
          builder: (context, ps) {
            final pupils = ps.data?.objs('students');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final f in fields) _fieldBlock(f, pupils)],
            );
          },
        ),
        FieldLabel(L('ملاحظات', 'Notes').of(context)),
        AppTextField(controller: _notes, lines: 3),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : () => _save(template, false),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(L('حفظ مسودة', 'Save draft').of(context)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: L('حفظ مكتملاً', 'Save as complete').of(context),
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: () => _save(template, true),
              ),
            ),
          ],
        ),
        if (_entryName != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => printFormHtml(
              context,
              () => context.read<Api>().printFormEntry(_entryName!),
            ),
            icon: const Icon(Icons.print_rounded, size: 18),
            label: Text(L('طباعة', 'Print').of(context)),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              L(
                'احفظ النموذج أولاً ثم اطبعه.',
                'Save the form first, then print it.',
              ).of(context),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ),
      ],
    );
  }

  List<Widget> _studentPicker() {
    final c = context.c;
    if (_student != null) {
      return [
        FieldLabel(L('الطالب', 'Pupil').of(context), required: true),
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${_student!['name']}',
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                ),
              ),
              if (_entryName == null)
                TextButton(
                  onPressed: () => setState(() => _student = null),
                  child: Text(L('تغيير', 'Change').of(context)),
                ),
            ],
          ),
        ),
      ];
    }
    return [
      FieldLabel(L('الطالب', 'Pupil').of(context), required: true),
      AppTextField(
        dense: true,
        hint: L('ابحث بالاسم…', 'Search by name…').of(context),
        onChanged: (v) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 400), () {
            if (mounted) setState(() => _studentSearch = v.trim());
          });
        },
      ),
      const SizedBox(height: 6),
      FutureBuilder<Map<String, dynamic>>(
        key: ValueKey('$_templateName|$_studentSearch'),
        future: context.read<Api>().formStudents(
          search: _studentSearch,
          template: _templateName,
        ),
        builder: (context, ss) {
          if (ss.connectionState == ConnectionState.waiting) {
            return const Skeleton(height: 48, radius: 12);
          }
          final list = ss.data?.objs('students') ?? const [];
          // School forms are filled for any pupil; the others only for the
          // pupils the office listed under «الطلاب الخاضعون».
          final open = ss.data?['openToAll'] == true;
          if (list.isEmpty) {
            return Text(
              (open
                      ? L(
                          'لا نتائج — ابحث باسم آخر أو برقم الطالب.',
                          'No match — try another name or number.',
                        )
                      : L(
                          'لا طلاب ينطبق عليهم هذا النموذج — تحدّدهم الإدارة من «الطلاب الخاضعون».',
                          'This form applies to no pupils yet — the office sets them.',
                        ))
                  .of(context),
              style: TextStyle(fontSize: 12, color: c.muted),
            );
          }
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final st in list)
                ActionChip(
                  label: Text(st.str('name')),
                  onPressed: () => setState(
                    () => _student = {
                      'id': st.str('id'),
                      'name': st.str('name'),
                      'group': st.strOr('group'),
                    },
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }

  Widget _sectionPicker() => FutureBuilder<List<Map<String, dynamic>>>(
    future: context.read<Api>().teacherClasses(),
    builder: (context, gs) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(L('الشعبة', 'Section').of(context), required: true),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final g in gs.data ?? const <Map<String, dynamic>>[])
              ChoiceChip(
                label: Text(g.str('student_group_name', g.str('name'))),
                selected: _section == g.str('name'),
                onSelected: _entryName != null
                    ? null
                    : (_) => _pickSection(g.str('name')),
              ),
          ],
        ),
      ],
    ),
  );

  TextEditingController _field(String name) => _fields.putIfAbsent(
    name,
    () => TextEditingController(text: _values[name] ?? ''),
  );

  Widget _fieldBlock(
    Map<String, dynamic> f,
    List<Map<String, dynamic>>? pupils,
  ) {
    final c = context.c;
    final type = f.str('fieldtype');
    final name = f.str('fieldname');
    if (type == 'Section' || type == 'Heading') {
      return Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Text(
          f.str('label'),
          style: TextStyle(
            fontSize: type == 'Section' ? 15 : 13.5,
            fontWeight: FontWeight.w800,
            color: c.primary,
          ),
        ),
      );
    }
    if (type == 'Text Block') {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (f.str('label').isNotEmpty)
                Text(
                  f.str('label'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              Text(
                f.str('options'),
                style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(f.str('label'), required: f.integer('reqd') == 1),
        FormFieldInput(
          field: f,
          value: _values[name] ?? f.str('default'),
          controller:
              const {'Data', 'Long Text', 'Number', 'Attach'}.contains(type)
              ? _field(name)
              : null,
          pupils: pupils,
          onChanged: (v) => setState(() => _values[name] = v),
        ),
        if (f.str('description').isNotEmpty &&
            type != 'Long Text' &&
            type != 'Data')
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              f.str('description'),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ المعبّأة

  Widget _recordsTab(bool backOffice) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _entries,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
            onRetry: () => setState(() {
              _entries = _loadEntries();
            }),
          );
        }
        final entries = snap.data!.objs('entries');
        if (entries.isEmpty) {
          return EmptyState(
            icon: Icons.inventory_2_outlined,
            title: L('لا نماذج معبّأة بعد', 'No filled forms yet').of(context),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  onTap: () => _openEntry(e.str('name')),
                  padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.str('templateTitle'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            Text(
                              [
                                e.str(
                                  'studentName',
                                  e.str(
                                    'studentGroupLabel',
                                    e.str('studentGroup'),
                                  ),
                                ),
                                if (e.str('filledOn').length >= 10)
                                  e.str('filledOn').substring(0, 10),
                                e.str('filledBy'),
                              ].where((x) => x.isNotEmpty).join(' · ').bidi,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      Pill(
                        e.str('status') == 'مكتمل'
                            ? L('مكتمل', 'Complete').of(context)
                            : L('مسودة', 'Draft').of(context),
                        tone: e.str('status') == 'مكتمل'
                            ? Tone.success
                            : Tone.warm,
                      ),
                      IconButton(
                        tooltip: L('طباعة', 'Print').of(context),
                        onPressed: () => printFormHtml(
                          context,
                          () =>
                              context.read<Api>().printFormEntry(e.str('name')),
                        ),
                        icon: Icon(
                          Icons.print_rounded,
                          color: c.muted,
                          size: 19,
                        ),
                      ),
                      if (backOffice)
                        IconButton(
                          tooltip: L('حذف', 'Delete').of(context),
                          onPressed: () => _deleteEntry(e),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: c.danger,
                            size: 19,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// -------------------------------------------------------------- الحقول

List<String> _lines(String options) => options
    .split('\n')
    .map((o) => o.trim())
    .where((o) => o.isNotEmpty)
    .toList();

List<Map<String, String>> _tableRows(String value) {
  if (value.isEmpty) return [];
  try {
    final parsed = jsonDecode(value);
    if (parsed is! List) return [];
    return [
      for (final r in parsed)
        if (r is Map)
          {for (final e in r.entries) '${e.key}': '${e.value ?? ''}'},
    ];
  } catch (_) {
    return [];
  }
}

/// «الوضع السلوكي: ممتاز|جيد» عمود خيارات؛ والعنوان وحده عمود كتابة.
List<(String, List<String>)> studentColumns(String options) => [
  for (final line in _lines(options))
    () {
      final at = line.indexOf(':');
      if (at > 0) {
        final choices = line
            .substring(at + 1)
            .split('|')
            .map((c) => c.trim())
            .where((c) => c.isNotEmpty)
            .toList();
        if (choices.isNotEmpty) {
          return (line.substring(0, at).trim(), choices);
        }
      }
      return (line.replaceAll(RegExp(r':$'), '').trim(), <String>[]);
    }(),
];

/// إدخال حقل واحد بحسب نوعه، والقيمة نصّ دائماً كما يخزّنها الخادم.
class FormFieldInput extends StatelessWidget {
  const FormFieldInput({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    this.controller,
    this.pupils,
  });

  final Map<String, dynamic> field;
  final String value;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  /// تلاميذ الشعبة، لـ«جدول طلاب».
  final List<Map<String, dynamic>>? pupils;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final options = _lines(field.str('options'));
    switch (field.str('fieldtype')) {
      case 'Long Text':
        return AppTextField(
          controller: controller,
          lines: 4,
          hint: field.strOr('description'),
          onChanged: onChanged,
        );
      case 'Number':
        return AppTextField(
          controller: controller,
          number: true,
          onChanged: onChanged,
        );
      case 'Date':
        return PickerBox(
          icon: Icons.event_rounded,
          text: value.isEmpty
              ? L('اختر التاريخ', 'Pick a date').of(context)
              : value,
          placeholder: value.isEmpty,
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(value) ?? now,
              firstDate: DateTime(now.year - 20),
              lastDate: DateTime(now.year + 5),
            );
            if (d != null) onChanged(isoDate(d));
          },
        );
      case 'Time':
        return PickerBox(
          icon: Icons.schedule_rounded,
          text: value.isEmpty
              ? L('اختر الوقت', 'Pick a time').of(context)
              : value,
          placeholder: value.isEmpty,
          onTap: () async {
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.now(),
            );
            if (t != null) onChanged(isoTime(t).substring(0, 5));
          },
        );
      case 'Datetime':
        return PickerBox(
          icon: Icons.event_available_rounded,
          text: value.isEmpty
              ? L('اختر التاريخ والوقت', 'Pick date and time').of(context)
              : value,
          placeholder: value.isEmpty,
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(value.split(' ').first) ?? now,
              firstDate: DateTime(now.year - 20),
              lastDate: DateTime(now.year + 5),
            );
            if (d == null || !context.mounted) return;
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.now(),
            );
            if (t != null) {
              onChanged('${isoDate(d)} ${isoTime(t).substring(0, 5)}');
            }
          },
        );
      case 'Select':
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final o in options)
              ChoiceChip(
                label: Text(o),
                selected: value == o,
                onSelected: (_) => onChanged(value == o ? '' : o),
              ),
          ],
        );
      case 'Multi Select':
        final chosen = value.isEmpty
            ? <String>[]
            : value.split('، ').where((x) => x.isNotEmpty).toList();
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final o in options)
              FilterChip(
                label: Text(o),
                selected: chosen.contains(o),
                onSelected: (on) => onChanged(
                  (on ? [...chosen, o] : chosen.where((x) => x != o)).join(
                    '، ',
                  ),
                ),
              ),
          ],
        );
      case 'Checkbox':
        return Row(
          children: [
            Switch(
              value: value == '1',
              onChanged: (v) => onChanged(v ? '1' : '0'),
            ),
            const SizedBox(width: 6),
            Text(
              value == '1'
                  ? L('نعم', 'Yes').of(context)
                  : L('لا', 'No').of(context),
              style: TextStyle(color: c.fg),
            ),
          ],
        );
      case 'Rating':
        final n = int.tryParse(value) ?? 0;
        return Row(
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '$i',
                onPressed: () => onChanged('${n == i ? 0 : i}'),
                icon: Icon(
                  i <= n ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: i <= n ? c.warm : c.muted,
                ),
              ),
            Text('$n/5', style: TextStyle(fontSize: 12, color: c.muted)),
          ],
        );
      case 'Table':
        return _TableInput(
          columns: options.isEmpty ? ['العمود الأول'] : options,
          value: value,
          onChanged: onChanged,
        );
      case 'Student Table':
        return _StudentTableInput(
          columns: studentColumns(field.str('options')),
          value: value,
          pupils: pupils,
          onChanged: onChanged,
        );
      default:
        return AppTextField(
          controller: controller,
          hint: field.strOr('description'),
          onChanged: onChanged,
        );
    }
  }
}

class _TableInput extends StatelessWidget {
  const _TableInput({
    required this.columns,
    required this.value,
    required this.onChanged,
  });

  final List<String> columns;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final rows = _tableRows(value);
    void write(List<Map<String, String>> next) => onChanged(jsonEncode(next));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              decoration: BoxDecoration(
                border: Border.all(color: c.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        for (final col in columns)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: AppTextField(
                              key: ValueKey('$i|$col|${rows.length}'),
                              initialValue: row[col] ?? '',
                              dense: true,
                              hint: col,
                              onChanged: (v) => write([
                                for (final (j, r) in rows.indexed)
                                  j == i ? {...r, col: v} : r,
                              ]),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: L('حذف الصف', 'Remove row').of(context),
                    onPressed: () => write([
                      for (final (j, r) in rows.indexed)
                        if (j != i) r,
                    ]),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: c.danger,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => write([
              ...rows,
              {for (final col in columns) col: ''},
            ]),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(L('إضافة صف', 'Add row').of(context)),
          ),
        ),
      ],
    );
  }
}

/// جدول طلاب: صف لكل تلميذ في الشعبة، وأعمدة اختيار أو كتابة.
class _StudentTableInput extends StatelessWidget {
  const _StudentTableInput({
    required this.columns,
    required this.value,
    required this.pupils,
    required this.onChanged,
  });

  final List<(String, List<String>)> columns;
  final String value;
  final List<Map<String, dynamic>>? pupils;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    var rows = _tableRows(value);
    // نسخة جديدة تبدأ بتلاميذ الشعبة مدرجين.
    if (rows.isEmpty && (pupils?.isNotEmpty ?? false)) {
      rows = [
        for (final p in pupils!)
          {'student': p.str('id'), 'name': p.str('name')},
      ];
    }
    if (rows.isEmpty) {
      return Text(
        pupils == null
            ? L(
                'اختر الشعبة أولاً — يُملأ الجدول بطلابها تلقائياً.',
                'Pick the section first — its pupils fill the table.',
              ).of(context)
            : L(
                'لا يوجد طلاب في هذه الشعبة.',
                'No pupils in this section.',
              ).of(context),
        style: TextStyle(fontSize: 12, color: c.muted),
      );
    }
    void write(List<Map<String, String>> next) => onChanged(jsonEncode(next));
    return Column(
      children: [
        for (final (i, row) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: c.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${i + 1}. ${row['name'] ?? ''}',
                    style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                  ),
                  for (final (title, choices) in columns) ...[
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                    const SizedBox(height: 3),
                    if (choices.isNotEmpty)
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          for (final o in choices)
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                o,
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: row[title] == o,
                              onSelected: (_) => write([
                                for (final (j, r) in rows.indexed)
                                  j == i
                                      ? {...r, title: r[title] == o ? '' : o}
                                      : r,
                              ]),
                            ),
                        ],
                      )
                    else
                      AppTextField(
                        key: ValueKey('${row['student']}|$title'),
                        initialValue: row[title] ?? '',
                        dense: true,
                        onChanged: (v) => write([
                          for (final (j, r) in rows.indexed)
                            j == i ? {...r, title: v} : r,
                        ]),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
