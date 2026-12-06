import '../models/exercise_model.dart';

class SeedExercise {
  const SeedExercise(this.name, this.muscle, this.variations);
  final String name;
  final MuscleGroup muscle;
  final List<String> variations;
}

String slugify(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

/// Starter exercise library. Each variation is tracked separately.
/// Bodyweight movements log weight 0 (or added weight) and do not produce
/// weight-based PRs.
const List<SeedExercise> exerciseLibrary = [
  // Chest
  SeedExercise('Bench Press', MuscleGroup.chest, [
    'Barbell Bench Press',
    'Decline Bench Press',
    'Dumbbell Bench Press',
  ]),
  SeedExercise('Incline Press', MuscleGroup.chest, [
    'Incline Dumbbell Press',
    'Incline Barbell Press',
  ]),
  SeedExercise('Chest Press', MuscleGroup.chest, ['Machine Chest Press']),
  SeedExercise('Chest Fly', MuscleGroup.chest, ['Dumbbell Fly', 'Cable Fly']),
  SeedExercise('Push-up', MuscleGroup.chest, ['Push-up']),
  // Back
  SeedExercise('Lat Pulldown', MuscleGroup.back, [
    'Lat Pulldown',
    'Close-Grip Lat Pulldown',
  ]),
  SeedExercise('Row', MuscleGroup.back, [
    'Barbell Row',
    'Dumbbell Row',
    'Seated Cable Row',
  ]),
  SeedExercise('Pull-up', MuscleGroup.back, ['Pull-up', 'Chin-up']),
  SeedExercise('Deadlift', MuscleGroup.back, ['Conventional Deadlift']),
  // Shoulders
  SeedExercise('Shoulder Press', MuscleGroup.shoulders, [
    'Dumbbell Shoulder Press',
    'Barbell Overhead Press',
  ]),
  SeedExercise('Lateral Raise', MuscleGroup.shoulders, ['Lateral Raises']),
  SeedExercise('Rear Delt Fly', MuscleGroup.shoulders, ['Rear Delt Fly']),
  // Biceps
  SeedExercise('Curl', MuscleGroup.biceps, [
    'Barbell Curl',
    'Dumbbell Curl',
    'Hammer Curl',
  ]),
  // Triceps
  SeedExercise(
      'Triceps Pushdown', MuscleGroup.triceps, ['Triceps Pushdown']),
  SeedExercise('Triceps Extension', MuscleGroup.triceps, [
    'Overhead Triceps Extension',
    'Skull Crusher',
  ]),
  // Legs
  SeedExercise('Squat', MuscleGroup.legs, ['Barbell Squat', 'Goblet Squat']),
  SeedExercise('Leg Press', MuscleGroup.legs, ['Leg Press']),
  SeedExercise(
      'Romanian Deadlift', MuscleGroup.legs, ['Romanian Deadlift']),
  SeedExercise('Lunge', MuscleGroup.legs, ['Walking Lunge']),
  SeedExercise('Leg Curl', MuscleGroup.legs, ['Leg Curl']),
  SeedExercise('Leg Extension', MuscleGroup.legs, ['Leg Extension']),
  SeedExercise('Calf Raise', MuscleGroup.legs, ['Standing Calf Raise']),
  // Abs
  SeedExercise('Crunch', MuscleGroup.abs, ['Crunch', 'Cable Crunch']),
  SeedExercise('Leg Raise', MuscleGroup.abs, ['Hanging Leg Raise']),
  // Full body
  SeedExercise('Kettlebell Swing', MuscleGroup.fullBody, ['Kettlebell Swing']),
  SeedExercise('Thruster', MuscleGroup.fullBody, ['Barbell Thruster']),
];
