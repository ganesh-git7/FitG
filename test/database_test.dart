// Uses sqflite_common_ffi, which needs the native SQLite library on the host
// machine (present on most Linux/macOS/Windows dev setups).
import 'package:fitg/core/constants/enums.dart';
import 'package:fitg/database/database_helper.dart';
import 'package:fitg/models/user_model.dart';
import 'package:fitg/services/calorie_calculator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

UserProfile profile(double kg) => UserProfile(
      name: 'Test',
      age: 30,
      sex: Sex.male,
      weightKg: kg,
      heightCm: 180,
      activityLevel: ActivityLevel.moderate,
      goal: FitnessGoal.maintain,
      weightUnit: WeightUnit.kg,
    );

NutritionTargets targets(UserProfile p) => CalorieCalculator.compute(
      sex: p.sex,
      weightKg: p.weightKg,
      heightCm: p.heightCm,
      age: p.age,
      activity: p.activityLevel,
      goal: p.goal,
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper db;
  setUp(() => db = DatabaseHelper.inMemory());
  tearDown(() => db.close());

  test('profile saves and loads', () async {
    expect(await db.getProfile(), isNull);
    final p = profile(80);
    await db.saveProfile(p, targets(p));
    final loaded = await db.getProfile();
    expect(loaded?.name, 'Test');
    expect(loaded?.weightKg, 80);
  });

  test('updating the profile keeps old target history', () async {
    final a = profile(80);
    await db.saveProfile(a, targets(a));
    final b = profile(75);
    await db.saveProfile(b, targets(b));

    final history = await db.getTargetHistory();
    expect(history.length, 2);
    expect(history.first.weightKg, 80);
    expect(history.first.calorieTarget, targets(a).calorieTarget);
    expect(history.last.weightKg, 75);
  });

  test('foreign keys are enforced', () async {
    final d = await db.database;
    expect(
      () => d.insert('food_components', {
        'id': 'x',
        'food_entry_id': 'missing',
        'name': 'n',
        'weight_g': 1,
        'calories': 1,
        'protein_g': 1,
        'carbs_g': 1,
        'fat_g': 1,
        'created_at': 'now',
      }),
      throwsA(isA<Exception>()),
    );
  });

  test('deleteAllData clears everything', () async {
    final p = profile(80);
    await db.saveProfile(p, targets(p));
    await db.deleteAllData();
    expect(await db.getProfile(), isNull);
    expect(await db.getTargetHistory(), isEmpty);
  });
}
