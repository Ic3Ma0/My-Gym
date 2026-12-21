import 'training_log.dart';
import 'workout.dart';

/// A draft belongs to this navigation stack only. Never manufacture a set to
/// make a newly selected exercise resumable.
class FloorTrainingSession {
  FloorTrainingSession(this.id, this.name, this.kg, this.reps, this.recorded);
  final String id, name;
  final double kg;
  final int reps;
  final bool recorded;

  bool valid(List<TrainingSet> rows, DateTime now) {
    final active = Workout.active(rows, now);
    if (active != null) return active.id == id;
    final start = DateTime.tryParse(id);
    return !recorded &&
        start != null &&
        now.difference(start).inHours < 12 &&
        !rows.any((row) => row.workout == id);
  }
}
