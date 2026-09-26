import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show AnnouncementRow, stripHtml;
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension AnnouncementApi on Api {
  Future<Map<String, dynamic>> saveAnnouncement(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('communication.save_announcement', {
      'payload': payload,
    }),
  );

  /// الإدارة فقط.
  Future<void> deleteAnnouncement(String announcement) => client.post<dynamic>(
    'communication.delete_announcement',
    {'announcement': announcement},
  );
}

/// الخادم يرسل الجمهور بعنوانه العربي؛ هذا مقابله بالرمز الذي يحفظه.
const _audienceCodes = {
  'الجميع': 'All',
  'الطلاب': 'Students',
  'المعلمون': 'Teachers',
  'أولياء الأمور': 'Parents',
};

/// إعلان جديد أو تعديله. التعديل يحتفظ بجمهور الإعلان — الويب كان يعيده إلى
/// «الجميع» عند كل تعديل، فيتّسع إعلان لأولياء الأمور إلى المدرسة كلها.
class AnnouncementFormScreen extends StatefulWidget {
  const AnnouncementFormScreen({super.key, this.announcement});

  final AnnouncementRow? announcement;

  @override
  State<AnnouncementFormScreen> createState() => _AnnouncementFormScreenState();
}

class _AnnouncementFormScreenState extends State<AnnouncementFormScreen> {
  late final _a = widget.announcement;
  late final _title = TextEditingController(text: _a?.title ?? '');
  late final _bodyText = stripHtml(_a?.body ?? '');
  late final _body = TextEditingController(text: _bodyText);
  late String _type = _a?.typeRaw ?? 'Announcement';
  late String _audience = _audienceCodes[_a?.audience] ?? 'All';
  late String? _expires = (_a?.expiresOn ?? '').isEmpty ? null : _a!.expiresOn;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate:
          DateTime.tryParse(_expires ?? '') ??
          now.add(const Duration(days: 14)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (d != null && mounted) setState(() => _expires = isoDate(d));
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      showAppToast(
        context,
        L('العنوان مطلوب', 'A title is required').of(context),
      );
      return;
    }
    final body = _a != null && _body.text.trim() == _bodyText.trim()
        ? _a.body
        : (_body.text.trim().isEmpty ? '' : textToHtml(_body.text));
    final payload = {
      if (_a != null) 'id': _a.id,
      'title': _title.text.trim(),
      'body': body,
      'type': _type,
      'audience': _audience,
      'expires_on': ?_expires,
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(context, () => api.saveAnnouncement(payload));
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: _a == null
          ? L('إعلان جديد', 'New announcement').of(context)
          : L('تعديل الإعلان', 'Edit announcement').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: _a == null
              ? L('نشر', 'Publish').of(context)
              : L('حفظ التعديلات', 'Save changes').of(context),
          icon: Icons.campaign_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          FieldLabel(L('العنوان', 'Title').of(context), required: true),
          AppTextField(controller: _title),
          FieldLabel(L('النوع', 'Type').of(context)),
          Wrap(
            spacing: 6,
            children: [
              for (final (code, label) in [
                ('Announcement', L('إعلان', 'Announcement')),
                ('Event', L('حدث', 'Event')),
                ('Alert', L('تنبيه', 'Alert')),
              ])
                ChoiceChip(
                  label: Text(label.of(context)),
                  selected: _type == code,
                  onSelected: (_) => setState(() => _type = code),
                ),
            ],
          ),
          FieldLabel(L('الجمهور', 'Audience').of(context)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (code, label) in [
                ('All', L('الجميع', 'Everyone')),
                ('Students', L('الطلاب', 'Pupils')),
                ('Teachers', L('المعلمون', 'Teachers')),
                ('Parents', L('أولياء الأمور', 'Parents')),
              ])
                ChoiceChip(
                  label: Text(label.of(context)),
                  selected: _audience == code,
                  onSelected: (_) => setState(() => _audience = code),
                ),
            ],
          ),
          FieldLabel(
            L('ينتهي في (اختياري)', 'Expires on (optional)').of(context),
          ),
          Row(
            children: [
              Expanded(
                child: PickerBox(
                  icon: Icons.event_busy_rounded,
                  text: _expires == null
                      ? L('بلا تاريخ انتهاء', 'No expiry').of(context)
                      : weekdayDate(context, _expires!),
                  placeholder: _expires == null,
                  onTap: _pickExpiry,
                ),
              ),
              if (_expires != null)
                IconButton(
                  tooltip: L('إزالة التاريخ', 'Clear').of(context),
                  onPressed: () => setState(() => _expires = null),
                  icon: Icon(Icons.close_rounded, color: c.muted),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              L(
                'بعد هذا التاريخ لن يظهر الإعلان في لوحة الإعلانات.',
                'After this date it leaves the board.',
              ).of(context),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ),
          FieldLabel(L('النص', 'Text').of(context)),
          AppTextField(
            controller: _body,
            lines: 6,
            hint: L('اكتب نص الإعلان…', 'Write the announcement…').of(context),
          ),
          if (_a == null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                L(
                  'يصل إشعار إلى هواتف الجمهور المختار عند النشر.',
                  'The chosen audience gets a phone notification when it is published.',
                ).of(context),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ),
        ],
      ),
    );
  }
}
