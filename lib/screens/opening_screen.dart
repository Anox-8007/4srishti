import 'dart:async';

import 'package:flutter/material.dart';

/// Plays the welcome animation while the saved data loads, then fades to [child].
///
/// The app opens once the animation has played and [ready] is done. If the
/// device is set to remove animations, only [ready] is waited for.
class OpeningScreen extends StatefulWidget {
  const OpeningScreen({super.key, required this.ready, required this.child});

  final Future<void> ready;
  final Widget child;

  static const animation = AssetImage('assets/animations/opening.webp');
  static const length = Duration(seconds: 3);

  /// The sky at the top of the animation. The launch screens in
  /// tool/patch_platforms.py use the same colour.
  static const sky = Color(0xFF99C3EB);

  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen> {
  Timer? _timer;
  bool _playing = false;
  bool _played = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // If the picture is slow to arrive on the web, don't hold the app back.
    _timer = Timer(OpeningScreen.length, _finish);
    _waitUntilReady();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _played = true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _waitUntilReady() async {
    await widget.ready;
    if (mounted) setState(() => _ready = true);
  }

  /// Counts the length from the first picture on screen, so none of it is cut off.
  void _started() {
    if (_playing || _played) return;
    _playing = true;
    _timer?.cancel();
    _timer = Timer(OpeningScreen.length, _finish);
  }

  void _finish() {
    if (mounted && !_played) setState(() => _played = true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _played && _ready
          ? widget.child
          : ColoredBox(
              color: OpeningScreen.sky,
              child: SizedBox.expand(
                child: Image(
                  image: OpeningScreen.animation,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  gaplessPlayback: true,
                  semanticLabel: 'A girl with a school bag waves hello',
                  frameBuilder: (context, child, frame, _) {
                    if (frame != null) _started();
                    return child;
                  },
                  errorBuilder: (context, _, __) => const SizedBox.shrink(),
                ),
              ),
            ),
    );
  }
}
