import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'rest_notification.dart';

enum RestMotion {
  bar('杠铃配重', 4, 18),
  plate('三孔杠片', 5.85, 15),
  bell('壶铃摆动', 3, 14),
  bench('平板卧推', 2.4, 27),
  pushUp('俯卧撑', 2.65, 27),
  run('冲刺跑', 9.7, 21),
  pulse('心率脉冲', 5, 17),
  marks('冲刺刻度', 5, 0),
  bite('糖豆吞条', 9, 16),
  original('原版', 0, 0);

  const RestMotion(this.label, this.speed, this.margin);
  final String label;
  final double speed, margin;
  static Future<RestMotion> read() async {
    final id = await RestNotification.channel.invokeMethod<int>('motion') ?? 0;
    return id >= 0 && id < values.length ? values[id] : bar;
  }

  Future<void> save() async {
    if (await RestNotification.channel.invokeMethod<int>(
          'selectMotion',
          index,
        ) !=
        index) {
      throw StateError('休息动效未保存');
    }
  }

  // Android and Flutter sample the same 24-pose rows from the approved artwork.
  static Future<ui.Image> atlas() async {
    final bytes = await RestNotification.channel.invokeMethod<Uint8List>(
      'poses',
    );
    final codec = await ui.instantiateImageCodec(bytes!);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}

class RestMotionPainter extends CustomPainter {
  RestMotionPainter(this.motion, this.image, this.clock, {this.mini = false})
    : super(repaint: clock);
  final RestMotion motion;
  final ui.Image image;
  final Animation<double> clock;
  final bool mini;
  @override
  void paint(Canvas canvas, Size size) {
    const accent = Color(0xffedc982), dim = Color(0xff575b62);
    final ink = Paint()..filterQuality = FilterQuality.medium;
    final t = clock.value * 12;
    final p = mini ? 0.5 : clock.value;
    final pad = motion == RestMotion.bite
        ? 16.0
        : mini
        ? 7.0
        : 2.0;
    final width = size.width - 2 * pad;
    if (width <= 0) return;
    final y = motion.index >= 2 && motion.index <= 5 ? 40.0 : 24.0;
    final edge = pad + p * width;
    if (motion == RestMotion.marks) {
      final count = (width / 6).floor();
      for (int k = 0; k < count; k++) {
        final x = pad + k * width / count;
        final d = k - p * count;
        final h =
            (k % 5 == 0 ? 8 : 5) +
            math.exp(-d * d / 4) * (5.5 - 1.5 * math.cos(5 * t + .2));
        canvas.drawPath(
          Path()
            ..moveTo(x, y + h)
            ..lineTo(x + 3.5, y + h)
            ..lineTo(x + 7, y - h)
            ..lineTo(x + 3.5, y - h)
            ..close(),
          ink..color = d < 0 ? accent : dim,
        );
      }
      return;
    }
    final bite = motion == RestMotion.bite;
    void line(double x, double end, Color color) {
      final h = bite ? 2.5 : 1.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x, y - h, end, y + h),
          const Radius.circular(2),
        ),
        ink..color = color,
      );
    }

    line(pad, size.width - pad, dim);
    if (motion == RestMotion.original) {
      line(pad, edge, const Color(0xff64adff));
      return;
    }
    if (bite) {
      line(edge, size.width - pad, accent);
    } else {
      line(pad, edge, accent);
    }
    final x = size.width < motion.margin * 2
        ? size.width / 2
        : edge.clamp(motion.margin, size.width - motion.margin);
    final pose = (t * motion.speed * 24 / (2 * math.pi)).floor() % 24;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(pose * 120.0, motion.index * 96.0, 120, 96),
      Rect.fromLTWH(x - 30, 0, 60, 48),
      ink,
    );
  }

  @override
  bool shouldRepaint(RestMotionPainter old) =>
      motion != old.motion ||
      image != old.image ||
      clock != old.clock ||
      mini != old.mini;
}
