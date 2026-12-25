import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'local_directory.dart';
import 'data_backup.dart';
import 'app_update.dart';
import 'brand_intro.dart';
import 'design_system.dart';
import 'figure_picker.dart';
import 'figure_store.dart';
import 'navigation_home.dart';
import 'rest_notification.dart';
import 'workout.dart';
import 'training_log.dart';
import 'gym_equipment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await BackupStore(const TrainingLog(), await localDirectory()).recover();
  } catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: TextButton(
              onPressed: main,
              child: Text(
                error is RestoredEventConflict
                    ? '${error.message}点此继续'
                    : '数据恢复未完成，请检查存储空间后点此重试',
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  var initial = ThemeMode.light;
  try {
    initial = await const AppearanceStore().read();
  } catch (_) {
    // A missing platform directory must not block training.
  }
  runApp(TrainingApp(initialMode: initial, showIntro: true));
}

class TrainingApp extends StatefulWidget {
  const TrainingApp({
    super.key,
    this.initialMode = ThemeMode.light,
    this.appearanceStore = const AppearanceStore(),
    this.showIntro = false,
    this.log = const TrainingLog(),
    this.figureStore = const FigureStore(),
    this.gymStore = const GymStore(),
  });
  final ThemeMode initialMode;
  final AppearanceStore appearanceStore;
  final bool showIntro;
  final TrainingLog log;
  final FigureStore figureStore;
  final GymStore gymStore;

  @override
  State<TrainingApp> createState() => _TrainingAppState();
}

class _TrainingAppState extends State<TrainingApp> {
  late ThemeMode mode = widget.initialMode;
  final messenger = GlobalKey<ScaffoldMessengerState>();
  Future<void> pending = Future.value();

  void select(ThemeMode next) {
    if (mode == next) return;
    setState(() => mode = next);
    pending = pending.then((_) async {
      try {
        await widget.appearanceStore.save(next);
      } catch (_) {
        if (mounted && next == mode) {
          messenger.currentState?.showSnackBar(
            const SnackBar(content: Text('外观未能保存，仅本次生效')),
          );
        }
      }
    });
  }

  final navigator = GlobalKey<NavigatorState>();
  final homeKey = GlobalKey<NavigationHomeState>();
  DemoFigure? _figure;

  Future<void> openRest() async {
    if (!mounted || _loading || _readFailed) return;
    final rest = await RestNotification.request('open');
    if (rest == null || !mounted) return;
    try {
      await homeKey.currentState?.loadGym();
      final rows = await widget.log.read();
      final now = DateTime.now();
      final active = Workout.active(rows, now);
      final latest = rows
          .where((s) => s.workout == rest.workout && !s.supplemental)
          .firstOrNull;
      if (!mounted ||
          active?.id != rest.workout ||
          latest == null ||
          restSource(latest) != rest.source ||
          rest.expired(now) ||
          RestNotification.returnToPage?.call() == true) {
        return;
      }
      final nav = navigator.currentState!;
      nav.popUntil((r) => r.isFirst);
      homeKey.currentState?.train(rest.exercise, resumeId: rest.workout);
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
    if (UpdateCard.supported) appUpdate.start();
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
      key: homeKey,
      figure: _figure ?? DemoFigure.male,
      onSaveFigure: _save,
      beforeData: () => pending,
      onImported: (backup) {
        if (mounted) {
          setState(() {
            mode = backup.mode;
            _figure = backup.figure;
          });
        }
      },
      log: widget.log,
      gymStore: widget.gymStore,
    );
  }

  @override
  Widget build(BuildContext context) => Appearance(
    mode: mode,
    select: select,
    child: MaterialApp(
      scaffoldMessengerKey: messenger,
      navigatorKey: navigator,
      debugShowCheckedModeBanner: false,
      title: 'My Gym',
      theme: GymDesign.theme(),
      darkTheme: GymDesign.theme(Brightness.dark),
      themeMode: mode,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).appBarTheme.systemOverlayStyle!,
        child: widget.showIntro
            ? BrandIntro(
                background: Theme.of(context).scaffoldBackgroundColor,
                child: child!,
              )
            : child!,
      ),
      home: _home(),
    ),
  );
}
