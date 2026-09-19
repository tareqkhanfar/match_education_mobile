import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../state/server_settings.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'api_log_screen.dart';

/// Server settings, opened from the gear on the login screen.
///
/// Each school runs its own Frappe site, so the address has to be set on the
/// device. The sheet also offers a connection test and a way into the API log.
class ServerSettingsSheet extends StatefulWidget {
  const ServerSettingsSheet({super.key});

  @override
  State<ServerSettingsSheet> createState() => _ServerSettingsSheetState();
}

class _ServerSettingsSheetState extends State<ServerSettingsSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: context.read<ServerSettings>().baseUrl,
  );

  String? _error;
  bool _testing = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final error = ServerSettings.validate(
      _controller.text,
      arabic: Strings.of(context).isArabic,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    await context.read<ServerSettings>().save(_controller.text);
    if (!mounted) return;
    Navigator.of(context).pop();
    showAppToast(context, s.serverSaved);
  }

  /// Try the address before committing to it. `auth.me` is the right probe: it
  /// is guest-callable, so a reachable server answers even when signed out.
  Future<void> _test() async {
    final s = Strings.of(context);
    final error = ServerSettings.validate(
      _controller.text,
      arabic: Strings.of(context).isArabic,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _testing = true;
      _testResult = null;
      _error = null;
    });

    final url = ServerSettings.normalise(_controller.text);
    final api = context.read<Api>();
    final previous = api.client.baseUrl;
    api.client.baseUrl = url;
    try {
      await api.me();
      if (mounted) {
        setState(() {
          _testOk = true;
          _testResult = s.connectionOk;
        });
      }
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          // 401 means the server answered properly; we are simply signed out.
          _testOk = e.isUnauthorised;
          _testResult = e.isUnauthorised
              ? s.serverReachable
              : s.serverError(e.displayIn(context.isArabic));
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testOk = false;
          _testResult = s.serverUnreachable;
        });
      }
    } finally {
      // Only a successful save changes the address for real.
      api.client.baseUrl = previous;
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(title: s.serverSettings),
        const SizedBox(height: 6),
        Text(
          s.schoolSiteAddress,
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _error != null ? c.danger : c.border),
          ),
          child: Row(
            children: [
              Icon(Icons.dns_rounded, size: 19, color: c.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Directionality(
                  // A URL is LTR even inside an RTL screen.
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: _controller,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: (_) => setState(() {
                      _error = null;
                      _testResult = null;
                    }),
                    style: TextStyle(fontSize: 13.5, color: c.fg),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      hintText: 'https://school.example.com',
                      hintStyle: TextStyle(fontSize: 13.5, color: c.muted),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(fontSize: 12, color: c.danger)),
        ],
        if (_testResult != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: _testOk ? c.successSoft : c.dangerSoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Icon(
                  _testOk ? Icons.check_circle_rounded : Icons.error_rounded,
                  size: 18,
                  color: _testOk ? c.success : c.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _testResult!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _testOk ? c.success : c.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _testing ? null : _test,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.primary,
                  side: BorderSide(color: c.border),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _testing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.primary,
                        ),
                      )
                    : Text(
                        s.testConnection,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(label: s.save, onPressed: _save),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // The log lives here too: when a connection misbehaves this is where
        // someone will already be looking.
        GestureDetector(
          onTap: () {
            Navigator.of(context).pop();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ApiLogScreen()));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(Icons.receipt_long_rounded, size: 19, color: c.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.apiLogEntry,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 19, color: c.muted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
