import 'package:material_ui/material_ui.dart';

import '../bench_motion.dart';
import '../bench_preferences.dart';
import '../exercise_motion.dart';
import '../figure_picker.dart';

class BenchPanel extends StatefulWidget {
  const BenchPanel({
    super.key,
    required this.preferences,
    required this.name,
    required this.figure,
    required this.controls,
    this.rest,
  });
  final BenchPreferences? preferences;
  final String name;
  final DemoFigure figure;
  final Widget controls;
  final Widget? rest;
  @override
  State<BenchPanel> createState() => _BenchPanelState();
}

class _BenchPanelState extends State<BenchPanel> {
  // Move the same native player onto the root route so a paused pose,
  // speed and bench angle survive both transitions.
  final player = GlobalKey();
  bool fullscreen = false;

  Widget buildPlayer([double? height]) => BenchMotion(
    key: player,
    name: widget.name,
    figure: widget.figure,
    compact: true,
    canvasHeight: height,
    expand: fullscreen ? null : openFullscreen,
    fullscreen: fullscreen,
  );

  Future<void> openFullscreen() async {
    if (fullscreen) return;
    setState(() => fullscreen = true);
    await Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(widget.name),
            actions: [CloseButton(onPressed: () => Navigator.pop(context))],
          ),
          body: SafeArea(child: buildPlayer()),
        ),
      ),
    );
    if (mounted) setState(() => fullscreen = false);
  }

  bool? collapsed;
  bool saveFailed = false;
  @override
  void initState() {
    super.initState();
    widget.preferences?.read().catchError((_) => false).then((value) {
      if (mounted && collapsed == null) setState(() => collapsed = value);
    });
  }

  bool manuallyToggled = false;
  Future<void> toggle(bool value) async {
    setState(() {
      manuallyToggled = true;
      collapsed = value;
      saveFailed = false;
    });
    try {
      await widget.preferences!.save(value);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rest = widget.rest;
    if (widget.preferences == null) return rest ?? ready();
    // BenchMotion freezes when covered by a non-opaque route, but releases
    // the WebView when its TickerMode is disabled. Keep the same route and
    // player alive across rests, without exposing hidden controls or focus.
    return Navigator(
      requestFocus: false,
      pages: [
        _PanelPage(
          'demo',
          ExcludeFocus(
            excluding: rest != null,
            child: Offstage(offstage: rest != null, child: ready()),
          ),
        ),
        if (rest != null) _PanelPage('rest', rest),
      ],
      onDidRemovePage: (_) {},
    );
  }

  Widget ready() => LayoutBuilder(
    builder: (context, bounds) {
      final demo = widget.preferences != null;
      // Reserve room for the angle slider on adjustable presses.
      final motion = exerciseMotions[widget.name];
      final extra = motion?.demoAngle != null && motion?.equipment == 'bar'
          ? MediaQuery.textScalerOf(context).scale(14) + 10
          : 0.0;
      // The title and goal picker need 48 and 56 dp. Keep the playback
      // controls separate even when the user expands a short viewport.
      final available = bounds.maxHeight - 48 - 56 - extra;
      final height = available.clamp(100.0, 320.0);
      final hideDemo =
          collapsed == true || (!manuallyToggled && available < 100);
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: demo ? bounds.maxHeight : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (demo)
                    IconButton(
                      tooltip: hideDemo ? '展开演示' : '收起演示',
                      onPressed: () => toggle(!hideDemo),
                      icon: Icon(
                        hideDemo ? Icons.expand_more : Icons.expand_less,
                      ),
                    ),
                ],
              ),
              if (saveFailed) const Text('演示偏好未能保存'),
              if (demo && collapsed == false && !hideDemo)
                TickerMode(
                  enabled:
                      widget.rest == null ||
                      widget.figure == DemoFigure.male ||
                      motionClip(widget.name, widget.figure) != null,
                  child: fullscreen
                      ? SizedBox(height: height)
                      : buildPlayer(height),
                ),
              if (!demo) const SizedBox(height: 16),
              widget.controls,
            ],
          ),
        ),
      );
    },
  );
}

class _PanelPage extends Page<void> {
  _PanelPage(String id, this.child) : super(key: ValueKey(id), canPop: false);
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    opaque: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) =>
        (ModalRoute.settingsOf(context)! as _PanelPage).child,
  );
}
