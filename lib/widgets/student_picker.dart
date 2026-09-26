import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'paged_list.dart';
import 'bidi_text.dart';

/// طالب مختار: المعرّف والاسم والصف والشعبة.
typedef PickedStudent = ({String id, String name, String grade});

extension StudentSearchApi on Api {
  /// بحث الطلاب بالاسم أو الرقم — للإدارة والسكرتاريا.
  Future<List<Map<String, dynamic>>> searchStudents(String q) async => asMap(
    await client.get<dynamic>('students.list_students', {
      if (q.isNotEmpty) 'search': q,
      'page_size': '20',
    }),
  ).objs('items');
}

/// يفتح بحث الطلاب ويعيد المختار.
Future<PickedStudent?> pickStudent(BuildContext context, {String? title}) =>
    showAppSheet<PickedStudent>(
      context,
      child: _StudentPickerSheet(title: title),
    );

class _StudentPickerSheet extends StatefulWidget {
  const _StudentPickerSheet({this.title});

  final String? title;

  @override
  State<_StudentPickerSheet> createState() => _StudentPickerSheetState();
}

class _StudentPickerSheetState extends State<_StudentPickerSheet> {
  late Future<List<Map<String, dynamic>>> _future = context
      .read<Api>()
      .searchStudents('');
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title:
                widget.title ?? L('اختر الطالب', 'Choose a pupil').of(context),
          ),
          SearchBox(
            hint: L('الاسم أو الرقم…', 'Name or number…').of(context),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                if (!mounted) return;
                setState(() {
                  _future = context.read<Api>().searchStudents(v.trim());
                });
              });
            },
          ),
          const SizedBox(height: 8),
          Flexible(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return ErrorView(
                    error: snap.error,
                    title: L('تعذّر البحث', 'Search failed').of(context),
                  );
                }
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      Strings.of(context).noSearchResults,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.muted),
                    ),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final r = rows[i];
                    final grade = [
                      r.str('grade'),
                      r.str('section'),
                    ].where((x) => x.isNotEmpty).join(' - ');
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Monogram(monogram(r.str('name')), size: 38),
                      title: Text(
                        r.str('name'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                      subtitle: Text(
                        [
                          grade,
                          r.str('id'),
                        ].where((x) => x.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                      onTap: () => Navigator.of(context).pop((
                        id: r.str('id'),
                        name: r.str('name'),
                        grade: grade,
                      )),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
