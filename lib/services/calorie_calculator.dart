import '../core/constants/enums.dart';

class NutritionTargets {
  const NutritionTargets({
    required this.bmi,
    required this.bmiCategory,
    required this.bmr,
    required this.tdee,
    required this.calorieTarget,
    required this.proteinTargetG,
    required this.safeFloorApplied,
  });

  final double bmi;
  final String bmiCategory;
  final double bmr;
  final double tdee;
  final int calorieTarget;
  final int proteinTargetG;

  /// True when the goal-based target was raised to a minimum safe floor.
  final bool safeFloorApplied;
}

/// All numbers here are estimates, not exact measurements.
class CalorieCalculator {
  static const int minCaloriesMale = 1500;
  static const int minCaloriesFemale = 1200;

  static double bmi(double weightKg, double heightCm) {
    final m = heightCm / 100.0;
    return weightKg / (m * m);
  }

  static String bmiCategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25) return 'Normal range';
    if (bmi < 30) return 'Overweight range';
    return 'Obesity range';
  }

  /// Mifflin-St Jeor equation.
  static double bmr({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int age,
  }) {
    final base = 10 * weightKg + 6.25 * heightCm - 5 * age;
    return sex == Sex.male ? base + 5 : base - 161;
  }

  static double tdee(double bmr, ActivityLevel level) => bmr * level.factor;

  static NutritionTargets compute({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int age,
    required ActivityLevel activity,
    required FitnessGoal goal,
  }) {
    final b = bmr(sex: sex, weightKg: weightKg, heightCm: heightCm, age: age);
    final t = tdee(b, activity);
    var target = t * (1 + goal.calorieAdjustment);
    var floorApplied = false;

    // Only protect against too-aggressive deficits.
    if (goal.calorieAdjustment < 0) {
      final floor =
          (sex == Sex.male ? minCaloriesMale : minCaloriesFemale).toDouble();
      if (target < floor) {
        target = floor;
        floorApplied = true;
      }
    }

    final bmiValue = bmi(weightKg, heightCm);
    return NutritionTargets(
      bmi: bmiValue,
      bmiCategory: bmiCategory(bmiValue),
      bmr: b,
      tdee: t,
      calorieTarget: target.round(),
      proteinTargetG: (weightKg * goal.proteinPerKg).round(),
      safeFloorApplied: floorApplied,
    );
  }
}
