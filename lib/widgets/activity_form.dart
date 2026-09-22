import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import 'kit.dart';

/// نموذج نشاط جديد.
///
/// ما يُعرض من خيارات يأتي من الخادم: المعلّم يرى شعبه وصفوفه فقط ولا يُعرض
/// عليه «المدرسة كاملة»، والإدارة ترى كل شيء — والخادم يرفض غير ذلك أصلاً،
/// فالنموذج لا يعد بما لن يُقبل.
///
/// يُعيد `true` بعد الحفظ.
Future<bool?> showActivityForm(BuildContext context) =>
    showAppSheet<bool>(context, child: const _ActivityForm());

class _ActivityForm extends StatefulWidget {
  const _ActivityForm();

  @override
  State<_ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends State<_ActivityForm> {
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .activityFormOptions();

  final _title = TextEditingController();
  final _place = TextEditingController();
  final _details = TextEditingController();
  final _capacity = TextEditingController(text: '0');

  String _type = 'Trip';
  String? _audience;
  String? _group;
  String? _program;
  DateTime? _date;
  TimeOfDay? _from;
  TimeOfDay? _to;
  bool _open = true;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _details.dispose();
    _capacity.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _hm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime(bool from) async {
    final t = await showTimePicker(
      context: context,
      initialTime: (from ? _from : _to) ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (t != null) setState(() => from ? _from = t : _to = t);
  }

  Future<void> _save(String audience) async {
    final s = Strings.of(context);
    if (_title.text.trim().isEmpty) {
      showAppToast(context, s.activityNeedsTitle);
      return;
    }
    if (_date == null) {
      showAppToast(context, s.activityNeedsDate);
      return;
    }
    if ((audience == 'Student Group' && _group == null) ||
        (audience == 'Program' && _program == null)) {
      showAppToast(context, s.activityNeedsTarget);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<Api>().saveActivity({
        'title': _title.text.trim(),
        'activity_type': _type,
        'status': _open ? 'Open' : 'Planned',
        'start_date': _iso(_date!),
        'end_date': _iso(_date!),
        if (_from != null) 'from_time': _hm(_from!),
        if (_to != null) 'to_time': _hm(_to!),
        'location': _place.text.trim(),
        'target_audience': audience,
        'student_group': audience == 'Student Group' ? _group : null,
        'program': audience == 'Program' ? _program : null,
        'capacity': int.tryParse(_capacity.text.trim()) ?? 0,
        'description': _details.text.trim().isEmpty
            ? null
            : '<p>${_details.text.trim()}</p>',
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.activitySaved);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _options,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, title: s.newActivity);
          }
          final o = snapshot.data ?? const {};
          final types = ((o['types'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
          final groups = ((o['groups'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
          final programs = ((o['programs'] as List?) ?? const [])
              .cast<String>();
          final audiences =
              ((o['audiences'] as List?) ??
                      const ['All', 'Program', 'Student Group'])
                  .cast<String>();
          final audience = _audience ?? audiences.last;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(title: s.newActivity),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _label(c, s.activityTitleLabel),
                    _field(c, _title, s.activityTitleLabel),
                    const SizedBox(height: 12),
                    _label(c, s.activityKind),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final t in types)
                          ChoiceChip(
                            label: Text(t['label'] as String? ?? ''),
                            selected: _type == t['code'],
                            onSelected: (_) =>
                                setState(() => _type = t['code'] as String),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _label(c, s.activityDate),
                    Row(
                      children: [
                        Expanded(
                          child: _pickerBox(
                            c,
                            icon: Icons.event_rounded,
                            text: _date == null ? s.activityDate : _iso(_date!),
                            onTap: _pickDate,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _pickerBox(
                            c,
                            icon: Icons.schedule_rounded,
                            text: _from == null ? s.activityFrom : _hm(_from!),
                            onTap: () => _pickTime(true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _pickerBox(
                            c,
                            icon: Icons.schedule_rounded,
                            text: _to == null ? s.activityTo : _hm(_to!),
                            onTap: () => _pickTime(false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _label(c, s.activityPlace),
                    _field(c, _place, s.activityPlace),
                    const SizedBox(height: 12),
                    _label(c, s.activityOpenTo),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final a in audiences)
                          ChoiceChip(
                            label: Text(switch (a) {
                              'All' => s.activityWholeSchool,
                              'Program' => s.activityOneGrade,
                              _ => s.activityOneSection,
                            }),
                            selected: audience == a,
                            onSelected: (_) => setState(() => _audience = a),
                          ),
                      ],
                    ),
                    if (audience == 'Student Group') ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final g in groups)
                            ChoiceChip(
                              label: Text(g['name'] as String? ?? ''),
                              selected: _group == g['id'],
                              onSelected: (_) =>
                                  setState(() => _group = g['id'] as String),
                            ),
                        ],
                      ),
                    ],
                    if (audience == 'Program') ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final p in programs)
                            ChoiceChip(
                              label: Text(p),
                              selected: _program == p,
                              onSelected: (_) => setState(() => _program = p),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    _label(c, s.activityCapacity),
                    _field(c, _capacity, '0', keyboard: TextInputType.number),
                    const SizedBox(height: 12),
                    _label(c, s.activityDetails),
                    _field(c, _details, s.activityDetails, lines: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _open,
                      onChanged: (v) => setState(() => _open = v),
                      title: Text(
                        s.activityPublishNow,
                        style: TextStyle(fontSize: 13, color: c.fg),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: s.save,
                icon: Icons.check_rounded,
                onPressed: _saving ? null : () => _save(audience),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _label(AppColors c, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: c.muted,
      ),
    ),
  );

  Widget _field(
    AppColors c,
    TextEditingController controller,
    String hint, {
    int lines = 1,
    TextInputType? keyboard,
  }) => TextField(
    controller: controller,
    maxLines: lines,
    keyboardType: keyboard,
    style: TextStyle(fontSize: 13.5, color: c.fg),
    decoration: InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: c.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.border),
      ),
    ),
  );

  Widget _pickerBox(
    AppColors c, {
    required IconData icon,
    required String text,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: c.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: c.fg),
            ),
          ),
        ],
      ),
    ),
  );
}
