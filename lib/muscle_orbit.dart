import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'muscle_map.dart';

// IDs in the shader are one-based. Zero is background.
const orbitMuscles = [
  Muscle.chest,
  Muscle.back,
  Muscle.shoulders,
  Muscle.biceps,
  Muscle.triceps,
  Muscle.abs,
  Muscle.quads,
  Muscle.hamstrings,
  Muscle.glutes,
  Muscle.calves,
];

List<int> orbitTiers(Map<Muscle, double> counts) => [
  0,
  for (final m in orbitMuscles)
    switch ((counts[m] ?? 0) / m.target) {
      >= 1 => 3,
      >= .5 => 2,
      > 0 => 1,
      _ => 0,
    },
];

class MuscleOrbit extends StatefulWidget {
  const MuscleOrbit({
    super.key,
    required this.counts,
    required this.hasModel,
    required this.onSelect,
    required this.flat,
  });
  final bool hasModel;
  final Map<Muscle, double> counts;
  final ValueChanged<Muscle> onSelect;
  final Widget flat;

  @override
  State<MuscleOrbit> createState() => _MuscleOrbitState();
}

class _MuscleOrbitState extends State<MuscleOrbit> {
  WebViewController? controller;
  Timer? timeout;
  bool ready = false;
  bool light = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Theme.of(context).brightness == Brightness.light;
    if (light != next && ready && !flat) send('appearance($next)');
    light = next;
  }

  @override
  void didUpdateWidget(MuscleOrbit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (ready && !flat && oldWidget.counts != widget.counts) {
      send('coverage(${orbitTiers(widget.counts)})');
    }
  }

  late bool flat = !widget.hasModel || WebViewPlatform.instance == null;
  final transform = TransformationController();
  final cameraKey = GlobalKey<OrbitSurfaceState>();

  @override
  void initState() {
    super.initState();
    if (!flat) load();
  }

  @override
  void dispose() {
    timeout?.cancel();
    transform.dispose();
    super.dispose();
  }

  void fallback() {
    if (!mounted || flat) return;
    timeout?.cancel();
    setState(() => flat = true);
  }

  Future<void> send(String command) async {
    try {
      await controller?.runJavaScript(command);
    } catch (_) {
      fallback();
    }
  }

  Future<void> load() async {
    timeout = Timer(const Duration(seconds: 8), fallback);
    try {
      final web = WebViewController();
      await web.setBackgroundColor(Colors.transparent);
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.addJavaScriptChannel(
        'Orbit',
        onMessageReceived: (message) {
          if (!mounted || flat) return;
          final value = message.message;
          if (value == 'failed') return fallback();
          if (value == 'ready') {
            timeout?.cancel();
            send('start(${orbitTiers(widget.counts)},0,$light)');
            cameraKey.currentState?.reset(0);
            setState(() => ready = true);
            return;
          }
          final id = int.tryParse(value);
          if (id != null &&
              id > 0 &&
              id <= orbitMuscles.length &&
              ModalRoute.of(context)?.isCurrent == true) {
            widget.onSelect(orbitMuscles[id - 1]);
          }
        },
      );
      if (!mounted || flat) return;
      setState(() => controller = web);
      await web.loadFlutterAsset('assets/muscle-orbit/index.html');
    } catch (_) {
      fallback();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('近 7 天 · 肌群覆盖', style: TextStyle(fontSize: 17)),
      actions: [
        TextButton(
          onPressed: () {
            transform.value = Matrix4.identity();
            cameraKey.currentState?.reset(0);
          },
          child: const Text('复位'),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (flat)
            Wrap(
              spacing: 6,
              children: [
                Text('主练'),
                Text(
                  '计 1 组',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(width: 8),
                Text('协同'),
                Text(
                  '计半组',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          if (ready && !flat)
            Wrap(
              spacing: 14,
              children: [
                for (final entry in const {
                  '不足一半': Color(0xffcb955e),
                  '至少一半': Color(0xfff5ba5e),
                  '达标': Color(0xffffe3ab),
                }.entries)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: entry.value,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                            width: .5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(entry.key, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
              ],
            ),
          Expanded(
            child: flat
                ? InteractiveViewer(
                    transformationController: transform,
                    maxScale: 2.5,
                    child: Center(child: widget.flat),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      if (controller != null)
                        IgnorePointer(
                          child: WebViewWidget(controller: controller!),
                        ),
                      if (!ready)
                        const Center(child: CircularProgressIndicator())
                      else
                        OrbitSurface(key: cameraKey, send: send),
                    ],
                  ),
          ),
          if (ready && !flat)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (label, angle) in [
                  ('正面', 0.0),
                  ('侧面', math.pi / 2),
                  ('背面', math.pi),
                ])
                  TextButton(
                    onPressed: () => cameraKey.currentState?.turnTo(angle),
                    child: Text(label),
                  ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
            child: Text(
              flat
                  ? '${widget.hasModel ? "3D 不可用，已显示正反面图" : "女性形象 · 正反面图"}\n双指缩放 · 点肌群看明细'
                  : '单指环绕或俯仰 · 双指缩放和平移\n点肌群看明细',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// Capture touches above the platform view so native page zoom cannot compete.
class OrbitSurface extends StatefulWidget {
  const OrbitSurface({super.key, required this.send});
  final ValueChanged<String> send;
  @override
  OrbitSurfaceState createState() => OrbitSurfaceState();
}

class OrbitSurfaceState extends State<OrbitSurface>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this)..addListener(_advance);
  double _startYaw = 0, _startPitch = 0, _arc = 0, _target = 0;

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  final touches = <int, Offset>{};
  double yaw = 0;
  double pitch = 0, zoom = 1;
  Offset pan = Offset.zero;
  bool moved = false;
  late double initialDistance, initialZoom;
  late Offset initialCenter, initialPan;

  void beginPinch() {
    if (touches.length != 2) return;
    final a = touches.values.first, b = touches.values.last;
    initialCenter = (a + b) / 2;
    initialDistance = math.max(1, (a - b).distance);
    initialZoom = zoom;
    initialPan = pan;
  }

  void turnTo(double angle) {
    if (touches.isNotEmpty || (_turn.isAnimating && angle == _target)) return;
    _turn.stop();
    _target = angle;
    _startYaw = yaw;
    _startPitch = pitch;
    // Keep the sign at exactly half a turn so front/back pass the side preset.
    _arc = (angle - yaw).remainder(2 * math.pi);
    if (_arc.abs() > math.pi) _arc -= _arc.sign * 2 * math.pi;
    final distance = math.max(_arc.abs(), pitch.abs());
    if (distance < 1e-7) return;
    _turn.duration = Duration(
      milliseconds: (500 * math.sqrt(distance / math.pi)).round().clamp(
        100,
        500,
      ),
    );
    _turn.forward(from: 0);
  }

  void _advance() {
    final t = Curves.easeInOutSine.transform(_turn.value);
    yaw = _turn.value == 1 ? _target : _startYaw + _arc * t;
    pitch = _startPitch * (1 - t);
    draw();
  }

  void reset(double angle) {
    _turn.stop();
    touches.clear();
    yaw = angle;
    pitch = 0;
    zoom = 1;
    pan = Offset.zero;
    draw();
  }

  void draw() => widget.send('view($yaw,$pitch,$zoom,${pan.dx},${pan.dy})');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final size = box.biggest;
      Offset normalized(Offset p) =>
          Offset(p.dx / size.width, p.dy / size.height);
      void move(PointerEvent e) {
        final old = touches[e.pointer];
        if (old == null) return;
        final p = e.localPosition;
        if (touches.length == 1) {
          final delta = p - old;
          if (!moved && delta.distance <= 6) return;
          moved = true;
          yaw =
              (yaw + delta.dx * 250 / size.width * math.pi / 180) %
              (2 * math.pi);
          const limit = 48 * math.pi / 180;
          pitch = (pitch - delta.dy * .35 * math.pi / 180).clamp(-limit, limit);
        } else if (touches.length == 2) {
          final other = touches.entries
              .firstWhere((v) => v.key != e.pointer)
              .value;
          zoom = (initialZoom * (p - other).distance / initialDistance).clamp(
            1.0,
            2.5,
          );
          final center = normalized(initialCenter) - const Offset(.5, .5);
          final offset =
              initialPan +
              normalized((p + other) / 2 - initialCenter) +
              (initialPan - center) * (zoom / initialZoom - 1);
          final bound = (zoom - 1) / 2;
          pan = Offset(
            offset.dx.clamp(-math.min(.38, bound), math.min(.38, bound)),
            offset.dy.clamp(-bound, bound),
          );
        }
        touches[e.pointer] = p;
        draw();
      }

      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          _turn.stop();
          moved = touches.isNotEmpty;
          touches[e.pointer] = e.localPosition;
          beginPinch();
        },
        onPointerMove: move,
        onPointerCancel: (e) => touches.clear(),
        onPointerUp: (e) {
          if (!touches.containsKey(e.pointer)) return;
          move(e);
          touches.remove(e.pointer);
          beginPinch();
          if (!moved) {
            final p = normalized(e.localPosition);
            widget.send('pick(${p.dx},${p.dy})');
          }
        },
      );
    },
  );
}
