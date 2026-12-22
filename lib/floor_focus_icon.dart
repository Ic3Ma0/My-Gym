import 'package:material_ui/material_ui.dart';

import 'workout.dart';

/// Anatomical outlines in a 40 × 32 view box. Draw one side and mirror it
/// about the spine, except for the side views of the upper arm.
class FloorFocusIcon extends CustomPainter {
  const FloorFocusIcon(this.focus, this.ink, this.selected);
  final TrainingFocus focus;
  final Color ink;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 32);
    final pen = Paint()
      ..color = ink
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    void line(Path p, [double width = 1.45]) =>
        canvas.drawPath(p, pen..strokeWidth = width);
    void muscle(Path p) {
      if (selected) {
        canvas.drawPath(p, Paint()..color = const Color(0xffefc657));
      }
    }

    for (var side = 0; side < 2; side++) {
      if (side == 1) {
        canvas.translate(40, 0);
        canvas.scale(-1, 1);
      }
      switch (focus) {
        case TrainingFocus.chest:
          muscle(
            Path()
              ..moveTo(18.6, 12)
              ..cubicTo(4, 9, 2, 20, 13, 20)
              ..quadraticBezierTo(20, 20, 18.6, 12),
          );
          line(
            Path()
              ..moveTo(16.5, 2)
              ..cubicTo(16, 8, 1, 5, 2.5, 18)
              ..lineTo(1, 24)
              ..moveTo(7.5, 17)
              ..quadraticBezierTo(8, 22, 14, 21.5)
              ..quadraticBezierTo(20, 21.5, 20, 16)
              ..lineTo(20, 13)
              ..moveTo(9, 20)
              ..lineTo(7.5, 25)
              ..moveTo(9, 21)
              ..lineTo(10.8, 27),
          );
          line(
            Path()
              ..moveTo(13.5, 9)
              ..quadraticBezierTo(16, 9, 18.3, 9.6),
            .85,
          );
        case TrainingFocus.back:
          muscle(
            Path()
              ..moveTo(5, 17)
              ..quadraticBezierTo(4, 9, 13, 8)
              ..quadraticBezierTo(20, 13, 18, 25)
              ..lineTo(13, 27)
              ..close(),
          );
          line(
            Path()
              ..moveTo(17, 2)
              ..cubicTo(17, 9, 2, 5, 3.5, 17)
              ..moveTo(9, 17)
              ..quadraticBezierTo(12, 24, 12, 28),
          );
          line(
            Path()
              ..moveTo(13, 11)
              ..quadraticBezierTo(18, 14, 15, 19)
              ..moveTo(20, 9)
              ..lineTo(20, 28),
            .9,
          );
        case TrainingFocus.legs:
          muscle(
            Path()
              ..moveTo(12, 3)
              ..lineTo(18.5, 3)
              ..lineTo(15, 15)
              ..quadraticBezierTo(10, 16, 12, 3)
              ..moveTo(12, 18)
              ..quadraticBezierTo(16, 18, 15, 25)
              ..quadraticBezierTo(11, 26, 12, 18),
          );
          line(
            Path()
              ..moveTo(11, 2)
              ..cubicTo(9, 10, 13, 13, 11, 18)
              ..cubicTo(9, 22, 12, 26, 12, 30)
              ..moveTo(20, 2)
              ..cubicTo(19, 11, 15, 14, 17, 19)
              ..cubicTo(18, 23, 15, 26, 15.5, 30),
          );
          line(
            Path()
              ..moveTo(11.6, 13)
              ..lineTo(13, 14)
              ..moveTo(16.6, 16)
              ..lineTo(15.6, 17),
            .75,
          );
        case TrainingFocus.shoulders:
          muscle(
            Path()
              ..moveTo(4.5, 16)
              ..quadraticBezierTo(3, 7, 13, 8)
              ..quadraticBezierTo(11, 12, 4.5, 16),
          );
          line(
            Path()
              ..moveTo(17, 2)
              ..cubicTo(17, 9, 1, 3, 3.5, 17)
              ..lineTo(2.5, 23)
              ..moveTo(10, 16)
              ..quadraticBezierTo(12.5, 23, 12, 27),
          );
          line(
            Path()
              ..moveTo(4.8, 17)
              ..quadraticBezierTo(12, 12, 14, 8)
              ..moveTo(10, 7)
              ..lineTo(18, 8.5),
            1,
          );
        case TrainingFocus.triceps:
        case TrainingFocus.biceps:
          final rear = focus == TrainingFocus.triceps;
          if (!rear) {
            canvas.translate(40, 0);
            canvas.scale(-1, 1);
          }
          muscle(
            rear
                ? (Path()
                    ..moveTo(11, 26)
                    ..quadraticBezierTo(12, 13, 24, 13)
                    ..quadraticBezierTo(14, 16, 15, 24)
                    ..close())
                : (Path()
                    ..moveTo(16, 25)
                    ..quadraticBezierTo(17, 14, 25, 14)
                    ..quadraticBezierTo(24, 25, 16, 25)),
          );
          line(
            Path()
              ..moveTo(28, 2)
              ..quadraticBezierTo(15, 1, 16, 13)
              ..quadraticBezierTo(10, 17, 10, 25)
              ..lineTo(8, 29)
              ..moveTo(14, 24)
              ..cubicTo(15, 7, 27, 18, 31, 9)
              ..moveTo(26, 13)
              ..quadraticBezierTo(25, 23, 18, 27)
              ..lineTo(18, 29),
          );
          line(
            Path()
              ..moveTo(11, 27)
              ..lineTo(10.5, 29)
              ..moveTo(26, 15)
              ..lineTo(29, 13),
            .85,
          );
          return;
        case TrainingFocus.glutes:
          muscle(
            Path()
              ..moveTo(18.7, 12)
              ..cubicTo(6, 0, 0, 25, 18, 21)
              ..close(),
          );
          line(
            Path()
              ..moveTo(9, 2)
              ..cubicTo(11, 9, 2, 11, 9, 29)
              ..moveTo(7.5, 18)
              ..quadraticBezierTo(10, 25, 20, 21)
              ..lineTo(20, 13)
              ..moveTo(20, 21)
              ..lineTo(18, 29),
          );
          line(
            Path()
              ..moveTo(10, 7)
              ..quadraticBezierTo(15, 7, 19, 11),
            .95,
          );
        case TrainingFocus.core:
          line(
            Path()
              ..moveTo(6, 3)
              ..cubicTo(6, 11, 12, 12, 8, 28)
              ..moveTo(20, 3)
              ..lineTo(20, 25),
          );
          for (var y = 5.0; y < 23; y += 6) {
            muscle(
              Path()..addRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(12, y, 6.8, 5),
                  const Radius.circular(1.7),
                ),
              ),
            );
            line(
              Path()
                ..moveTo(12, y)
                ..quadraticBezierTo(16, y - 2, 20, y),
              .95,
            );
          }
          line(
            Path()
              ..moveTo(10, 22)
              ..lineTo(17, 29),
            1,
          );
      }
    }
  }

  @override
  bool shouldRepaint(FloorFocusIcon old) =>
      old.focus != focus || old.ink != ink || old.selected != selected;
}
