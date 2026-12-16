import 'package:material_ui/material_ui.dart';

import 'brand_intro.dart';
import 'design_system.dart';
import 'figure_picker.dart';
import 'figure_store.dart';
import 'navigation_home.dart';
import 'rest_notification.dart';
import 'training_page.dart';
import 'workout.dart';
import 'training_log.dart';
import 'gym_equipment.dart';

void main() => runApp(const BrandIntro(child: TrainingApp()));

class TrainingApp extends StatefulWidget {
  const TrainingApp({
    super.key,
    this.log = const TrainingLog(),
    this.figureStore = const FigureStore(),
    this.gymStore = const GymStore(),
  });
  final TrainingLog log;
  final FigureStore figureStore;
  final GymStore gymStore;

  @override
  State<TrainingApp> createState() => _TrainingAppState();
}

class _TrainingAppState extends State<TrainingApp> {
  final navigator = GlobalKey<NavigatorState>();
  int homeVersion = 0;
  DemoFigure? _figure;

  Future<void> openRest() async {
    if (!mounted || _loading || _readFailed) return;
    final rest = await RestNotification.request('open');
    if (rest == null ||
        !mounted ||
        RestNotification.returnToPage?.call() == true) {
      return;
    }
    try {
      final options = await widget.gymStore.readOptions();
      final rows = await widget.log.read();
      final active = Workout.active(rows, DateTime.now());
      if (!mounted ||
          active?.id != rest.workout ||
          RestNotification.returnToPage?.call() == true) {
        return;
      }
      final nav = navigator.currentState!;
      nav.popUntil((r) => r.isFirst);
      await nav.push<int>(
        MaterialPageRoute(
          builder: (_) => TrainingPage(
            log: widget.log,
            figure: _figure ?? DemoFigure.male,
            initialExercise: rest.exercise,
            // A cold launch has no Floor route waiting for a tab result.
            showNavigation: false,
            options: options,
            gymStore: widget.gymStore,
          ),
        ),
      );
      if (mounted) setState(() => homeVersion++);
    } catch (_) {
      // Keep normal navigation available if local data could not be loaded.
    }
  }

  @override
  void dispose() {
    RestNotification.listen(null);
    super.dispose();
  }

  bool _loading = true;
  bool _readFailed = false;

  @override
  void initState() {
    super.initState();
    RestNotification.listen(openRest);
    _load();
  }

  Future<void> _load() async {
    try {
      final figure = await widget.figureStore.read();
      if (!mounted) return;
      setState(() {
        _figure = figure;
        _loading = false;
        _readFailed = false;
      });
      if (RestNotification.enabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) => openRest());
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _readFailed = true;
      });
    }
  }

  Future<void> _save(DemoFigure figure) async {
    await widget.figureStore.save(figure);
    if (mounted) setState(() => _figure = figure);
  }

  Widget _home() {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_readFailed) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () {
              setState(() => _loading = true);
              _load();
            },
            child: const Text('形象读取失败，点此重试'),
          ),
        ),
      );
    }
    return NavigationHome(
      key: ValueKey(homeVersion),
      figure: _figure ?? DemoFigure.male,
      onSaveFigure: _save,
      log: widget.log,
      gymStore: widget.gymStore,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    debugShowCheckedModeBanner: false,
    title: 'My Gym',
    theme: GymDesign.theme(),
    home: _home(),
  );
}
