import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/week/history_undo.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final replace in [false, true]) {
    testWidgets('单调钟先到期，父级重建不穿透，延迟通知不续期或遮住新撤销 replace=$replace', (t) async {
      var elapsed = Duration.zero;
      final undo = HistoryUndo(elapsed: () => elapsed);
      addTearDown(undo.dispose);
      final day = DateTime(2026, 12, 26);
      final row = TrainingSet('卧推', 20, 8, day, workout: 'am');
      final first = HistoryDeletion([row], [row], 0);
      final second = HistoryDeletion([row], [row], 1);
      final restored = <HistoryDeletion>[];
      var edits = 0;
      late StateSetter rebuild;
      undo.remember(first);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, update) {
                rebuild = update;
                return Column(
                  children: [
                    const Spacer(),
                    SizedBox(
                      height: 68,
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => edits++,
                        child: const Text('编辑'),
                      ),
                    ),
                    HistoryUndoSlot(undo: undo, day: day, onUndo: restored.add),
                  ],
                );
              },
            ),
          ),
        ),
      );
      final slot = find.byType(HistoryUndoSlot);
      final button = find.widgetWithText(TextButton, '撤销');
      elapsed = const Duration(milliseconds: 4999);
      await t.pump(elapsed);
      final old = t.widget<TextButton>(button).onPressed!;
      final target = t.getCenter(button);
      final bounds = t.getRect(slot);
      elapsed = const Duration(seconds: 5);
      rebuild(() {});
      await t.pump();
      expect(button, findsNothing);
      expect(undo.latest(day), isNull);
      expect(t.getRect(slot), bounds);
      old();
      await t.tapAt(target);
      expect(edits, 0);
      expect(restored, isEmpty);

      if (replace) undo.remember(second);
      // Dispatch the old timer a millisecond after the rebuild.
      await t.pump(const Duration(milliseconds: 1));
      if (replace) {
        expect(find.text('已删除第 2 组'), findsOneWidget);
        await t.tap(button);
        expect(restored, [second]);
      }
      await t.pump(const Duration(milliseconds: 598));
      expect(t.getRect(slot), bounds);
      await t.pump(const Duration(milliseconds: 1));
      if (replace) {
        expect(find.text('已删除第 2 组'), findsOneWidget);
        old();
        expect(restored, [second]);
      } else {
        expect(t.getSize(slot).height, 0);
        await t.tapAt(target);
        expect(edits, 1);
      }
    });
  }
}
