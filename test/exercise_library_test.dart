import 'package:fitg/models/exercise_model.dart';
import 'package:fitg/services/exercise_library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final variations = [
    for (final e in exerciseLibrary) ...e.variations,
  ];

  test('all muscle groups have exercises', () {
    for (final m in MuscleGroup.values) {
      expect(exerciseLibrary.any((e) => e.muscle == m), isTrue, reason: m.label);
    }
  });

  test('seed ids are unique', () {
    final names = exerciseLibrary.map((e) => e.name.toLowerCase()).toList();
    expect(names.toSet().length, names.length);
    final ids = [
      for (final e in exerciseLibrary)
        for (final v in e.variations) '${slugify(e.name)}__${slugify(v)}',
    ];
    expect(ids.toSet().length, ids.length);
  });

  test('spec example exercises are present', () {
    for (final name in [
      'Barbell Bench Press', 'Incline Dumbbell Press', 'Decline Bench Press',
      'Machine Chest Press', 'Lat Pulldown', 'Close-Grip Lat Pulldown',
      'Barbell Row', 'Dumbbell Row', 'Barbell Squat', 'Leg Press',
      'Romanian Deadlift', 'Dumbbell Shoulder Press', 'Lateral Raises',
      'Barbell Curl', 'Hammer Curl', 'Triceps Pushdown',
    ]) {
      expect(variations, contains(name));
    }
  });

  test('slugify', () {
    expect(slugify('Close-Grip Lat Pulldown'), 'close_grip_lat_pulldown');
    expect(slugify(' Push-up '), 'push_up');
  });
}
