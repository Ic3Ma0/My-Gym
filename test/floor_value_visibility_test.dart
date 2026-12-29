import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_rest_panel.dart';
import 'package:forty_five_lb/floor_training_session.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:forty_five_lb/system_workout.dart';
import 'package:forty_five_lb/training_page.dart';

import 'memory_training_stores.dart';

void main() {
  const name = '平板杠铃卧推';
  for (final (size, scale) in const [
    (Size(320, 568), 1.6),
    (Size(320, 568), 2.0),
    (Size(360, 640), 1.3),
    (Size(393, 852), 1.0),
  ]) {
    for (final brightness in Brightness.values) {
      for (final offer in [true, false]) {
        testWidgets('$size $scale $brightness 提示 $offer 首组与休息直接改值保存', (
          t,
        ) async {
          final log = MemoryLog();
          await t.binding.setSurfaceSize(size);
          final messenger = t.binding.defaultBinaryMessenger;
          RestNotification.debugEnabled = true;
          addTearDown(() async {
            RestNotification.debugEnabled = null;
            messenger.setMockMethodCallHandler(workoutChannel, null);
            messenger.setMockMethodCallHandler(RestNotification.channel, null);
            await t.binding.setSurfaceSize(null);
          });
          messenger.setMockMethodCallHandler(
            workoutChannel,
            (call) async => call.method == 'restOffer' && offer,
          );
          messenger.setMockMethodCallHandler(RestNotification.channel, (
            call,
          ) async {
            if (call.method != 'start') return null;
            return jsonEncode({
              ...call.arguments as Map,
              'end': DateTime.now().millisecondsSinceEpoch + 90000,
            });
          });
          await t.pumpWidget(
            MaterialApp(
              theme: GymDesign.theme(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: const EdgeInsets.only(top: 24, bottom: 24),
                  viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: !offer,
                ),
                child: child!,
              ),
              home: TrainingPage(
                initialExercise: name,
                figure: DemoFigure.male,
                log: log,
                draft: FloorTrainingSession(
                  DateTime.now().toUtc().toIso8601String(),
                  name,
                  20,
                  9,
                  false,
                ),
                showNavigation: true,
                onLeave: (_, _) {},
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(find.text('开启'), offer ? findsOneWidget : findsNothing);
          final weight = find.byTooltip('选择重量档位');
          final reps = find.byTooltip('输入次数');
          void check(int group, int kg, int count) {
            final save = find.text('第 $group 组');
            expect(save.hitTestable(), findsOneWidget);
            expect(t.getBottomLeft(save).dy, lessThan(size.height - 24));
            for (final (value, field) in [(kg, weight), (count, reps)]) {
              final label = find.descendant(
                of: field,
                matching: find.text('$value'),
              );
              expect(label.hitTestable(), findsOneWidget);
              final rect = t.getRect(label);
              expect(rect.top, greaterThan(24));
              expect(rect.bottom, lessThan(t.getTopLeft(save).dy));
            }
            expect(
              find.bySemanticsLabel('记下第 $group 组 · $kg kg × $count 次'),
              findsOneWidget,
            );
          }

          check(1, 20, 9);
          if (!offer) {
            await t.tap(find.byTooltip('增加次数'));
            await t.pumpAndSettle();
            check(1, 20, 10);
            await t.tap(find.byTooltip('减少次数'));
            await t.pumpAndSettle();
            check(1, 20, 9);
          }
          await t.tap(find.text('第 1 组'));
          await t.pumpAndSettle();
          expect(log.rows.single.summary, '20 kg × 9 次');
          expect(find.byType(FloorRestPanel), findsOneWidget);
          expect(find.byTooltip('跳过休息').hitTestable(), findsOneWidget);
          expect(find.text(name), findsNothing);
          expect(find.text('上一组'), findsNothing);
          expect(find.text('20 kg × 9 次'), findsNothing);
          check(2, 20, 9);
          await t.tap(find.byTooltip('增加重量'));
          await t.pumpAndSettle();
          await t.drag(reps, const Offset(30, 0));
          await t.pumpAndSettle();
          check(2, 25, 8);
          await t.tap(find.byTooltip('减少次数'));
          await t.pumpAndSettle();
          check(2, 25, 7);
          expect(find.text('20 kg × 9 次'), findsNothing);
          await t.tap(find.text('第 2 组'));
          await t.pumpAndSettle();
          expect(find.text('25 kg × 7 次'), findsNothing);
          expect(log.rows.map((s) => s.summary), [
            '25 kg × 7 次',
            '20 kg × 9 次',
          ]);
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
