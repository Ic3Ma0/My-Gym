import 'dart:async';

import 'package:flutter/widgets.dart';

import 'brand_theme.dart';

class BrandIntro extends StatefulWidget {
  const BrandIntro({super.key, required this.child});
  final Widget child;

  @override
  State<BrandIntro> createState() => _BrandIntroState();
}

class _BrandIntroState extends State<BrandIntro> {
  Timer? _hold;
  bool _started = false;
  bool _fading = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _hold?.cancel();
      _done = true;
    }
    if (!_started && !_done) {
      _started = true;
      _start();
    }
  }

  Future<void> _start() async {
    // Keep the native launch image visible until Flutter can paint the same logo.
    final binding = WidgetsBinding.instance;
    binding.deferFirstFrame();
    try {
      await precacheImage(brandLogo, context);
    } finally {
      binding.allowFirstFrame();
    }
    if (!mounted || _done) return;
    _hold = Timer(const Duration(milliseconds: 650), () {
      setState(() => _fading = true);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    fit: StackFit.expand,
    children: [
      widget.child,
      if (!_done)
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: _fading ? 0 : 1,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            onEnd: () => setState(() => _done = true),
            child: const ColoredBox(
              color: inkBlack,
              child: Center(
                child: Image(
                  image: brandLogo,
                  width: 176,
                  height: 176,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
