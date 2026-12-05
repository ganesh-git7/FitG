import 'package:fitg/core/constants/enums.dart';
import 'package:fitg/services/calorie_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BMR male (Mifflin-St Jeor)', () {
    // 10*80 + 6.25*180 - 5*30 + 5 = 1780
    expect(
      CalorieCalculator.bmr(
          sex: Sex.male, weightKg: 80, heightCm: 180, age: 30),
      closeTo(1780, 0.001),
    );
  });

  test('BMR female (Mifflin-St Jeor)', () {
    // 600 + 1031.25 - 125 - 161 = 1345.25
    expect(
      CalorieCalculator.bmr(
          sex: Sex.female, weightKg: 60, heightCm: 165, age: 25),
      closeTo(1345.25, 0.001),
    );
  });

  test('BMI and category', () {
    final b = CalorieCalculator.bmi(80, 180);
    expect(b, closeTo(24.69, 0.01));
    expect(CalorieCalculator.bmiCategory(b), 'Normal range');
    expect(CalorieCalculator.bmiCategory(17), 'Underweight');
    expect(CalorieCalculator.bmiCategory(27), 'Overweight range');
    expect(CalorieCalculator.bmiCategory(31), 'Obesity range');
  });

  test('TDEE uses activity multiplier', () {
    expect(CalorieCalculator.tdee(1780, ActivityLevel.moderate),
        closeTo(2759, 0.001));
  });

  group('goal targets', () {
    NutritionTargets run(FitnessGoal g) => CalorieCalculator.compute(
          sex: Sex.male,
          weightKg: 80,
          heightCm: 180,
          age: 30,
          activity: ActivityLevel.moderate,
          goal: g,
        );

    test('maintain', () {
      final t = run(FitnessGoal.maintain);
      expect(t.calorieTarget, 2759);
      expect(t.proteinTargetG, 128);
    });
    test('lose fat', () {
      final t = run(FitnessGoal.loseFat);
      expect(t.calorieTarget, 2207);
      expect(t.proteinTargetG, 160);
      expect(t.safeFloorApplied, isFalse);
    });
    test('build muscle', () {
      expect(run(FitnessGoal.buildMuscle).calorieTarget, 3035);
    });
    test('recomposition', () {
      expect(run(FitnessGoal.recomposition).calorieTarget, 2621);
    });
  });

  test('safe floor applies to aggressive deficits', () {
    final t = CalorieCalculator.compute(
      sex: Sex.female,
      weightKg: 45,
      heightCm: 150,
      age: 50,
      activity: ActivityLevel.sedentary,
      goal: FitnessGoal.loseFat,
    );
    expect(t.calorieTarget, 1200);
    expect(t.safeFloorApplied, isTrue);
  });

  test('lb conversion round-trips', () {
    final kg = WeightUnit.lb.toKg(176);
    expect(kg, closeTo(79.83, 0.01));
    expect(WeightUnit.lb.fromKg(kg), closeTo(176, 0.001));
  });
}
