class Macros {
  const Macros({
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  static const Macros zero = Macros();

  Macros operator +(Macros o) => Macros(
        calories: calories + o.calories,
        protein: protein + o.protein,
        carbs: carbs + o.carbs,
        fat: fat + o.fat,
      );

  Macros scale(double f) => Macros(
        calories: calories * f,
        protein: protein * f,
        carbs: carbs * f,
        fat: fat * f,
      );

  /// Energy implied by the macros (4/4/9 kcal per gram).
  double get atwaterKcal => 4 * protein + 4 * carbs + 9 * fat;

  /// True when typed calories disagree with the macros by more than 25%.
  bool get looksInconsistent {
    if (calories < 50) return false;
    return (atwaterKcal - calories).abs() / calories > 0.25;
  }
}

/// A food with nutrition values per 100 g (a row of nutrition_cache).
class FoodItem {
  const FoodItem({
    required this.id,
    required this.source,
    required this.sourceFoodId,
    required this.name,
    required this.per100g,
  });

  final String id;

  /// 'bundled' (starter reference values) or 'custom' (user-created).
  final String source;
  final String sourceFoodId;
  final String name;
  final Macros per100g;

  bool get isCustom => source == 'custom';

  Macros forWeight(double grams) => per100g.scale(grams / 100.0);

  factory FoodItem.fromMap(Map<String, Object?> m) => FoodItem(
        id: m['id'] as String,
        source: m['source'] as String,
        sourceFoodId: m['source_food_id'] as String,
        name: m['name'] as String,
        per100g: Macros(
          calories: (m['calories_per_100g'] as num).toDouble(),
          protein: (m['protein_per_100g'] as num).toDouble(),
          carbs: (m['carbs_per_100g'] as num).toDouble(),
          fat: (m['fat_per_100g'] as num).toDouble(),
        ),
      );
}
