import 'package:fitg/core/utilities/dates.dart';
import 'package:fitg/models/nutrition_model.dart';
import 'package:fitg/models/user_model.dart';
import 'package:fitg/services/bundled_foods.dart';
import 'package:fitg/services/target_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

TargetSnapshot snap(DateTime t, int kcal) => TargetSnapshot(
      effectiveFrom: t,
      calorieTarget: kcal,
      proteinTargetG: 100,
      weightKg: 80,
    );

void main() {
  group('Macros', () {
    test('scale and add', () {
      const m = Macros(calories: 130, protein: 2.7, carbs: 28.2, fat: 0.3);
      final s = m.scale(2.5);
      expect(s.calories, closeTo(325, 1e-9));
      expect(s.protein, closeTo(6.75, 1e-9));
      final sum = m + m;
      expect(sum.carbs, closeTo(56.4, 1e-9));
    });

    test('inconsistency warning', () {
      expect(
        const Macros(calories: 500, protein: 10, carbs: 10, fat: 5)
            .looksInconsistent,
        isTrue,
      );
      expect(
        const Macros(calories: 580, protein: 32, carbs: 75, fat: 16)
            .looksInconsistent,
        isFalse,
      );
      expect(const Macros(calories: 20).looksInconsistent, isFalse);
    });

    test('FoodItem.forWeight', () {
      const f = FoodItem(
        id: 'x',
        source: 'bundled',
        sourceFoodId: 'x',
        name: 'x',
        per100g: Macros(calories: 130, protein: 2.7, carbs: 28.2, fat: 0.3),
      );
      expect(f.forWeight(250).calories, closeTo(325, 1e-9));
    });
  });

  group('bundled foods', () {
    test('unique ids and sane values', () {
      expect(bundledFoods.map((f) => f.id).toSet().length, bundledFoods.length);
      for (final f in bundledFoods) {
        final m = f.per100g;
        expect(m.calories, greaterThan(0), reason: f.name);
        expect(m.protein, greaterThanOrEqualTo(0), reason: f.name);
        expect(m.carbs, greaterThanOrEqualTo(0), reason: f.name);
        expect(m.fat, greaterThanOrEqualTo(0), reason: f.name);
        final dev = (m.atwaterKcal - m.calories).abs() / m.calories;
        expect(dev, lessThan(0.15), reason: '${f.name} macros vs calories');
      }
    });

    test('required Indian foods are present', () {
      final names = bundledFoods.map((f) => f.name.toLowerCase()).join('|');
      for (final k in [
        'chicken rice', 'chicken biryani', 'white rice', 'idli', 'dosa',
        'chapati', 'dal', 'paneer', 'egg', 'chicken curry', 'curd rice', 'pulao',
      ]) {
        expect(names, contains(k));
      }
    });
  });

  group('target resolver', () {
    final history = [
      snap(DateTime(2026, 1, 1, 9), 2000),
      snap(DateTime(2026, 1, 10, 12), 1800),
    ];

    test('past days keep their old target', () {
      expect(resolveTargetForDay(history, DateTime(2026, 1, 5))!.calorieTarget,
          2000);
      expect(resolveTargetForDay(history, DateTime(2026, 1, 9))!.calorieTarget,
          2000);
    });

    test('change day and later use the new target', () {
      expect(resolveTargetForDay(history, DateTime(2026, 1, 10))!.calorieTarget,
          1800);
      expect(resolveTargetForDay(history, DateTime(2026, 3, 1))!.calorieTarget,
          1800);
    });

    test('before first snapshot uses the first; empty is null', () {
      expect(resolveTargetForDay(history, DateTime(2025, 6, 1))!.calorieTarget,
          2000);
      expect(resolveTargetForDay([], DateTime(2026, 1, 1)), isNull);
    });
  });

  test('date helpers', () {
    expect(toDateKey(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
    expect(isSameDay(DateTime(2026, 3, 5, 1), DateTime(2026, 3, 5, 23)), isTrue);
    expect(dayLabel(DateTime(2026, 3, 5), DateTime(2026, 3, 5)), 'Today');
    expect(dayLabel(DateTime(2026, 3, 4), DateTime(2026, 3, 5)), 'Yesterday');
  });
}
