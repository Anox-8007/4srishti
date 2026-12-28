import 'package:flutter/material.dart';

import '../storage.dart';
import '../sync/cloud_sync.dart';
import '../theme.dart';
import 'account_section.dart';

/// Shows the login page until someone signs in or chooses to go on without.
class LoginGate extends StatefulWidget {
  const LoginGate({super.key, required this.child});
  final Widget child;

  @override
  State<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends State<LoginGate> {
  bool _signingIn = false;

  Future<void> _signIn() async {
    setState(() => _signingIn = true);
    await signInWithGoogle(context);
    if (mounted) setState(() => _signingIn = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        // Stays on the login page until the family's data has arrived.
        builder: (context, _) => !_signingIn && (cloud.signedIn || cloud.skipped)
            ? widget.child
            : LoginScreen(busy: _signingIn, onSignIn: _signIn, onSkip: cloud.skip),
      );
}

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.busy, required this.onSignIn, required this.onSkip});

  final bool busy;
  final VoidCallback onSignIn;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.blue,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(
                        width: 104,
                        height: 104,
                        decoration: const BoxDecoration(
                          color: AppColors.yellow,
                          borderRadius: BorderRadius.all(Radius.circular(32)),
                          boxShadow: [BoxShadow(color: AppColors.yellowDeep, offset: Offset(0, 6))],
                        ),
                        child: const Icon(Icons.menu_book_rounded, size: 60, color: AppColors.ink),
                      ),
                      const SizedBox(height: 22),
                      Text('Srishti Papers', style: displayStyle(36, color: Colors.white), textAlign: TextAlign.center),
                      const SizedBox(height: 4),
                      const Text('Practice papers and games from your own textbooks',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.blueOnDark, fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                        decoration:
                            const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.all(Radius.circular(28))),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (busy) ...[
                            const SizedBox(height: 12),
                            const Center(child: CircularProgressIndicator()),
                            const SizedBox(height: 16),
                            const Text('Signing in and getting your papers…',
                                textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 20),
                          ] else ...[
                            const _Point(Icons.cloud_done_outlined, 'Saved in your own Google Drive'),
                            const _Point(Icons.devices_rounded, 'The same papers on your phone and computer'),
                            const _Point(Icons.lock_outline_rounded, 'The app can\'t see your other Drive files'),
                            const SizedBox(height: 12),
                            GoogleButton(onPressed: onSignIn),
                            const SizedBox(height: 6),
                            TextButton(onPressed: onSkip, child: const Text('Continue without signing in')),
                            Text(
                              store.hasData
                                  ? 'Your saved chapters and papers stay on this device either way.'
                                  : 'You can sign in later from Settings.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.muted, fontSize: 13),
                            ),
                          ],
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Point(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, color: AppColors.blue, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        ]),
      );
}
