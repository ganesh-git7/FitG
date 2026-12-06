enum MuscleGroup {
  chest('chest', 'Chest'),
  back('back', 'Back'),
  shoulders('shoulders', 'Shoulders'),
  biceps('biceps', 'Biceps'),
  triceps('triceps', 'Triceps'),
  legs('legs', 'Legs'),
  abs('abs', 'Abs'),
  fullBody('full_body', 'Full body');

  const MuscleGroup(this.db, this.label);
  final String db;
  final String label;

  static MuscleGroup fromDb(String v) =>
      MuscleGroup.values.firstWhere((m) => m.db == v);
}

/// A specific variation of an exercise. Progress and PRs are tracked per
/// variation (e.g. "Incline Dumbbell Press" is separate from "Barbell Bench
/// Press").
class ExerciseVariation {
  const ExerciseVariation({
    required this.id,
    required this.exerciseId,
    required this.name,
    required this.exerciseName,
    required this.muscle,
    required this.isCustom,
  });

  final String id;
  final String exerciseId;
  final String name;

  /// The exercise family, e.g. "Bench Press".
  final String exerciseName;
  final MuscleGroup muscle;
  final bool isCustom;

  factory ExerciseVariation.fromRow(Map<String, Object?> r) => ExerciseVariation(
        id: r['id'] as String,
        exerciseId: r['exercise_id'] as String,
        name: r['name'] as String,
        exerciseName: r['exercise_name'] as String,
        muscle: MuscleGroup.fromDb(r['muscle_group'] as String),
        isCustom: (r['is_custom'] as int) == 1,
      );
}
