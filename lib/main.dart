import 'package:material_ui/material_ui.dart';

import 'brand_intro.dart';
import 'brand_theme.dart';
import 'figure_picker.dart';
import 'figure_store.dart';
import 'navigation_home.dart';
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
  DemoFigure? _figure;
  bool _loading = true;
  bool _readFailed = false;

  @override
  void initState() {
    super.initState();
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
      figure: _figure ?? DemoFigure.male,
      onSaveFigure: _save,
      log: widget.log,
      gymStore: widget.gymStore,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'My Gym',
    theme: buildBrandTheme(),
    home: _home(),
  );
}
