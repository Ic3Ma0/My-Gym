import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'bench_motion.dart';
import 'exercise_catalog.dart';
import 'exercise_motion.dart';
import 'motion_clips.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'pose_demo.dart';

const guideAsset = 'assets/exercise-guides/guides.json';

void openExerciseGuide(
  BuildContext context,
  Exercise exercise,
  DemoFigure figure,
) {
  final floor = context.findAncestorWidgetOfExactType<FloorTheme>() != null;
  Widget guide(BuildContext _) =>
      ExerciseGuide(exercise: exercise, figure: figure);
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: floor ? floorRoute(guide) : guide));
}

class GuideText {
  const GuideText(this.target, this.steps, this.sourceId);
  final String target;
  final List<String> steps;
  final String? sourceId;
}

Map<String, GuideText> parseGuides(String input) => {
  for (final row in (jsonDecode(input) as List).cast<Map<String, dynamic>>())
    row['name'] as String: GuideText(
      row['target'] as String,
      (row['steps'] as List).cast<String>(),
      row['id'] as String?,
    ),
};

class ExerciseGuide extends StatefulWidget {
  const ExerciseGuide({
    super.key,
    required this.exercise,
    required this.figure,
  });
  final DemoFigure figure;
  final Exercise exercise;
  @override
  State<ExerciseGuide> createState() => _ExerciseGuideState();
}

class _ExerciseGuideState extends State<ExerciseGuide> {
  bool collapsed = false;
  late Future<Map<String, GuideText>> guides;
  Future<Map<String, GuideText>> load() =>
      DefaultAssetBundle.of(context)
          .loadStructuredData(guideAsset, (text) async => parseGuides(text));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    guides = load();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.exercise;
    final interactive =
        motionClip(e.name, widget.figure) != null ||
        motionClips.containsKey(e.name) ||
        exerciseMotions.containsKey(e.name) &&
            (widget.figure == DemoFigure.male || benchAngle(e.name) != null);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('动作指导')),
      body: SafeArea(
        child: FutureBuilder<Map<String, GuideText>>(
          future: guides,
          builder: (context, state) {
            if (state.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      guides = load();
                    });
                  },
                  child: const Text('动作说明读取失败，点此重试'),
                ),
              );
            }
            if (!state.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final guide =
                state.requireData[e.name] ??
                (e.expanded
                    ? GuideText(
                        e.details!.primaryMuscle,
                        const [],
                        e.aliases.first,
                      )
                    : null);
            if (guide == null) return const Center(child: Text('这个动作暂时没有指导。'));
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                  children: [
                    Text(
                      e.name,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${e.region} · ${e.equipment}',
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '主练肌群',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(guide.target, style: theme.textTheme.titleLarge),
                    const Divider(height: 36),
                    if (interactive) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () =>
                              setState(() => collapsed = !collapsed),
                          label: Text(collapsed ? '展开演示' : '收起演示'),
                          icon: Icon(
                            collapsed ? Icons.expand_more : Icons.expand_less,
                          ),
                        ),
                      ),
                      if (!collapsed)
                        BenchMotion(
                          key: ValueKey(e.name),
                          name: e.name,
                          figure: widget.figure,
                        ),
                    ] else if (poseDemos[e.name] case final demo?)
                      PoseDemo(demo: demo, figure: widget.figure),
                    if (isAssistedPullUp(e.name) || e.name == '引体向上')
                      Text(
                        isAssistedPullUp(e.name)
                            ? '记录机器的辅助重量。同样次数下，辅助越少越好。'
                            : '自重只记次数。额外挂重时，请选「负重引体向上」。',
                      ),
                    if (e.expanded) ...[
                      if (!interactive) const Text('当前形象暂无演示，仍可正常记录。'),
                      const SizedBox(height: 16),
                      Text('记录方式', style: theme.textTheme.titleLarge),
                      Text(
                        '${e.supportsLoad ? "${e.loadLabel} × " : ""}${measureLabel(e.unit)}',
                      ),
                      if (e.details!.secondaryMuscles.isNotEmpty)
                        Text('协同肌群 · ${e.details!.secondaryMuscles.join("、")}'),
                      if (e.details!.additionalEquipment.isNotEmpty)
                        Text(
                          '还需 · ${e.details!.additionalEquipment.join("、")}',
                        ),
                      Text(e.aliases[1], style: theme.textTheme.bodySmall),
                    ] else if (interactive ||
                        !poseDemos.containsKey(e.name)) ...[
                      if (interactive) const SizedBox(height: 16),
                      Text('动作步骤', style: theme.textTheme.titleLarge),
                      for (final (index, step) in guide.steps.indexed)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${index + 1}.',
                                  style: TextStyle(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  step,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (guide.sourceId == null) ...[
                        const Divider(height: 36),
                        Text(
                          '步骤来源：My Gym 自编',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
