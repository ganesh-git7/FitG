import '../database/food_repository.dart';
import '../models/nutrition_model.dart';
import 'bundled_foods.dart';

class NutritionDatabaseService {
  NutritionDatabaseService(this._repo);

  final FoodRepository _repo;

  Future<void> seedBundledFoods() => _repo.seedBundled(bundledFoods);

  Future<List<FoodItem>> search(String query, {int limit = 60}) =>
      _repo.searchFoods(query, limit: limit);

  Future<FoodItem> saveCustomFood({
    required String name,
    required Macros per100g,
  }) =>
      _repo.saveCustomFood(name, per100g);

  Future<void> deleteCustomFood(String id) => _repo.deleteCustomFood(id);
}
