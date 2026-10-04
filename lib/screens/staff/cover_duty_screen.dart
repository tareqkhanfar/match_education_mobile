import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/office_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import 'specialist_forms_screen.dart' show printFormHtml;

/// جدول الإشغال — المعلمون غير المشغولين في كل حصة من الأسبوع، مرتّبين حسب
/// قاعدة المدرسة (تُضبط من الويب)، مع عدد حصصهم في ذلك اليوم. يُقرأ من الجدول
/// الدراسي ولا يغيّر فيه شيئاً.
class CoverTableScreen extends StatefulWidget {
  const CoverTableScreen({super.key});

  @override
  State<CoverTableScreen> createState() => _CoverTableScreenState();
}

class _CoverTableScreenState extends State<CoverTableScreen> {
  late Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .coverOptions();
  Map<String, dynamic>? _table;
  bool _busy = false;
  int _day = 0;

  Future<void> _run(Future<Map<String, dynamic>> Function() op) async {
    setState(() => _busy = true);
    final res = await runAction(context, op);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) {
        _table = res;
        _day = 0;
      }
    });
  }

  Future<void> _openSaved(List<Map<String, dynamic>> saved) async {
    final id = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: L('النسخ المحفوظة', 'Saved copies').of(context)),
          for (final s in saved)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_rounded),
              title: Text(s.str('title')),
              subtitle: Text('${s.str('on')} · ${s.str('by')}'.bidi),
              onTap: () => Navigator.of(context).pop(s.str('id')),
            ),
        ],
      ),
    );
    if (id == null || !mounted) return;
    final api = context.read<Api>();
    await _run(() => api.savedCover(id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    return FutureBuilder<Map<String, dynamic>>(
      future: _options,
      builder: (context, snap) {
        final o = snap.data ?? const <String, dynamic>{};
        final saved = o.objs('saved');
        final labels = {
          for (final k in o.objs('sortKeys')) k.str('key'): k.str('label'),
        };
        final order = o.obj('rule').strs('order');
        final t = _table;
        final days = t?.objs('days') ?? const [];
        final periods = {
          for (final p in t?.objs('periods') ?? const <Map<String, dynamic>>[])
            p.integer('period'): p.str('label'),
        };
        final day = days.isEmpty ? null : days[_day.clamp(0, days.length - 1)];
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                ToolButton(
                  icon: Icons.auto_awesome_rounded,
                  label: L('توليد جدول الإشغال', 'Generate').of(context),
                  tone: Tone.primary,
                  onTap: _busy ? null : () => _run(api.generateCover),
                ),
                if (t != null && t.strOr('id') == null)
                  ToolButton(
                    icon: Icons.save_rounded,
                    label: L('حفظ نسخة', 'Save a copy').of(context),
                    tone: Tone.success,
                    onTap: () async {
                      final res = await runAction(
                        context,
                        api.saveCoverTable,
                        success: L('حُفظت نسخة', 'Saved').of(context),
                      );
                      if (res != null && mounted) {
                        setState(() => _options = api.coverOptions());
                      }
                    },
                  ),
                if (t != null)
                  ToolButton(
                    icon: Icons.print_rounded,
                    label: L('طباعة', 'Print').of(context),
                    tone: Tone.info,
                    onTap: () => printFormHtml(
                      context,
                      () => api.coverPrint(t.strOr('id')),
                    ),
                  ),
                if (saved.isNotEmpty)
                  ToolButton(
                    icon: Icons.history_rounded,
                    label:
                        '${L('النسخ المحفوظة', 'Saved').of(context)} (${saved.length})',
                    tone: Tone.muted,
                    onTap: () => _openSaved(saved),
                  ),
              ],
            ),
            if (order.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${L('الترتيب', 'Order').of(context)}: ${order.take(2).map((k) => labels[k] ?? k).join(L('، ثم ', ', then ').of(context))} · ${L('تُعدَّل القاعدة من الويب', 'The rule is set on the web').of(context)}',
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
            const SizedBox(height: 12),
            if (_busy)
              const Skeleton(height: 240, radius: 18)
            else if (t == null)
              EmptyState(
                icon: Icons.grid_view_rounded,
                title: L(
                  'اضغط «توليد جدول الإشغال»',
                  'Tap «Generate»',
                ).of(context),
                subtitle: L(
                  'لكل حصة من الأحد إلى الخميس: المعلمون غير المشغولين فيها، مع عدد حصصهم في اليوم.',
                  'For every period: the teachers who are free, with their lessons that day.',
                ).of(context),
              )
            else if (days.isEmpty)
              EmptyState(
                icon: Icons.grid_view_rounded,
                title: L(
                  'لا يوجد جدول دراسي أسبوعي',
                  'No weekly timetable',
                ).of(context),
              )
            else ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, d) in days.indexed)
                    ChoiceChip(
                      label: Text(d.str('label')),
                      selected: i == _day,
                      onSelected: (_) => setState(() => _day = i),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              for (final col in day!.objs('periods'))
                AppCard(
                  radius: 14,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${L('الحصة', 'Period').of(context)} ${periods[col.integer('period')] ?? col.integer('period')}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (col.objs('teachers').isEmpty)
                        Text('—', style: TextStyle(color: c.muted))
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final tch in col.objs('teachers'))
                              Pill(
                                '${tch.str('name')} · ${tch.integer('dayLoad')}',
                                tone: Tone.info,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// جدول المناوبة — برامج الاستراحات وآخر الدوام، تُكتب يدوياً ولا تمسّ
/// الجدول الدراسي.
class DutyRotaScreen extends StatefulWidget {
  const DutyRotaScreen({super.key});

  @override
  State<DutyRotaScreen> createState() => _DutyRotaScreenState();
}

class _DutyRotaScreenState extends State<DutyRotaScreen> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .dutyPrograms();

  void _reload() =>
      setState(() => _future = context.read<Api>().dutyPrograms());

  Future<void> _edit(
    Map<String, dynamic> data, [
    Map<String, dynamic>? p,
  ]) async {
    final saved = await pushPage<bool>(
      context,
      DutyProgramForm(data: data, program: p),
    );
    if (saved == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Skeleton(height: 220, radius: 18),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
            onRetry: _reload,
          );
        }
        final d = snap.data!;
        final programs = d.objs('programs');
        final days = d.objs('days');
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                ToolButton(
                  icon: Icons.add_rounded,
                  label: L('برنامج مناوبة جديد', 'New rota').of(context),
                  tone: Tone.primary,
                  onTap: () => _edit(d),
                ),
                if (programs.any((p) => p.flag('isActive')))
                  ToolButton(
                    icon: Icons.print_rounded,
                    label: L('طباعة الكل', 'Print all').of(context),
                    tone: Tone.info,
                    onTap: () => printFormHtml(context, () => api.dutyPrint()),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (programs.isEmpty)
              EmptyState(
                icon: Icons.shield_rounded,
                title: L(
                  'لا توجد برامج مناوبة بعد',
                  'No rotas yet',
                ).of(context),
                subtitle: L(
                  'برنامج لكل استراحة أو لآخر الدوام، ولكل يوم المناوبون وأماكنهم.',
                  'One per break or end of day: who stands where, each day.',
                ).of(context),
              ),
            for (final p in programs)
              AppCard(
                radius: 15,
                padding: const EdgeInsets.fromLTRB(13, 10, 6, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.str('title'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                        if (!p.flag('isActive'))
                          Pill(L('موقوف', 'Off').of(context), tone: Tone.muted),
                        IconButton(
                          tooltip: L('طباعة', 'Print').of(context),
                          icon: Icon(
                            Icons.print_rounded,
                            color: c.muted,
                            size: 20,
                          ),
                          onPressed: () => printFormHtml(
                            context,
                            () => api.dutyPrint(programs: [p.str('id')]),
                          ),
                        ),
                        IconButton(
                          tooltip: L('تعديل', 'Edit').of(context),
                          icon: Icon(
                            Icons.edit_rounded,
                            color: c.muted,
                            size: 20,
                          ),
                          onPressed: () => _edit(d, p),
                        ),
                        IconButton(
                          tooltip: L('حذف', 'Delete').of(context),
                          icon: Icon(
                            Icons.delete_rounded,
                            color: c.danger,
                            size: 20,
                          ),
                          onPressed: () async {
                            final ok = await confirmAction(
                              context,
                              title:
                                  '${L('حذف', 'Delete').of(context)} «${p.str('title')}»؟',
                              confirm: L('حذف', 'Delete').of(context),
                              danger: true,
                            );
                            if (!ok || !context.mounted) return;
                            final res = await runAction(
                              context,
                              () => api.deleteDutyProgram(p.str('id')),
                            );
                            if (res != null) _reload();
                          },
                        ),
                      ],
                    ),
                    if (p.str('periodLabel').isNotEmpty ||
                        p.str('fromTime').isNotEmpty)
                      Text(
                        [
                          p.str('periodLabel'),
                          if (p.str('fromTime').isNotEmpty)
                            '${p.str('fromTime')}${p.str('toTime').isEmpty ? '' : '–${p.str('toTime')}'}',
                        ].where((x) => x.isNotEmpty).join(' · ').bidi,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    const SizedBox(height: 6),
                    for (final day in days)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                day.str('label'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                [
                                  for (final e in p.objs('entries'))
                                    if (e.str('day') == day.str('key'))
                                      e.str('place').isEmpty
                                          ? e.str('name')
                                          : '${e.str('name')} (${e.str('place')})',
                                ].join('، ').ifEmpty('—'),
                                style: TextStyle(fontSize: 12, color: c.muted),
                              ),
                            ),
                          ],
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

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// برنامج مناوبة جديد أو تعديله: العنوان كما يُطبع، والفترة ووقتها، ولكل
/// يوم المناوبون وأماكنهم.
class DutyProgramForm extends StatefulWidget {
  const DutyProgramForm({super.key, required this.data, this.program});

  final Map<String, dynamic> data;
  final Map<String, dynamic>? program;

  @override
  State<DutyProgramForm> createState() => _DutyProgramFormState();
}

class _DutyProgramFormState extends State<DutyProgramForm> {
  late final _title = TextEditingController(
    text: widget.program?.str('title') ?? 'برنامج المناوبة ',
  );
  late final _label = TextEditingController(
    text: widget.program?.str('periodLabel') ?? '',
  );
  late String _from = widget.program?.str('fromTime') ?? '';
  late String _to = widget.program?.str('toTime') ?? '';
  late bool _active = widget.program?.flag('isActive') ?? true;
  late final Map<String, List<(TextEditingController, TextEditingController)>>
  _rows = {
    for (final d in widget.data.objs('days'))
      d.str('key'): [
        for (final e
            in widget.program?.objs('entries') ??
                const <Map<String, dynamic>>[])
          if (e.str('day') == d.str('key'))
            (
              TextEditingController(text: e.str('name')),
              TextEditingController(text: e.str('place')),
            ),
      ],
  };
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _label.dispose();
    for (final list in _rows.values) {
      for (final (a, b) in list) {
        a.dispose();
        b.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _time(bool from) async {
    final current = (from ? _from : _to).split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(current.first) ?? 10,
        minute: current.length > 1 ? int.tryParse(current[1]) ?? 0 : 0,
      ),
    );
    if (t == null) return;
    final v =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => from ? _from = v : _to = v);
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    final byName = {
      for (final i in widget.data.objs('instructors'))
        i.str('name'): i.str('id'),
    };
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveDutyProgram({
        if (widget.program != null) 'id': widget.program!.str('id'),
        'title': _title.text.trim(),
        'periodLabel': _label.text.trim(),
        'fromTime': _from,
        'toTime': _to,
        'isActive': _active ? 1 : 0,
        'entries': [
          for (final e in _rows.entries)
            for (final (name, place) in e.value)
              if (name.text.trim().isNotEmpty)
                {
                  'day': e.key,
                  'teacher': byName[name.text.trim()] ?? '',
                  'name': name.text.trim(),
                  'place': place.text.trim(),
                },
        ],
      }),
      success: L('تم حفظ البرنامج', 'Saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final names = [
      for (final i in widget.data.objs('instructors')) i.str('name'),
    ];
    return TeacherPage(
      title: widget.program == null
          ? L('برنامج مناوبة جديد', 'New rota').of(context)
          : L('تعديل البرنامج', 'Edit rota').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.save_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        children: [
          FieldLabel(
            L(
              'عنوان البرنامج (يُطبع كما هو)',
              'Title (printed as is)',
            ).of(context),
            required: true,
          ),
          AppTextField(controller: _title),
          FieldLabel(L('الفترة', 'Period').of(context)),
          AppTextField(
            controller: _label,
            hint: L(
              'الاستراحة الأولى / آخر الدوام',
              'First break / end of day',
            ).of(context),
          ),
          Row(
            children: [
              Expanded(
                child: PickerBox(
                  icon: Icons.schedule_rounded,
                  text: _from.isEmpty ? L('من', 'From').of(context) : _from,
                  placeholder: _from.isEmpty,
                  onTap: () => _time(true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PickerBox(
                  icon: Icons.schedule_rounded,
                  text: _to.isEmpty ? L('إلى', 'To').of(context) : _to,
                  placeholder: _to.isEmpty,
                  onTap: () => _time(false),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _active,
            onChanged: (v) => setState(() => _active = v),
            title: Text(L('البرنامج فعّال', 'Active').of(context)),
          ),
          for (final day in widget.data.objs('days')) ...[
            SectionLabel(
              day.str('label'),
              trailing: TextButton.icon(
                onPressed: () => setState(
                  () => _rows[day.str('key')]!.add((
                    TextEditingController(),
                    TextEditingController(),
                  )),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(L('مناوب', 'Add').of(context)),
              ),
            ),
            for (final (i, (name, place)) in _rows[day.str('key')]!.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Autocomplete<String>(
                        initialValue: name.value,
                        optionsBuilder: (v) => v.text.trim().isEmpty
                            ? const Iterable<String>.empty()
                            : names.where((n) => n.contains(v.text.trim())),
                        onSelected: (v) => name.text = v,
                        fieldViewBuilder: (context, ctrl, focus, onSubmit) {
                          ctrl.addListener(() => name.text = ctrl.text);
                          return TextField(
                            controller: ctrl,
                            focusNode: focus,
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: L(
                                'اسم المعلم/ة',
                                'Teacher',
                              ).of(context),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: place,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: L('مكان المناوبة', 'Post').of(context),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: c.muted, size: 18),
                      onPressed: () => setState(() {
                        final removed = _rows[day.str('key')]!.removeAt(i);
                        removed.$1.dispose();
                        removed.$2.dispose();
                      }),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
