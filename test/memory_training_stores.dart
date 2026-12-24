import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/today_training_plan.dart';

class MemoryGym extends GymStore {
  GymOptions options = const GymOptions();
  @override
  Future<GymOptions> readOptions() async => options;
  @override
  Future<void> saveOptions(GymOptions value) async {
    options = value;
  }

  Set<String> excluded = {};
  @override
  Future<Set<String>> readExcluded() async => {...excluded};
  @override
  Future<void> saveExcluded(Set<String> value) async => excluded = {...value};
}

class _MemoryPlan extends TodayTrainingPlan {
  DateTime? savedDay;
  TodayArrangement stored = const TodayArrangement({});
  @override
  Future<TodayArrangement> layout(DateTime day) async =>
      savedDay == DateTime(day.year, day.month, day.day)
      ? stored
      : const TodayArrangement({});

  @override
  Future<void> save(
    DateTime day,
    Set<String> names, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    savedDay = DateTime(day.year, day.month, day.day);
    stored = TodayArrangement({...names}, [...order], {...removed});
  }
}

class MemoryLog extends TrainingLog {
  @override
  final TodayTrainingPlan todayPlan = _MemoryPlan();
  List<TrainingSet> rows = [];
  // This fake has no native inbox or durable suppression markers.
  @override
  Future<void> stageEventRemoval(
    List<TrainingSet> original,
    Set<String> removed,
  ) async {}
  @override
  Future<List<TrainingSet>> read() async => rows;
  @override
  Future<void> save(List<TrainingSet> sets) async => rows = sets;
}
