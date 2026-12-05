import 'nutrition_model.dart';

enum MealType {
  breakfast('breakfast', 'Breakfast'),
  lunch('lunch', 'Lunch'),
  eveningSnack('evening_snack', 'Evening snacks'),
  dinner('dinner', 'Dinner'),
  otherSnack('other_snack', 'Other snacks');

  const MealType(this.db, this.label);
  final String db;
  final String label;

  static MealType fromDb(String v) =>
      MealType.values.firstWhere((m) => m.db == v);

  static MealType suggestFor(DateTime t) {
    final h = t.hour;
    if (h < 11) return MealType.breakfast;
    if (h < 15) return MealType.lunch;
    if (h < 18) return MealType.eveningSnack;
    if (h < 22) return MealType.dinner;
    return MealType.otherSnack;
  }
}

enum FoodSource {
  aiScan('ai_scan'),
  search('search'),
  manual('manual');

  const FoodSource(this.db);
  final String db;

  static FoodSource fromDb(String v) =>
      FoodSource.values.firstWhere((s) => s.db == v);
}

class FoodEntry {
  const FoodEntry({
    required this.id,
    required this.loggedAt,
    required this.meal,
    required this.name,
    required this.weightG,
    required this.macros,
    required this.source,
    this.confidence,
    this.imagePath,
  });

  final String id;

  /// Local date-time the food was eaten/logged for.
  final DateTime loggedAt;
  final MealType meal;
  final String name;
  final double weightG;
  final Macros macros;
  final FoodSource source;
  final double? confidence;
  final String? imagePath;

  factory FoodEntry.fromMap(Map<String, Object?> m) => FoodEntry(
        id: m['id'] as String,
        loggedAt: DateTime.parse(m['logged_at'] as String).toLocal(),
        meal: MealType.fromDb(m['meal'] as String),
        name: m['name'] as String,
        weightG: (m['weight_g'] as num).toDouble(),
        macros: Macros(
          calories: (m['calories'] as num).toDouble(),
          protein: (m['protein_g'] as num).toDouble(),
          carbs: (m['carbs_g'] as num).toDouble(),
          fat: (m['fat_g'] as num).toDouble(),
        ),
        source: FoodSource.fromDb(m['source'] as String),
        confidence: (m['confidence'] as num?)?.toDouble(),
        imagePath: m['image_path'] as String?,
      );
}
