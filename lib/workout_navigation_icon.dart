part of 'workout_navigation.dart';

class _TabIcon extends StatelessWidget {
  const _TabIcon(this.tab, this.selected, this.dim);

  final WorkoutTab tab;
  final bool selected;
  final Color dim;

  @override
  Widget build(BuildContext context) {
    const duration = 250;
    final reduce = MediaQuery.disableAnimationsOf(context);
    // The 32 px Material indicator slot stays fixed throughout the transition.
    return Transform.translate(
      offset: const Offset(0, 3),
      child: SizedBox.square(
        dimension: 32,
        child: !selected
            ? _frame(0)
            : TweenAnimationBuilder<double>(
                duration: Duration(milliseconds: duration),
                tween: Tween(
                  begin: reduce ? duration.toDouble() : 0.0,
                  end: duration.toDouble(),
                ),
                builder: (_, ms, _) =>
                    _frame(reduce ? duration.toDouble() : ms),
              ),
      ),
    );
  }

  Widget _frame(double ms) {
    if (tab != WorkoutTab.floor) {
      return Center(
        child: CustomPaint(
          size: const Size.square(24),
          painter: _TabPainter(tab, dim, ms),
        ),
      );
    }
    final idle = _phase(ms, 180);
    final lit = _phase(ms, 250);
    return Stack(
      alignment: Alignment.center,
      children: [
        if (idle < 1)
          Transform.rotate(
            angle: .75049 * idle,
            child: Transform.scale(
              scale: 1 - .30 * idle,
              child: CustomPaint(
                size: const Size.square(24),
                painter: _TabPainter(tab, dim.withValues(alpha: 1 - idle), 0),
              ),
            ),
          ),
        if (selected)
          Opacity(
            opacity: lit,
            child: Transform.rotate(
              angle: -.45379 * (1 - lit),
              child: Transform.scale(
                scale: .68 + .32 * lit,
                child: const Image(
                  image: brandLogo,
                  width: 32,
                  height: 32,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

double _phase(double ms, int duration, [int delay = 0]) => const Cubic(
  .2,
  .72,
  .28,
  1,
).transform(((ms - delay) / duration).clamp(0.0, 1.0));

class _TabPainter extends CustomPainter {
  const _TabPainter(this.tab, this.dim, this.ms);
  final WorkoutTab tab;
  final Color dim;
  final double ms;

  // Sampled from the brand mark. Keep one highlight across all parts of
  // a glyph, including the small plates, calendar cells and arrowhead.
  static const _metal = LinearGradient(
    begin: Alignment(-1, -.45),
    end: Alignment(1, .45),
    colors: [
      Color(0xffc29c62),
      Color(0xfffdeac1),
      Color(0xffceac72),
      Color(0xfff2dbaa),
      Color(0xffc29c62),
    ],
    stops: [0, .29, .53, .81, 1],
  );

  // Paths use the approved marks' 24 × 24 coordinate system.
  static final _rings = Path()
    ..moveTo(7, 2.7)
    ..lineTo(7, 6.7)
    ..moveTo(17, 2.7)
    ..lineTo(17, 6.7);
  static final _calendar = Path()
    ..moveTo(5, 5)
    ..lineTo(19, 5)
    ..quadraticBezierTo(21, 5, 21, 7)
    ..lineTo(21, 19.5)
    ..quadraticBezierTo(21, 21.5, 19, 21.5)
    ..lineTo(5, 21.5)
    ..quadraticBezierTo(3, 21.5, 3, 19.5)
    ..lineTo(3, 7)
    ..quadraticBezierTo(3, 5, 5, 5)
    ..close();
  static final _outlines = {
    WorkoutTab.floor: Path()
      ..moveTo(8, 16)
      ..lineTo(16, 8)
      ..moveTo(2.6, 13.7)
      ..lineTo(4.8, 11.5)
      ..lineTo(12.5, 19.2)
      ..lineTo(10.3, 21.4)
      ..close()
      ..moveTo(11.5, 4.8)
      ..lineTo(13.7, 2.6)
      ..lineTo(21.4, 10.3)
      ..lineTo(19.2, 12.5)
      ..close()
      ..moveTo(4.4, 15.5)
      ..lineTo(3.3, 16.6)
      ..moveTo(8.5, 19.6)
      ..lineTo(7.4, 20.7)
      ..moveTo(15.5, 4.4)
      ..lineTo(16.6, 3.3)
      ..moveTo(19.6, 8.5)
      ..lineTo(20.7, 7.4),
    WorkoutTab.week: Path.from(_calendar)..addPath(_rings, Offset.zero),
    WorkoutTab.progress: _trend(0),
    WorkoutTab.home: Path()
      ..moveTo(3, 11.5)
      ..lineTo(12, 3)
      ..lineTo(21, 11.5)
      ..lineTo(19, 11.5)
      ..lineTo(19, 20.8)
      ..lineTo(14, 20.8)
      ..lineTo(14, 14.2)
      ..lineTo(10, 14.2)
      ..lineTo(10, 20.8)
      ..lineTo(5, 20.8)
      ..lineTo(5, 11.5)
      ..close(),
  };

  // Each bar becomes one segment. The middle bar runs top to bottom
  // so its ends meet the other two without reversing direction.
  static Path _trend(double t) {
    final line = Path();
    void segment(Offset a, Offset b, Offset start, Offset end) {
      final from = Offset.lerp(a, start, t)!;
      final to = Offset.lerp(b, end, t)!;
      line
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }

    const left = Offset(9, 12);
    const right = Offset(13.3, 15.5);
    segment(
      const Offset(6, 18),
      const Offset(6, 11),
      const Offset(2.5, 18.5),
      left,
    );
    segment(const Offset(12, 5), const Offset(12, 18), left, right);
    segment(
      const Offset(18, 18),
      const Offset(18, 14),
      right,
      const Offset(21, 5.8),
    );
    return line;
  }

  static Path _house(double t) {
    final wall = 7 + 1.5 * t;
    final base = 20.8 + .2 * t;
    final door = base - 6.6 * (1 - t);
    return Path()
      ..moveTo(3 - 1.3 * t, 11.5 + .2 * t)
      ..lineTo(12, 3 - .4 * t)
      ..lineTo(21 + 1.3 * t, 11.5 + .2 * t)
      ..moveTo(12 - wall - 2 * (1 - t), 11.5 - .9 * t)
      ..lineTo(12 - wall, 11.5 - .9 * t)
      ..lineTo(12 - wall, base - 1.4 * t)
      ..quadraticBezierTo(12 - wall, base, 5, base)
      ..lineTo(10, base)
      ..lineTo(10, door)
      ..lineTo(14, door)
      ..lineTo(14, base)
      ..lineTo(19, base)
      ..quadraticBezierTo(12 + wall, base, 12 + wall, base - 1.4 * t)
      ..lineTo(12 + wall, 11.5 - .9 * t)
      ..lineTo(12 + wall + 2 * (1 - t), 11.5 - .9 * t);
  }

  static final _weight = Path()
    ..moveTo(6, 13)
    ..lineTo(7, 13)
    ..lineTo(7, 11.5)
    ..lineTo(9.4, 11.5)
    ..lineTo(9.4, 14.1)
    ..lineTo(14.6, 14.1)
    ..lineTo(14.6, 11.5)
    ..lineTo(17, 11.5)
    ..lineTo(17, 13)
    ..lineTo(18, 13)
    ..lineTo(18, 16.7)
    ..lineTo(17, 16.7)
    ..lineTo(17, 18.2)
    ..lineTo(14.6, 18.2)
    ..lineTo(14.6, 15.9)
    ..lineTo(9.4, 15.9)
    ..lineTo(9.4, 18.2)
    ..lineTo(7, 18.2)
    ..lineTo(7, 16.7)
    ..lineTo(6, 16.7)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (ms == 0) {
      pen
        ..color = dim
        ..strokeWidth = const [1.65, 1.9, 3.5, 1.95][tab.index];
      canvas.drawPath(_outlines[tab]!, pen);
      return;
    }

    // Compress to the Floor mark's entry scale, then lift and settle.
    final press = Curves.easeInOut.transform((ms / 50).clamp(0.0, 1.0));
    final rise = _phase(ms, 200, 50);
    final scale = 1 - .32 * press * (1 - rise);
    final lift = _phase(ms, 120, 35) - _phase(ms, 95, 155);
    canvas.save();
    canvas.translate(12, 12 - 1.8 * lift);
    canvas.scale(scale);
    canvas.translate(-12, -12);
    final morph = Curves.easeInOut.transform(((ms - 20) / 160).clamp(0.0, 1.0));
    final gold = _phase(ms, 165, 25);
    final metal = LinearGradient(
      begin: _metal.begin,
      end: _metal.end,
      colors: [
        for (final color in _metal.colors) Color.lerp(dim, color, gold)!,
      ],
      stops: _metal.stops,
    );
    pen.shader = metal.createShader(Offset.zero & size);
    switch (tab) {
      case WorkoutTab.floor:
        break;
      case WorkoutTab.week:
        pen.strokeWidth = 1.9 + .5 * morph;
        canvas.drawPath(_rings, pen);
        pen.strokeWidth = 1.9 + .2 * morph;
        canvas.drawPath(_calendar, pen);
        final fill = Paint()..shader = pen.shader;
        for (var i = 0; i < 7; i++) {
          final rect = Rect.fromLTWH(
            (i < 4 ? 5.0 : 6.9) + 3.8 * (i % 4),
            i < 4 ? 9.3 : 14.6,
            2.8,
            3.2,
          );
          fill.color = Colors.white.withValues(
            alpha: _phase(ms, 80, 98 + 12 * i),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(.85)),
            fill,
          );
        }
      case WorkoutTab.progress:
        pen.strokeWidth = 3.5 - .5 * morph;
        canvas.drawPath(_trend(morph), pen);
        final tip = _phase(ms, 90, 160);
        if (tip > 0) {
          final x = 18 + 3 * morph;
          final y = 14 - 8.2 * morph;
          pen.strokeWidth = 2.8;
          canvas.drawPath(
            Path()
              ..moveTo(x - 6.6 * tip, y)
              ..lineTo(x, y)
              ..lineTo(x, y + 6.5 * tip),
            pen,
          );
        }
      case WorkoutTab.home:
        pen.strokeWidth = 1.95 + .25 * morph;
        canvas.drawPath(_house(morph), pen);
        final weight = _phase(ms, 120, 130);
        pen
          ..style = PaintingStyle.fill
          ..color = Colors.white.withValues(alpha: weight);
        canvas.translate(0, 2 * (1 - weight));
        canvas.drawPath(_weight, pen);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TabPainter oldDelegate) =>
      tab != oldDelegate.tab || dim != oldDelegate.dim || ms != oldDelegate.ms;
}
