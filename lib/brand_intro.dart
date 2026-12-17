import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'brand_theme.dart';

class BrandIntro extends StatefulWidget {
  const BrandIntro({
    super.key,
    this.background = inkBlack,
    required this.child,
  });
  final Color background;
  final Widget child;

  @override
  State<BrandIntro> createState() => _BrandIntroState();
}

class _BrandIntroState extends State<BrandIntro>
    with SingleTickerProviderStateMixin {
  // One timeline keeps the fade from racing the first animation frame.
  static const sweepMs = 280;
  static const fadeMs = 120;
  static const split = sweepMs / (sweepMs + fadeMs);
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: sweepMs + fadeMs),
  );
  late final _shine = _intro.drive(CurveTween(curve: const Interval(0, split)));
  late final _opacity = _intro
      .drive(
        CurveTween(curve: const Interval(split, 1, curve: Curves.easeInOut)),
      )
      .drive(Tween<double>(begin: 1, end: 0));
  bool _started = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.stop();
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
    // Android keeps the system splash over Flutter until its first frame.
    // Avoid spending the short sweep while that frame is still rasterizing.
    if (Platform.isAndroid) {
      await binding.waitUntilFirstFrameRasterized;
      if (!mounted || _done) return;
    }
    await _intro.forward();
    if (mounted) setState(() => _done = true);
  }

  // Project the diagonal band onto the transparent logo's alpha only.
  ui.Shader _reflection(Rect bounds) {
    final x = bounds.width * (-0.08 + 1.24 * _shine.value);
    final center = Offset(x, bounds.center.dy);
    final radius = Offset(bounds.width * .125, bounds.height * .045);
    return ui.Gradient.linear(
      center - radius,
      center + radius,
      const [
        Color(0x00ffe593),
        Color(0x80ffedaf),
        Color(0xfffffff4),
        Color(0xfffffff4),
        Color(0x80ffedaf),
        Color(0x00ffe593),
      ],
      const [0, .34, .47, .53, .66, 1],
    );
  }

  @override
  void dispose() {
    _intro.dispose();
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
          child: FadeTransition(
            opacity: _opacity,
            child: ColoredBox(
              color: widget.background,
              child: Center(
                child: AnimatedBuilder(
                  animation: _shine,
                  builder: (_, child) => ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: _reflection,
                    child: CustomPaint(
                      foregroundPainter: _Glint(_shine.value),
                      child: child,
                    ),
                  ),
                  child: const Image(
                    image: brandLogo,
                    width: 176,
                    height: 176,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

// The upper corner of the right plate in the 512 px brand artwork.
class _Glint extends CustomPainter {
  const _Glint(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = (1 - (progress - .8).abs() / .16).clamp(0.0, 1.0);
    if (strength == 0) return;
    canvas.save();
    canvas.scale(size.width / 512);
    canvas.translate(423, 191);
    canvas.scale(Curves.easeOut.transform(strength));
    final star = Path()
      ..moveTo(0, -23)
      ..quadraticBezierTo(2, -2, 17, 0)
      ..quadraticBezierTo(2, 2, 0, 23)
      ..quadraticBezierTo(-2, 2, -17, 0)
      ..quadraticBezierTo(-2, -2, 0, -23);
    canvas.drawPath(
      star,
      Paint()..color = const Color(0xffffffff).withValues(alpha: strength),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glint oldDelegate) => progress != oldDelegate.progress;
}
