import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// من حظرهم هذا المستخدم، ومن هنا وحدها يُرفع الحظر.
///
/// الحظر قرار يبقى ساريَ المفعول بصمت: لا شيء في الشاشات الأخرى يذكّر
/// صاحبه أنه حظر أحداً. فبدون هذه القائمة، أسرةٌ حظرت مكتب المدرسة بالخطأ
/// تبقى بلا رسائل ولا تعرف السبب.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late Future<List<BlockedUser>> _future = context.read<Api>().myBlocks();

  void _reload() => setState(() {
    _future = context.read<Api>().myBlocks();
  });

  Future<void> _unblock(BlockedUser b) async {
    final s = Strings.of(context);
    try {
      await context.read<Api>().unblockUser(b.user);
      if (!mounted) return;
      showAppToast(context, s.unblocked);
      _reload();
    } catch (e) {
      if (mounted) showAppToast(context, '$e');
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
          icon: Icon(Icons.arrow_back_rounded, color: c.muted),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          s.blockedUsers,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ),
      body: FutureBuilder<List<BlockedUser>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.blockedUsers,
              onRetry: _reload,
            );
          }
          final rows = snapshot.data ?? const <BlockedUser>[];
          if (rows.isEmpty) {
            return EmptyState(
              icon: Icons.block_rounded,
              title: s.noBlockedUsers,
              subtitle: s.blockedUsersSub,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final b = rows[i];
              return Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Monogram(monogram(b.name), size: 36, fontSize: 12),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            b.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          if (b.blockedOn.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Num(
                              b.blockedOn.split(' ').first,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _unblock(b),
                      child: Text(
                        s.unblock,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
