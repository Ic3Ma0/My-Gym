import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'bench_motion/wheel.dart';
import 'brand_theme.dart';
import 'figure_picker.dart';
import 'pose_demo.dart';

int? benchAngle(String name) => switch (name) {
  '平板哑铃卧推' => 0,
  '上斜哑铃卧推' => 30,
  _ => null,
};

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
  late double degrees = benchAngle(widget.name)!.toDouble();
  double yaw = .79, pitch = .56, zoom = 1, startZoom = 1;
  int pointers = 0;
  bool get supported =>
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
    playing ??= !MediaQuery.disableAnimationsOf(context);
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => sync();
  void sync() {
    // A sheet covers the scene without removing its route. Freeze the frame
    // there, but release the WebView when the route or app goes offscreen.
    final behindSheet = ModalRoute.isCurrentOf(context) == false;
    final changed = covered != behindSheet;
    covered = behindSheet;
    final visible =
        TickerMode.valuesOf(context).enabled &&
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
            AppLifecycleState.resumed;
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
      await w.setBackgroundColor(inkBlack);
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
                    '(()=>{$mesh\nstartBench(vertices,indices,$degrees,$running)})()',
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
      await w.runJavaScript('updateBench($degrees,$running,$yaw,$pitch,$zoom)');
    } catch (_) {
      if (web == w) fallback();
    }
  }

  void reset() {
    setState(() {
      degrees = benchAngle(widget.name)!.toDouble();
      yaw = .79;
      pitch = .56;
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
                const Center(
                  child: Text('正在载入动作…', style: TextStyle(color: mutedText)),
                ),
              if (ready)
                Semantics(
                  label: '3D 卧推演示，拖动旋转，双指缩放',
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
            ],
          ),
        ),
        Row(
          children: [
            const Text('凳角', style: TextStyle(color: mutedText)),
            const SizedBox(width: 8),
            Expanded(
              child: BenchWheel(
                label: '演示凳角',
                value: degrees,
                min: 0,
                max: 45,
                step: 5,
                format: (n) => '${n.round()}°',
                onChanged: (v) {
                  setState(() => degrees = v);
                  send();
                },
              ),
            ),
            IconButton(
              tooltip: playing! ? '暂停演示' : '播放演示',
              icon: Icon(playing! ? Icons.pause : Icons.play_arrow),
              onPressed: () {
                setState(() => playing = !playing!);
                send();
              },
            ),
            IconButton(
              tooltip: '复位',
              icon: const Icon(Icons.refresh),
              onPressed: reset,
            ),
          ],
        ),
        if (!widget.compact)
          const Text(
            '拖动旋转 · 双指缩放 · 调角仅供演示',
            style: TextStyle(color: mutedText, fontSize: 12),
          ),
      ],
    );
  }
}
