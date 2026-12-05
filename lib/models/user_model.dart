import '../core/constants/enums.dart';

class UserProfile {
  const UserProfile({
    required this.name,
    required this.age,
    required this.sex,
    required this.weightKg,
    required this.heightCm,
    required this.activityLevel,
    required this.goal,
    required this.weightUnit,
  });

  final String name;
  final int age;
  final Sex sex;
  final double weightKg;
  final double heightCm;
  final ActivityLevel activityLevel;
  final FitnessGoal goal;
  final WeightUnit weightUnit;

  Map<String, Object?> toMap() => {
        'name': name,
        'age': age,
        'sex': sex.name,
        'weight_kg': weightKg,
        'height_cm': heightCm,
        'activity_level': activityLevel.name,
        'goal': goal.name,
        'weight_unit': weightUnit.name,
      };

  factory UserProfile.fromMap(Map<String, Object?> m) => UserProfile(
        name: m['name'] as String,
        age: m['age'] as int,
        sex: Sex.values.byName(m['sex'] as String),
        weightKg: (m['weight_kg'] as num).toDouble(),
        heightCm: (m['height_cm'] as num).toDouble(),
        activityLevel:
            ActivityLevel.values.byName(m['activity_level'] as String),
        goal: FitnessGoal.values.byName(m['goal'] as String),
        weightUnit: WeightUnit.values.byName(m['weight_unit'] as String),
      );
}

/// One row of target history: the targets that applied from [effectiveFrom].
class TargetSnapshot {
  const TargetSnapshot({
    required this.effectiveFrom,
    required this.calorieTarget,
    required this.proteinTargetG,
    required this.weightKg,
  });

  final DateTime effectiveFrom;
  final int calorieTarget;
  final int proteinTargetG;
  final double weightKg;
}
