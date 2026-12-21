import 'workout_duration.dart';
import 'exercise_catalog.dart';

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'training_effects.dart';
import 'session_report.dart';
import 'report_card.dart';

import 'system_workout.dart';

import 'figure_picker.dart';
import 'pose_demo.dart';
import 'training_log.dart';
import 'training_history.dart';
import 'workout.dart';

class WorkoutSummary extends StatefulWidget {
  const WorkoutSummary({
    super.key,
    required this.visits,
    this.day,
    required this.rows,
    required this.figure,
    required this.options,
    this.onSaveNote,
  });
  final List<Workout> visits;
  final DateTime? day;
  final List<TrainingSet> rows;
  final DemoFigure figure;
  final GymOptions options;
  final Future<void> Function(String workout, String note)? onSaveNote;
  @override
  State<WorkoutSummary> createState() => _WorkoutSummaryState();
}

class _WorkoutSummaryState extends State<WorkoutSummary> {
  final card = GlobalKey();
  late final TextEditingController noteController = TextEditingController(
    text: widget.visits.length == 1 ? widget.visits.single.note ?? '' : '',
  );
  bool sharing = false, savingNote = false;
  String? noteFeedback;

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  Future<void> saveNote() async {
    final callback = widget.onSaveNote;
    if (callback == null || savingNote) return;
    final note = noteController.text.trim();
    setState(() {
      savingNote = true;
      noteFeedback = null;
    });
    try {
      await callback(widget.visits.single.id, note);
      if (!mounted) return;
      noteController.text = note;
      noteFeedback = note.isEmpty ? '备注已清空' : '备注已保存';
      FocusScope.of(context).unfocus();
    } catch (_) {
      noteFeedback = '备注未保存，请重试';
    } finally {
      if (mounted) setState(() => savingNote = false);
    }
  }

  Widget noteSection() => widget.onSaveNote == null
      ? Text('训练备注：${noteController.text}')
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: noteController,
              readOnly: savingNote,
              minLines: 2,
              maxLines: null,
              onChanged: (_) {
                if (noteFeedback != null) {
                  setState(() => noteFeedback = null);
                }
              },
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: '训练备注',
                hintText: '记录今天的状态、动作感受或下次提醒',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                if (noteFeedback case final message?)
                  Semantics(liveRegion: true, child: Text(message)),
                FilledButton.tonal(
                  onPressed: savingNote ? null : saveNote,
                  child: const Text('保存备注'),
                ),
              ],
            ),
          ],
        );

  Future<void> share() async {
    if (sharing) return;
    setState(() => sharing = true);
    try {
      await Future.wait([
        precacheImage(brandLogo, context),
        precacheImage(AssetImage(widget.figure.front), context),
        precacheImage(AssetImage(widget.figure.back), context),
      ]);
      if (!mounted) return;
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      await workoutChannel.invokeMethod('share', bytes!.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('分享卡未能打开，请重试')));
      }
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visits = widget.visits;
    final day = widget.day;
    final date = day ?? visits.single.start;
    final nextFrom = day ?? visits.single.end;
    final sets = [for (final visit in visits.reversed) ...visit.sets];
    final reports = LiftReport.build(
      sets,
      widget.rows,
      widget.options,
      single:
          day == null ||
          (visits.length == 1 &&
              widget.rows
                      .where((s) => workoutKey(s) == visits.single.id)
                      .length ==
                  sets.length),
    );
    final volume = loadVolume(sets);
    final ids = visits.map((v) => v.id).toSet();
    // Day reports contain only that day's sets. Recover the end marker of a
    // visit spanning midnight before clipping the interval to that day.
    final timing = WorkoutDuration(
      day == null
          ? visits
          : Workout.group(
              widget.rows.where((s) => ids.contains(workoutKey(s))),
            ),
      from: day,
      until: day == null ? null : DateTime(day.year, day.month, day.day + 1),
    );
    Widget summary({bool export = false}) => ReportCard(
      date: date,
      timing: timing,
      reports: reports,
      sets: sets,
      options: widget.options,
      figure: widget.figure,
      export: export,
    );
    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                  ),
                  onPressed: sharing || sets.isEmpty ? null : share,
                  icon: const Icon(Icons.ios_share),
                  label: const Text('分享训练卡'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('完成'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Paint the export behind the opaque page without scrolling the reader.
          if (sharing)
            ExcludeSemantics(
              child: IgnorePointer(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RepaintBoundary(
                      key: card,
                      child: SizedBox(
                        width: 360,
                        height: 450,
                        child: MediaQuery.withNoTextScaling(
                          child: summary(export: true),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        summary(),
                        const SizedBox(height: 20),
                        if (sets.isNotEmpty) ...[
                          if (widget.visits.length == 1 &&
                              (widget.onSaveNote != null ||
                                  noteController.text.isNotEmpty))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: noteSection(),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 4,
                              children: [
                                const Text(
                                  '动作明细',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (volume > 0 &&
                                    reports.any(
                                      (r) => r.best || (r.change ?? 0) > 0,
                                    ))
                                  Text(
                                    '负重总量 ${widget.options.weight(volume)} ${widget.options.unit}',
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final report in reports)
                            _LiftDetail(report, widget.options, widget.figure),
                          const SizedBox(height: 16),
                        ],
                        for (final nextDay in List.generate(
                          7,
                          (i) => (nextFrom.weekday + i) % 7 + 1,
                        ).where(widget.options.days.contains).take(1))
                          Text(
                            [
                              '下次训练日',
                              '周${'一二三四五六日'[nextDay - 1]}',
                              ?widget.options.focusOn(nextDay)?.label,
                            ].join(' · '),
                            textAlign: TextAlign.center,
                          ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiftDetail extends StatelessWidget {
  const _LiftDetail(this.report, this.options, this.figure);
  final DemoFigure figure;
  final LiftReport report;
  final GymOptions options;

  @override
  Widget build(BuildContext context) {
    final change = report.change;
    final next = report.next;
    final same = report.working(report.sets);
    final thumbnail = exerciseThumbnail(report.name, figure);
    return TrainingCard(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (thumbnail != null) ...[
                  Image.asset(
                    thumbnail,
                    width: 48,
                    height: 40,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    perDumbbell(report.name)
                        ? '${report.name} · 单只'
                        : report.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
                Text(
                  '${report.sets.length} 组',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Text(
              '本次     ${setLine(report.sets, options)}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (report.previous.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                '上次     ${setLine(report.previous, options)}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (report.best || change != null) const SizedBox(height: 5),
            if (report.best)
              Text(
                '个人重量新高 · ${options.weight(report.peak)} ${options.unit}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            if (change != null)
              Text(
                '同重量 ${same.length} 组 · ${change == 0 ? '次数持平' : '${signed(change)} 次'}',
                style: TextStyle(
                  color: change > 0
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (next != null) ...[
              Divider(
                height: 24,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              Text(
                '下次     ${sessionTarget(report.sets, options, next.kg, report.sets.last.targetSets ?? 3)}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
