import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'brand_theme.dart';

class BrandIntro extends StatefulWidget {
  const BrandIntro({
    super.key,
    this.background = inkBlack,
    this.logoStream,
    required this.child,
  });
  final Color background;
  final ImageStream? logoStream;
  final Widget child;

  @override
  State<BrandIntro> createState() => _BrandIntroState();
}

class _BrandIntroState extends State<BrandIntro>
    with SingleTickerProviderStateMixin {
  static const durationMs = 2400;
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: durationMs),
  );
  late final _home = _intro.drive(
    CurveTween(
      curve: const Interval(1900 / durationMs, 1, curve: Curves.easeInOut),
    ),
  );
  ImageInfo? _logo;
  VoidCallback? _releaseFirstFrame;
  bool _started = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.stop();
      _finish();
    }
    if (!_started && !_done) {
      _started = true;
      _start();
    }
  }

  void _finish() {
    _done = true;
    _releaseFirstFrame?.call();
    _logo?.dispose();
    _logo = null;
  }

  void _start() {
    final binding = WidgetsBinding.instance;
    // Resolve once so the painter can deform the actual native launch artwork.
    final stream =
        widget.logoStream ??
        brandLogo.resolve(createLocalImageConfiguration(context));
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, synchronous) {
        if (_releaseFirstFrame == null) {
          info.dispose();
          return;
        }
        _releaseFirstFrame!();
        if (synchronous) {
          _logo = info;
        } else {
          setState(() => _logo = info);
        }
        _play();
      },
      onError: (error, stack) {
        if (_releaseFirstFrame != null) setState(_finish);
      },
    );
    // Register cleanup before addListener, which can deliver a cached image
    // synchronously. Invalidate queued callbacks before detaching the listener.
    binding.deferFirstFrame();
    _releaseFirstFrame = () {
      _releaseFirstFrame = null;
      try {
        stream.removeListener(listener);
      } finally {
        binding.allowFirstFrame();
      }
    };
    stream.addListener(listener);
  }

  Future<void> _play() async {
    if (Platform.isAndroid) {
      await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
      if (!mounted || _done) return;
    }
    _intro.addListener(_checkCompletion);
    _intro.forward();
  }

  // Unlock on the last visible frame, even if the ticker stops a tick later.
  void _checkCompletion() {
    if (_intro.value == 1) {
      _intro.removeListener(_checkCompletion);
      setState(_finish);
    }
  }

  @override
  void dispose() {
    _finish();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: widget.background,
    child: Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        IgnorePointer(
          ignoring: !_done,
          child: FadeTransition(
            opacity: _done ? const AlwaysStoppedAnimation(1.0) : _home,
            child: widget.child,
          ),
        ),
        if (!_done && _logo != null)
          ExcludeSemantics(
            child: LayoutBuilder(
              builder: (_, constraints) {
                final scale = math.min(
                  constraints.maxWidth / 1080,
                  constraints.maxHeight / 2358,
                );
                return AnimatedBuilder(
                  animation: _intro,
                  builder: (_, child) {
                    final ms = _intro.value * durationMs;
                    final title = _ease(ms, 1320, 1630);
                    return Opacity(
                      opacity: 1 - _ease(ms, 1850, 2290),
                      child: CustomPaint(
                        painter: _Lift(_logo!.image, ms, scale),
                        child: Center(
                          child: Transform.translate(
                            offset: Offset(0, (102 + 24 * (1 - title)) * scale),
                            child: Opacity(opacity: title, child: child),
                          ),
                        ),
                      ),
                    );
                  },
                  child: Text(
                    'My Gym',
                    key: const ValueKey('introWordmark'),
                    textDirection: TextDirection.ltr,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      inherit: false,
                      fontFamily: brandFont,
                      fontWeight: FontWeight.w800,
                      fontSize: 84 * scale,
                      height: 1.15,
                      color: widget.background.computeLuminance() > .45
                          ? inkBlack
                          : bodyWhite,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );
}

double _ease(double ms, double from, double to) {
  final t = ((ms - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class _Lift extends CustomPainter {
  const _Lift(this.image, this.ms, this.scale);
  final ui.Image image;
  final double ms;
  final double scale;

  double get rebound {
    if (ms < 820 || ms >= 1390) return 0;
    if (ms < 928) return -18 * _ease(ms, 820, 928);
    if (ms < 1070) return -18 + 27 * _ease(ms, 928, 1070);
    if (ms < 1215) return 9 - 13 * _ease(ms, 1070, 1215);
    return -4 + 4 * _ease(ms, 1215, 1390);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final load = _ease(ms, 0, 330);
    final lift = _ease(ms, 315, 820);
    final settle = _ease(ms, 1280, 1480);
    final dy = 18 * load - 118 * lift + rebound;
    final center = size.center(Offset(0, dy * scale));
    final native = math.min(176.0, size.shortestSide);
    final side = ui.lerpDouble(native, 512 * scale, load)!;
    final bounds = Rect.fromCenter(center: center, width: side, height: side);
    final source = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final paint = Paint()..filterQuality = FilterQuality.low;
    if (ms == 0 || ms >= 1480) {
      canvas.drawImageRect(image, source, bounds, paint);
      return;
    }

    // A single textured strip keeps the plates attached to the flexing bar.
    // Start with upright ends under load, then restore the asset's own slant.
    final bend = -14 * load * (1 - lift) + rebound * .45;
    final shear = .22 * load * (1 - lift) + .045 * lift * (1 - settle);
    final points = <Offset>[];
    final texture = <Offset>[];
    for (var i = 0; i <= 64; i++) {
      final u = i / 64;
      final x = (u - .5) * 512;
      final flex = math.max(0.0, 1 - x * x / (100 * 100));
      for (final v in const [0.0, 1.0]) {
        final y = (v - .5) * 512;
        points.add(
          center + Offset(x + shear * y, y + bend * flex) * (side / 512),
        );
        texture.add(Offset(u * source.width, v * source.height));
      }
    }
    final mesh = ui.Vertices(
      ui.VertexMode.triangleStrip,
      points,
      textureCoordinates: texture,
    );
    final shader = ui.ImageShader(
      image,
      ui.TileMode.clamp,
      ui.TileMode.clamp,
      Matrix4.identity().storage,
    );
    canvas.drawVertices(mesh, BlendMode.srcOver, paint..shader = shader);
    mesh.dispose();
    shader.dispose();
  }

  @override
  bool shouldRepaint(_Lift old) =>
      old.ms != ms || old.scale != scale || old.image != image;
}
