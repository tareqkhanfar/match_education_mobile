import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// حجز موعد: اختيار الموظّف، ثم وقت من أوقاته المتاحة.
///
/// التوفّر **يُحسب ولا يُخزَّن**: تُطرح حصص المعلّم والمواعيد المحجوزة
/// والماضي. لذلك لا نخزّنه محلياً، ونعيد تحميله بعد كل محاولة حجز فاشلة —
/// قد يكون أحدهم سبقنا بين اللحظة والأخرى.
class AppointmentBookScreen extends StatefulWidget {
  const AppointmentBookScreen({super.key});

  @override
  State<AppointmentBookScreen> createState() => _AppointmentBookScreenState();
}

class _AppointmentBookScreenState extends State<AppointmentBookScreen> {
  late final Future<List<StaffMember>> _staff = context
      .read<Api>()
      .appointmentStaff();
  late final Future<List<Map<String, dynamic>>> _students = context
      .read<Api>()
      .appointmentStudents();

  StaffMember? _picked;
  Future<({List<AvailabilityDay> days, bool hasHours, String staffName})>?
  _availability;

  String? _date;
  String? _from;
  String? _student;
  String? _studentName;

  final _subject = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _subject.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _pickStaff(StaffMember m) {
    setState(() {
      _picked = m;
      _date = null;
      _from = null;
      _availability = context.read<Api>().availability(m.user, days: 14);
    });
  }

  void _reloadAvailability() {
    final m = _picked;
    if (m == null) return;
    setState(() {
      _from = null;
      _availability = context.read<Api>().availability(m.user, days: 14);
    });
  }

  Future<void> _book() async {
    final s = Strings.of(context);
    if (_picked == null || _date == null || _from == null) {
      showAppToast(context, s.noFreeSlots);
      return;
    }
    if (_subject.text.trim().isEmpty) {
      showAppToast(context, s.titleRequired);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<Api>().bookAppointment({
        'staff_user': _picked!.user,
        'date': _date,
        'from_time': _from,
        'subject': _subject.text.trim(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        if (_student != null) 'student': _student,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.appointmentBooked);
    } on ApiError catch (e) {
      // قد يكون أحدهم حجز الوقت نفسه؛ نعرض رسالة الخادم ونعيد تحميل الأوقات.
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, e.displayIn(context.isArabic));
      _reloadAvailability();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: c.muted),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Text(
          s.bookAppointment,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          _Label(s.pickStaff),
          FutureBuilder<List<StaffMember>>(
            future: _staff,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Skeleton(height: 60, radius: 14);
              }
              final list = snapshot.data ?? const <StaffMember>[];
              return Column(
                children: [
                  for (final m in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        radius: 14,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        // من لم يحدّد ساعات لا يُحجز معه — نقول ذلك بدل
                        // إدخال المستخدم إلى أسبوع فارغ.
                        onTap: m.hasHours ? () => _pickStaff(m) : null,
                        child: Row(
                          children: [
                            Monogram(m.initials, size: 34, fontSize: 11),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    m.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: m.hasHours ? c.fg : c.muted,
                                    ),
                                  ),
                                  if (!m.hasHours) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      s.noOfficeHours,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ] else if (m.subjects.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      m.subjects.join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (_picked?.user == m.user)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 19,
                                color: c.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (_availability != null) ...[
            const SizedBox(height: 16),
            _Label(s.appointments),
            FutureBuilder<
              ({List<AvailabilityDay> days, bool hasHours, String staffName})
            >(
              future: _availability,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Skeleton(height: 70, radius: 14);
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.errGeneric,
                    onRetry: _reloadAvailability,
                  );
                }
                final d = snapshot.data!;
                final withSlots = d.days
                    .where((x) => x.slots.isNotEmpty)
                    .toList();
                if (!d.hasHours || withSlots.isEmpty) {
                  return Text(
                    d.hasHours ? s.noFreeSlots : s.noOfficeHours,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final day in withSlots) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7, top: 4),
                        child: Num(
                          day.label.isEmpty ? day.date : day.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final slot in day.slots)
                            _Chip(
                              label: slot.label,
                              active:
                                  _date == day.date && _from == slot.from,
                              onTap: () => setState(() {
                                _date = day.date;
                                _from = slot.from;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              },
            ),
          ],
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _students,
            builder: (context, snapshot) {
              final list = snapshot.data ?? const [];
              if (list.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  _Label(s.aboutStudentLabel),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final st in list)
                        _Chip(
                          label: (st['name'] ?? st['student_name'] ?? '')
                              as String,
                          active: _student == (st['id'] ?? st['student']),
                          onTap: () => setState(() {
                            final id =
                                (st['id'] ?? st['student']) as String?;
                            if (_student == id) {
                              _student = null;
                              _studentName = null;
                            } else {
                              _student = id;
                              _studentName =
                                  (st['name'] ?? st['student_name'])
                                      as String?;
                            }
                          }),
                        ),
                    ],
                  ),
                  if (_studentName != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _studentName!,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _Label(s.appointmentSubject),
          _Field(controller: _subject, hint: s.appointmentSubject),
          const SizedBox(height: 12),
          _Label(s.notesLabel),
          _Field(controller: _notes, hint: s.notesLabel, lines: 3),
          const SizedBox(height: 20),
          PrimaryButton(
            label: s.bookAppointment,
            icon: Icons.event_available_rounded,
            loading: _saving,
            onPressed: _book,
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: context.c.muted,
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: active ? c.primary : c.card,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: active ? c.primary : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : c.fg,
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.hint, this.lines = 1});

  final TextEditingController controller;
  final String hint;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: TextField(
        controller: controller,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 3,
        style: TextStyle(fontSize: 13.5, height: 1.6, color: c.fg),
        decoration: InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13.5, color: c.muted),
        ),
      ),
    );
  }
}
