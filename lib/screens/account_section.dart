import 'package:flutter/material.dart';

import '../sync/cloud_sync.dart';
import '../sync/google_auth.dart';
import '../theme.dart';
import '../widgets.dart';

/// Runs the Google sign-in with its questions and messages. True when signed in.
Future<bool> signInWithGoogle(BuildContext context) async {
  try {
    final ok = await cloud.signIn((other) => _askAboutOtherData(context, other));
    if (ok && context.mounted && cloud.status == SyncStatus.error) showMessage(context, cloud.message);
    return ok;
  } catch (e) {
    if (context.mounted) await _showProblem(context, e);
    return false;
  }
}

Future<void> _reconnect(BuildContext context) async {
  try {
    await cloud.reconnect();
  } on SignInCancelled {
    // Closed by the person; the button stays.
  } catch (e) {
    if (context.mounted) await _showProblem(context, e);
  }
}

Future<void> _showProblem(BuildContext context, Object e) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Couldn\'t sign in'),
        content: Text(e is SignInException ? e.message : 'Check the internet connection and try again.'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );

Future<OtherData> _askAboutOtherData(BuildContext context, String other) async {
  if (!context.mounted) return OtherData.cancel;
  final choice = await showDialog<OtherData>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('This device has another account\'s data'),
      content: Text('The chapters and papers here belong to $other.\n\n'
          'Start fresh to see only your own. Anything of theirs that isn\'t in their Google Drive yet will be lost.\n\n'
          'Or add them to your account, which copies them to your Google Drive.'),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(OtherData.cancel), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.of(ctx).pop(OtherData.add), child: const Text('Add to mine')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(OtherData.replace), child: const Text('Start fresh')),
      ],
    ),
  );
  return choice ?? OtherData.cancel;
}

/// "Sign in with Google", in the colours Google asks for.
class GoogleButton extends StatelessWidget {
  final VoidCallback? onPressed;
  const GoogleButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1F1F1F),
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: Color(0xFF747775)),
        textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w700, fontSize: 17),
      ),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Image(image: AssetImage('assets/images/google_g.png'), width: 22, height: 22, excludeFromSemantics: true),
        SizedBox(width: 12),
        Flexible(child: Text('Sign in with Google')),
      ]),
    );
  }
}

/// The Google account part of Settings.
class AccountSection extends StatefulWidget {
  const AccountSection({super.key});

  @override
  State<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<AccountSection> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() task) async {
    setState(() => _busy = true);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    await _run(cloud.sync);
    if (!mounted) return;
    final unsaved = cloud.hasUnsavedChanges;
    final remove = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text('Your chapters and papers stay in your Google Drive.\n\n'
            'On a shared computer or phone, remove them from this device too. This also removes the Gemini key.'
            '${unsaved ? '\n\nSome changes aren\'t in Google Drive yet. Removing them here would lose them.' : ''}'),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sign out and remove')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Sign out')),
        ],
      ),
    );
    if (remove == null || !mounted) return;
    await _run(() => cloud.signOut(removeData: remove));
    // Back to the first page, which now shows the login.
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13);
    return ListenableBuilder(
      listenable: cloud,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Google account', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (!cloud.signedIn) ...[
          Text('Sign in to keep chapters, papers and stars safe in your own Google Drive, and see them on your other devices.',
              style: muted),
          const SizedBox(height: 10),
          GoogleButton(onPressed: _busy ? null : () => _run(() => signInWithGoogle(context))),
        ] else ...[
          if (cloud.name.isNotEmpty) Text(cloud.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(cloud.email, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(_statusIcon(), size: 18, color: cloud.status == SyncStatus.error ? AppColors.reviewFg : AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(_statusText(), style: muted)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: cloud.status == SyncStatus.needsTap
                  ? FilledButton(
                      onPressed: _busy ? null : () => _run(() => _reconnect(context)), child: const Text('Reconnect'))
                  : OutlinedButton(
                      onPressed: _busy || cloud.status == SyncStatus.syncing ? null : () => _run(cloud.sync),
                      child: const Text('Sync now')),
            ),
            const SizedBox(width: 12),
            Expanded(child: OutlinedButton(onPressed: _busy ? null : _signOut, child: const Text('Sign out'))),
          ]),
        ],
      ]),
    );
  }

  IconData _statusIcon() => switch (cloud.status) {
        SyncStatus.idle => Icons.cloud_done_outlined,
        SyncStatus.syncing => Icons.cloud_sync_outlined,
        SyncStatus.offline || SyncStatus.needsTap => Icons.cloud_off_outlined,
        SyncStatus.error => Icons.error_outline_rounded,
      };

  String _statusText() => switch (cloud.status) {
        SyncStatus.idle => cloud.lastSync == null ? 'Not saved to Google Drive yet' : 'Saved to Google Drive ${_ago(cloud.lastSync!)}',
        SyncStatus.syncing => 'Saving to Google Drive…',
        SyncStatus.offline => 'No internet. Everything is saved here and goes to Google Drive later.',
        SyncStatus.needsTap => 'Google needs a tap before the app can use your Drive again. Everything is still saved here.',
        SyncStatus.error => cloud.message,
      };

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${plural(d.inMinutes, 'minute')} ago';
    if (d.inDays < 1) return '${plural(d.inHours, 'hour')} ago';
    return '${plural(d.inDays, 'day')} ago';
  }
}

/// On Home, when Google wants a tap before Drive can be used again.
class ReconnectBanner extends StatelessWidget {
  const ReconnectBanner({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        builder: (context, _) => !cloud.signedIn || cloud.status != SyncStatus.needsTap
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SoftCard(
                  color: AppColors.blueSoft,
                  onTap: () => _reconnect(context),
                  child: const Row(children: [
                    Icon(Icons.cloud_off_outlined, color: AppColors.blue),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('Tap to connect Google Drive again, so your work is saved there and up to date.',
                          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.blue)),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.blue),
                  ]),
                ),
              ),
      );
}
