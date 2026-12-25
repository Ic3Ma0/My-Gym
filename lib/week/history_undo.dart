import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../training_log.dart';
import '../training_overview.dart';
import '../workout.dart';

/// Only the removed rows are replayed. The rest of the visit can still be
/// edited and native sets can arrive while the undo button is visible.
class HistoryDeletion {
  HistoryDeletion(
    List<TrainingSet> source,
    List<TrainingSet> targets,
    int? index,
  ) : visit = workoutKey(targets.first),
      day = trainingDay(targets.first.time),
      name = targets.first.exercise,
      label = index == null
          ? '已删除${targets.first.exercise}'
          : '已删除第 ${index + 1} 组' {
    final selected = targets.toSet();
    final ties = {for (final row in targets) row.time: 0};
    _carrierTime = source
        .where((s) => workoutKey(s) == visit && !selected.contains(s))
        .firstOrNull
        ?.time;
    for (final row in source) {
      final rank = ties[row.time];
      if (rank == null) continue;
      ties[row.time] = rank + 1;
      if (selected.contains(row)) {
        _removed.add((row, rank));
      } else if (_ordinary(row)) {
        _survivors[row.time] = (_survivors[row.time] ?? 0) + 1;
      }
    }
  }

  final String visit, name, label;
  final DateTime day;
  late final DateTime? _carrierTime;
  bool _inheritedNote = false;
  final _removed = <(TrainingSet, int)>[];

  final _survivors = <DateTime, int>{};

  bool _ordinary(TrainingSet row) =>
      row.eventId == null && row.exercise == name && workoutKey(row) == visit;

  // A reopened sheet may already contain some or all of the deleted sets.
  // Native IDs are unique. For ordinary sets reserve the surviving siblings
  // first, then match restored occurrences, including edits to weight or reps.
  Set<TrainingSet> _alreadyPresent(List<TrainingSet> current) {
    final ids = {for (final s in current) ?s.eventId};
    final found = <TrainingSet>{};
    final groups = <DateTime, List<TrainingSet>>{};
    for (final (row, _) in _removed) {
      if (row.eventId == null) {
        (groups[row.time] ??= []).add(row);
      } else if (ids.contains(row.eventId)) {
        found.add(row);
      }
    }
    final existing = <DateTime, List<TrainingSet>>{};
    for (final row in current) {
      if (groups.containsKey(row.time) && _ordinary(row)) {
        (existing[row.time] ??= []).add(row);
      }
    }
    for (final MapEntry(key: time, value: present) in existing.entries) {
      final candidates = groups[time]!;
      var count = present.length - (_survivors[time] ?? 0);
      if (count <= 0) continue;
      for (final s in present) {
        final i = candidates.indexWhere(
          (r) => r.kg == s.kg && r.reps == s.reps,
        );
        if (i < 0) continue;
        found.add(candidates.removeAt(i));
        if (--count == 0) break;
      }
      found.addAll(candidates.take(count));
    }
    return found;
  }

  List<TrainingSet> apply(List<TrainingSet> source) {
    final selected = _removed.map((e) => e.$1).toSet();
    final next = source.where((row) => !selected.contains(row)).toList();
    final last = next.indexWhere((row) => workoutKey(row) == visit);
    if (last >= 0) {
      for (final (row, _) in _removed) {
        if (row.finished case final end?) next[last] = next[last].finish(end);
        if (row.note.isNotEmpty) next[last] = next[last].noted(row.note);
      }
    }
    return next;
  }

  List<TrainingSet> restore(List<TrainingSet> current) {
    final present = _alreadyPresent(current);
    final next = [...current];
    bool newer(TrainingSet carrier, TrainingSet row) =>
        carrier.time != _carrierTime && carrier.time.isAfter(row.time);

    // Replay in log order. A later date of this visit may have already
    // been restored separately, in which case it keeps the session metadata.
    for (final (original, rank) in _removed) {
      if (present.contains(original)) continue;
      var row = original;
      if (row.note.isNotEmpty) {
        final i = next.indexWhere(
          (s) => workoutKey(s) == visit && s.note.isNotEmpty,
        );
        if (i < 0 &&
            (_carrierTime != null || _inheritedNote) &&
            current.any((s) => workoutKey(s) == visit)) {
          // This visit survived the deletion but its transferred note was cleared.
          row = row.noted('');
        } else if (i >= 0) {
          if (newer(next[i], row) || next[i].note != row.note) {
            row = row.noted('');
          } else {
            next[i] = next[i].noted('');
          }
        }
      }
      if (row.finished != null) {
        final i = next.indexWhere(
          (s) => workoutKey(s) == visit && s.finished != null,
        );
        if (i >= 0) {
          if (newer(next[i], row) || next[i].finished != row.finished) {
            row = row.withoutFinish();
          } else {
            next[i] = next[i].withoutFinish();
          }
        }
      }
      // An equal-time sibling may even have identical weight and reps.
      var skip = rank;
      final i = next.indexWhere(
        (s) => s.time.isBefore(row.time) || (s.time == row.time && skip-- == 0),
      );
      next.insert(i < 0 ? next.length : i, row);
    }
    return next;
  }
}

/// Navigation owns the timers across tab switches. Only a matching Week
/// date can present an entry, and each deletion retains its own deadline.
class HistoryUndo extends ChangeNotifier {
  HistoryUndo({Duration Function()? elapsed})
    : _elapsed = elapsed ?? _monotonic();
  static Duration Function() _monotonic() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  static const _window = Duration(seconds: 5);
  final Duration Function() _elapsed;
  final _pending = <HistoryDeletion, ({Timer timer, Duration deadline})>{};
  bool _disposed = false;

  HistoryDeletion? latest(DateTime day) {
    // A stalled event loop can dispatch a tap before the expired timer.
    final now = _elapsed();
    return _pending.entries
        .where((e) => e.key.day == day && now < e.value.deadline)
        .lastOrNull
        ?.key;
  }

  void remember(HistoryDeletion entry, {List<TrainingSet> saved = const []}) {
    if (_disposed) return;
    // The log can transfer a note to an incoming set during the delete.
    entry._inheritedNote = saved.any(
      (s) => s.note.isNotEmpty && workoutKey(s) == entry.visit,
    );
    _pending[entry]?.timer.cancel();
    _pending[entry] = (
      deadline: _elapsed() + _window,
      timer: Timer(_window, () => forget(entry)),
    );
    notifyListeners();
  }

  void forget(HistoryDeletion entry) {
    if (_pending.remove(entry) case final pending?) {
      pending.timer.cancel();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final pending in _pending.values) {
      pending.timer.cancel();
    }
    _pending.clear();
    super.dispose();
  }
}

class HistoryUndoBar extends StatelessWidget {
  const HistoryUndoBar({super.key, required this.entry, required this.onUndo});
  final HistoryDeletion entry;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      MediaQuery.sizeOf(context).width <= 360 ? 9 : 14,
      6,
      MediaQuery.sizeOf(context).width <= 360 ? 9 : 14,
      12,
    ),
    child: Material(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xff36383d)
          : const Color(0xff191a1c),
      borderRadius: BorderRadius.circular(13),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(
          children: [
            const SizedBox(width: 13),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  entry.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ),
            TextButton(
              onPressed: onUndo,
              child: const Text(
                '撤销',
                style: TextStyle(
                  color: Color(0xfff2d69d),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
