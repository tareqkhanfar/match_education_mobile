import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/logger.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// The in-app API log: every call the app has made this session, with the URL,
/// the request JSON and the response JSON. Reachable from the login screen's
/// settings sheet and from the menu, so a misbehaving install can be diagnosed
/// on the device itself.
class ApiLogScreen extends StatelessWidget {
  const ApiLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final logger = context.watch<ApiLogger>();
    final entries = logger.entries;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        title: Text(
          s.apiLog,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        actions: [
          if (entries.isNotEmpty)
            TextButton(
              onPressed: logger.clear,
              child: Text(
                s.clear,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: c.danger,
                ),
              ),
            ),
        ],
      ),
      body: entries.isEmpty
          ? EmptyState(
              icon: Icons.receipt_long_rounded,
              title: s.noRequestsYet,
              subtitle: s.requestsAppearHere,
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _LogTile(entry: entries[i]),
            ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.entry});

  final ApiLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (tone, statusLabel) = switch (entry) {
      _ when entry.pending => (Tone.info, '...'),
      _ when entry.error != null => (Tone.danger, 'ERR'),
      _ when entry.ok => (Tone.success, '${entry.status}'),
      _ => (Tone.danger, '${entry.status}'),
    };
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => _LogDetailScreen(entry: entry))),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Num(
              statusLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.method,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Num(
                  [
                    entry.httpMethod,
                    entry.timeLabel,
                    if (entry.duration != null)
                      '${entry.duration!.inMilliseconds}ms',
                  ].join(' · '),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 19, color: c.muted),
        ],
      ),
    );
  }
}

class _LogDetailScreen extends StatelessWidget {
  const _LogDetailScreen({required this.entry});

  final ApiLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        title: Text(
          entry.method,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        actions: [
          IconButton(
            tooltip: s.copyAll,
            icon: Icon(Icons.copy_rounded, size: 20, color: c.muted),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _asText()));
              showAppToast(context, s.requestCopied);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _Block(title: 'URL', body: entry.url, icon: Icons.link_rounded),
          const SizedBox(height: 12),
          _Block(
            title: s.status,
            body: [
              entry.httpMethod,
              if (entry.status != null) 'HTTP ${entry.status}',
              if (entry.duration != null) '${entry.duration!.inMilliseconds}ms',
              if (entry.error != null) entry.error!,
            ].join('  ·  '),
            icon: Icons.info_rounded,
          ),
          const SizedBox(height: 12),
          _Block(
            title: 'Request JSON',
            body: entry.requestJson,
            icon: Icons.upload_rounded,
          ),
          const SizedBox(height: 12),
          _Block(
            title: 'Response JSON',
            body: entry.responseJson,
            icon: Icons.download_rounded,
          ),
          if (entry.requestHeaders != null) ...[
            const SizedBox(height: 12),
            _Block(
              title: 'Headers',
              body: entry.requestHeaders!.entries
                  .map((e) => '${e.key}: ${e.value}')
                  .join('\n'),
              icon: Icons.list_rounded,
            ),
          ],
        ],
      ),
    );
  }

  String _asText() => [
    'URL: ${entry.url}',
    'Method: ${entry.httpMethod}',
    'Status: ${entry.status ?? entry.error ?? 'pending'}',
    '',
    'Request:',
    entry.requestJson,
    '',
    'Response:',
    entry.responseJson,
  ].join('\n');
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.body, required this.icon});

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: c.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c.muted,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: body));
                  showAppToast(context, s.copied);
                },
                child: Icon(Icons.copy_rounded, size: 16, color: c.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // JSON is LTR and monospaced, inside an otherwise RTL screen.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: SelectableText(
                body,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.55,
                  color: c.fg,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
