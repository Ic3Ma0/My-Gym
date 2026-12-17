import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'exercise_motion.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'pose_demo.dart';

int? benchAngle(String name) => exerciseMotions[name]?.demoAngle;

class BenchMotion extends StatefulWidget {
  const BenchMotion({
    super.key,
    required this.name,
    required this.figure,
    this.compact = false,
    this.canvasHeight,
  });
  final String name;
  final DemoFigure figure;
  final bool compact;
  final double? canvasHeight;
  @override
  State<BenchMotion> createState() => _BenchMotionState();
}

class _BenchMotionState extends State<BenchMotion> with WidgetsBindingObserver {
  WebViewController? web;
  Timer? timeout;
  bool ready = false, failed = false, active = false;
  bool? playing;
  bool covered = false;
  bool get running => !covered && playing == true;
  bool slow = false;
  MotionSpec get motion => exerciseMotions[widget.name]!;
  double get initialYaw => switch (motion.family) {
    'pull' || 'row' => 2.28,
    'rdl' => 1.02,
    _ => .56,
  };
  late double degrees = (benchAngle(widget.name) ?? 0).toDouble();
  Color? surface;
  bool light = false;
  bool reducedMotion = false;
  late double yaw = initialYaw;
  double pitch = .30, zoom = 1, startZoom = 1;
  int pointers = 0;
  bool get supported =>
      exerciseMotions.containsKey(widget.name) &&
      widget.figure == DemoFigure.male &&
      WebViewPlatform.instance != null &&
      !failed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    playing ??= !reduced;
    if (reduced && !reducedMotion) {
      playing = false;
      send();
    }
    reducedMotion = reduced;
    final color = Theme.of(context).scaffoldBackgroundColor;
    if (surface != color) {
      surface = color;
      light = Theme.of(context).brightness == Brightness.light;
      web?.setBackgroundColor(color).catchError((_) {});
      send();
    }
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => sync();
  void sync() {
    // Freeze a loaded scene in the background, including a manually paused
    // pose. Release off-route scenes so Floor and the guide don't both render.
    final foreground =
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
        AppLifecycleState.resumed;
    final frozen = !foreground || ModalRoute.isCurrentOf(context) == false;
    final changed = covered != frozen;
    covered = frozen;
    final visible =
        TickerMode.valuesOf(context).enabled && (foreground || ready);
    if (visible == active) {
      if (changed && active) send();
      return;
    }
    active = visible;
    if (!active) {
      release();
      if (mounted) setState(() {});
    } else if (supported) {
      load();
    }
  }

  void release() {
    timeout?.cancel();
    final old = web;
    web = null;
    ready = false;
    old?.runJavaScript('window.closeBench?.()').catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    release();
    super.dispose();
  }

  void fallback() {
    if (!mounted) return;
    release();
    setState(() => failed = true);
  }

  Future<void> load() async {
    WebViewController? instance;
    try {
      final w = WebViewController();
      instance = w;
      setState(() => web = w);
      timeout = Timer(const Duration(seconds: 10), fallback);
      await w.setBackgroundColor(surface!);
      await w.setJavaScriptMode(JavaScriptMode.unrestricted);
      await w.addJavaScriptChannel(
        'Bench',
        onMessageReceived: (message) async {
          if (web != w) return;
          switch (message.message) {
            case 'failed':
              fallback();
            case 'load':
              try {
                // WKWebView restricts local file reads to the HTML directory.
                // Share Home's trusted bundled mesh without duplicating its bytes.
                final mesh = await rootBundle.loadString(
                  'assets/muscle-orbit/mesh.js',
                );
                if (web == w) {
                  await w.runJavaScript(
                    "(()=>{$mesh\nstartBench(vertices,indices,$degrees,$running,$light,'${motion.family}','${motion.equipment}')})()",
                  );
                }
              } catch (_) {
                if (web == w) fallback();
              }
            case 'ready':
              timeout?.cancel();
              setState(() => ready = true);
              send();
          }
        },
      );
      if (web != w) return;
      await w.loadFlutterAsset('assets/bench-motion/index.html');
    } catch (_) {
      if (web == instance && active) fallback();
    }
  }

  Future<void> send() async {
    final w = web;
    if (w == null || !ready) return;
    try {
      await w.runJavaScript(
        'updateBench($degrees,$running,$yaw,$pitch,$zoom,$light,$slow)',
      );
    } catch (_) {
      if (web == w) fallback();
    }
  }

  void reset() {
    setState(() {
      degrees = (benchAngle(widget.name) ?? 0).toDouble();
      yaw = initialYaw;
      slow = false;
      pitch = .30;
      zoom = 1;
    });
    send();
  }

  @override
  Widget build(BuildContext context) {
    if (!supported) {
      return PoseDemo(
        demo: poseDemos[widget.name]!,
        figure: widget.figure,
        compact: widget.compact,
      );
    }
    final height = widget.compact
        ? widget.canvasHeight ??
              (MediaQuery.sizeOf(context).height * .27).clamp(156.0, 270.0)
        : 310.0;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (web case final w?)
                IgnorePointer(
                  child: WebViewWidget(key: ObjectKey(w), controller: w),
                ),
              if (!ready)
                Center(
                  child: Text(
                    '正在载入动作…',
                    style: TextStyle(
                      color: context.floorColors.onSurfaceVariant,
                    ),
                  ),
                ),
              if (ready)
                Semantics(
                  label: '3D ${widget.name}演示，拖动旋转，双指缩放',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: (e) {
                      pointers = e.pointerCount;
                      startZoom = zoom;
                    },
                    onScaleUpdate: (e) {
                      if (pointers != e.pointerCount) {
                        pointers = e.pointerCount;
                        startZoom = zoom / e.scale;
                        return;
                      }
                      if (pointers >= 2) {
                        zoom = (startZoom * e.scale).clamp(1.0, 2.5);
                      } else {
                        yaw -= e.focalPointDelta.dx * .012;
                        pitch = (pitch + e.focalPointDelta.dy * .01).clamp(
                          .03,
                          1.45,
                        );
                      }
                      send();
                    },
                  ),
                ),
              if (ready)
                Positioned(
                  top: 0,
                  right: 0,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: slow
                          ? context.accentGold
                          : context.floorColors.onSurfaceVariant,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () {
                      setState(() => slow = !slow);
                      send();
                    },
                    child: Text(
                      slow ? '0.5×' : '1×',
                      semanticsLabel: slow ? '恢复原速' : '半速慢放',
                    ),
                  ),
                ),
              Positioned(
                bottom: 0,
                right: 0,
                child: IconButton(
                  tooltip: playing! ? '暂停演示' : '播放演示',
                  icon: Icon(
                    playing! ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  onPressed: () {
                    setState(() => playing = !playing!);
                    send();
                  },
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                child: IconButton(
                  tooltip: '复位',
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 19,
                    color: context.floorColors.onSurfaceVariant,
                  ),
                  onPressed: reset,
                ),
              ),
            ],
          ),
        ),
        if (benchAngle(widget.name) != null)
          Row(
            children: [
              Text(
                '凳角',
                style: TextStyle(color: context.floorColors.onSurfaceVariant),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 0,
                    thumbShape: SliderComponentShape.noThumb,
                    overlayShape: SliderComponentShape.noOverlay,
                    tickMarkShape: SliderTickMarkShape.noTickMark,
                    showValueIndicator: ShowValueIndicator.never,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var n = 0; n <= 18; n++)
                            Container(
                              width: n * 2.5 == degrees ? 2.5 : 1,
                              height: n * 2.5 == degrees
                                  ? 18
                                  : n.isEven
                                  ? 11
                                  : 6,
                              color: n * 2.5 == degrees
                                  ? context.accentGold
                                  : context.floorColors.outline.withValues(
                                      alpha: .6,
                                    ),
                            ),
                        ],
                      ),
                      Semantics(
                        label: '演示凳角',
                        child: SizedBox(
                          height: 46,
                          child: Slider(
                            value: degrees,
                            max: 45,
                            divisions: 9,
                            padding: EdgeInsets.zero,
                            semanticFormatterCallback: (v) => '${v.round()}°',
                            onChanged: (v) {
                              setState(() => degrees = v.roundToDouble());
                              send();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  '${degrees.round()}°',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        if (!widget.compact)
          Text(
            benchAngle(widget.name) == null
                ? '拖动旋转 · 双指缩放 · 点倍速慢放'
                : '拖动旋转 · 双指缩放 · 调角仅供演示',
            style: TextStyle(
              color: context.floorColors.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}
