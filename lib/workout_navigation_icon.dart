part of 'workout_navigation.dart';

class _TabIcon extends StatelessWidget {
  const _TabIcon(this.tab, this.selected, this.dim);

  final WorkoutTab tab;
  final bool selected;
  final Color dim;

  @override
  Widget build(BuildContext context) {
    final duration = switch (tab) {
      WorkoutTab.floor => 250,
      WorkoutTab.week => 288,
      WorkoutTab.progress => 270,
      WorkoutTab.home => 265,
    };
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
    final floor = tab == WorkoutTab.floor;
    final idle = _phase(ms, 180);
    final lit = _phase(ms, floor ? 250 : 180);
    return Stack(
      alignment: Alignment.center,
      children: [
        if (idle < 1)
          Transform.rotate(
            angle: floor ? .75049 * idle : 0,
            child: Transform.scale(
              scale: 1 - (floor ? .30 : .14) * idle,
              child: CustomPaint(
                size: const Size.square(24),
                painter: _TabPainter(
                  tab,
                  dim.withValues(alpha: 1 - idle),
                  null,
                ),
              ),
            ),
          ),
        if (selected)
          Opacity(
            opacity: lit,
            child: floor
                ? Transform.rotate(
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
                  )
                : CustomPaint(
                    size: const Size.square(24),
                    painter: _TabPainter(tab, dim, ms),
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
  final double? ms;

  static const _metal = LinearGradient(
    begin: Alignment(-1, -.64),
    end: Alignment(1, .2),
    colors: [
      Color(0xffac772c),
      Color(0xffe4b667),
      Color(0xfff4d79c),
      Color(0xffbd893d),
      Color(0xffd9b06a),
    ],
    stops: [0, .29, .47, .76, 1],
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
    WorkoutTab.progress: Path()
      ..moveTo(6, 18)
      ..lineTo(6, 11)
      ..moveTo(12, 18)
      ..lineTo(12, 5)
      ..moveTo(18, 18)
      ..lineTo(18, 14),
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
  static final _rise = Path()
    ..moveTo(2.5, 18.5)
    ..lineTo(9, 12)
    ..lineTo(13.3, 15.5)
    ..lineTo(21, 5.8);
  static final _metric = _rise.computeMetrics().first;
  static final _tip = Path()
    ..moveTo(14.4, 5.8)
    ..lineTo(21, 5.8)
    ..lineTo(21, 12.3);
  static final _house = Path()
    ..moveTo(1.7, 11.7)
    ..lineTo(12, 2.6)
    ..lineTo(22.3, 11.7)
    ..moveTo(3.5, 10.6)
    ..lineTo(3.5, 19.6)
    ..quadraticBezierTo(3.5, 21, 5, 21)
    ..lineTo(19, 21)
    ..quadraticBezierTo(20.5, 21, 20.5, 19.6)
    ..lineTo(20.5, 10.6);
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
    final time = ms;
    if (time == null) {
      pen
        ..color = dim
        ..strokeWidth = const [1.65, 1.9, 3.5, 1.95][tab.index];
      canvas.drawPath(_outlines[tab]!, pen);
      return;
    }
    void goldPath(Path path, double width, {double alpha = 1, Path? bounds}) {
      pen
        ..shader = _metal.createShader((bounds ?? path).getBounds())
        ..color = Colors.white.withValues(alpha: alpha)
        ..style = width == 0 ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = width;
      canvas.drawPath(path, pen);
    }

    switch (tab) {
      case WorkoutTab.floor:
        break;
      case WorkoutTab.week:
        goldPath(_rings, 2.4);
        goldPath(_calendar, 2.1);
        final fill = Paint();
        for (var i = 0; i < 7; i++) {
          final rect = Rect.fromLTWH(
            (i < 4 ? 5.0 : 6.9) + 3.8 * (i % 4),
            i < 4 ? 9.3 : 14.6,
            2.8,
            3.2,
          );
          fill.color = Color(i == 6 ? 0xffecc981 : 0xffc08a37)
              .withValues(alpha: _phase(time, 180, 18 * i));
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(.85)),
            fill,
          );
        }
      case WorkoutTab.progress:
        final rise = _phase(time, 250);
        goldPath(
          _metric.extractPath(0, _metric.length * rise),
          3,
          bounds: _rise,
        );
        final tip = _phase(time, 180, 90);
        canvas.save();
        canvas.translate(-4 * (1 - tip), 4 * (1 - tip));
        goldPath(_tip, 2.8, alpha: tip);
        canvas.restore();
      case WorkoutTab.home:
        goldPath(_house, 2.2);
        final lift = _phase(time, 220, 45);
        canvas.save();
        canvas.translate(0, 3 * (1 - lift));
        goldPath(_weight, 0, alpha: lift);
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TabPainter oldDelegate) =>
      tab != oldDelegate.tab || dim != oldDelegate.dim || ms != oldDelegate.ms;
}
