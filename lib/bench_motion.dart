import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'bench_motion/controls.dart';
import 'brand_theme.dart' show gold;
import 'exercise_motion.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'motion_clips.dart';
import 'expanded_motion.dart';
import 'exercise_catalog.dart';
import 'pose_demo.dart';

int? benchAngle(String name) => exerciseMotions[name]?.demoAngle;

String? motionClip(String name, DemoFigure figure) {
  final extra = expandedMotion[sourceName(name)];
  if (extra != null) {
    final available = figure == DemoFigure.male ? extra.$2 : extra.$3;
    return available ? extra.$1 : null;
  }
  final excluded = motionExceptions[name];
  if (excluded == 'both' || excluded == figure.name) return null;
  return motionClips[name];
}

class BenchMotion extends StatefulWidget {
  const BenchMotion({
    super.key,
    required this.name,
    required this.figure,
    this.compact = false,
    this.canvasHeight,
    this.expand,
    this.fullscreen = false,
  });
  final String name;
  final DemoFigure figure;
  final bool compact;
  final double? canvasHeight;
  final VoidCallback? expand;
  final bool fullscreen;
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
  bool legacy = false;
  String? get clip => legacy ? null : motionClip(widget.name, widget.figure);
  bool get hasLegacy =>
      exerciseMotions.containsKey(widget.name) &&
      widget.figure == DemoFigure.male;
  MotionSpec get motion => exerciseMotions[widget.name]!;
  double get initialYaw => clip != null
      ? 0
      : switch (exerciseMotions[widget.name]?.family) {
          'pull' || 'row' => 2.28,
          'rdl' => 1.02,
          _ => .56,
        };
  late double degrees = (benchAngle(widget.name) ?? 0).toDouble();
  Color? surface;
  bool light = false;
  bool reducedMotion = false;
  late double yaw = initialYaw;
  double get initialPitch => clip != null ? 0 : .30;
  late double pitch = initialPitch;
  double zoom = 1, startZoom = 1;
  int pointers = 0;
  bool get supported =>
      (clip != null || hasLegacy) &&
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
    if (clip != null && hasLegacy) {
      legacy = true;
      yaw = initialYaw;
      pitch = initialPitch;
      if (active) load();
    } else {
      setState(() => failed = true);
    }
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
                if (clip case final id?) {
                  await w.runJavaScript(
                    "startMotion('$id','${widget.figure.name}',$degrees,$running,${gold.toARGB32() & 0xffffff})",
                  );
                  return;
                }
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
      await w.loadFlutterAsset(
        clip != null
            ? 'assets/motion-b/index.html'
            : 'assets/bench-motion/index.html',
      );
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

  @override
  void didUpdateWidget(BenchMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name || oldWidget.figure != widget.figure) {
      release();
      failed = legacy = false;
      degrees = (benchAngle(widget.name) ?? 0).toDouble();
      yaw = initialYaw;
      pitch = initialPitch;
      zoom = 1;
      slow = false;
      if (active && supported) load();
    }
    if (oldWidget.fullscreen && !widget.fullscreen) {
      yaw = initialYaw;
      pitch = initialPitch;
      zoom = 1;
      send();
    }
  }

  void reset() {
    setState(() {
      degrees = (benchAngle(widget.name) ?? 0).toDouble();
      yaw = initialYaw;
      slow = false;
      pitch = initialPitch;
      zoom = 1;
    });
    send();
  }

  @override
  Widget build(BuildContext context) {
    if (!supported) {
      if (!poseDemos.containsKey(widget.name)) {
        final asset = exerciseThumbnail(widget.name, widget.figure);
        return SizedBox(
          height: widget.canvasHeight ?? 200,
          child: asset == null
              ? const Center(child: Text('当前形象暂无演示'))
              : Image.asset(asset, fit: BoxFit.contain),
        );
      }
      return PoseDemo(
        demo: poseDemos[widget.name]!,
        figure: widget.figure,
        compact: widget.compact,
        expand: widget.expand,
        fullscreen: widget.fullscreen,
      );
    }
    final height = widget.compact
        ? widget.canvasHeight ??
              (MediaQuery.sizeOf(context).height * .27).clamp(156.0, 270.0)
        : 310.0;
    final canvas = Stack(
      fit: StackFit.expand,
      children: [
        if (web case final w?)
          IgnorePointer(
            child: WebViewWidget(key: GlobalObjectKey(w), controller: w),
          ),
        if (!ready)
          Center(
            child: Text(
              '正在载入动作…',
              style: TextStyle(color: context.floorColors.onSurfaceVariant),
            ),
          ),
        if (widget.compact && !widget.fullscreen)
          Semantics(
            label: '全屏查看 ${widget.name}演示',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.expand,
            ),
          )
        else if (ready)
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
                    widget.fullscreen || clip != null ? -1.45 : .03,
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
        MotionControls(
          playing: playing!,
          expand: widget.expand,
          toggle: () {
            setState(() => playing = !playing!);
            send();
          },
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
    );
    return Column(
      children: [
        if (widget.fullscreen)
          Expanded(child: canvas)
        else
          SizedBox(height: height, child: canvas),
        if (benchAngle(widget.name) != null)
          Row(
            children: [
              if (widget.fullscreen) const SizedBox(width: 16),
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
              if (widget.fullscreen) const SizedBox(width: 16),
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
