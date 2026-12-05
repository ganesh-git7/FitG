import '../models/nutrition_model.dart';

/// Starter reference values per 100 g. These are TYPICAL averages, not exact:
/// real dishes vary with recipe, oil and portion. Packaged foods differ by
/// brand. Cross-checking with a full database (USDA FoodData Central) is
/// planned for the AI scanner phase.
FoodItem _b(String slug, String name, double kcal, double p, double c, double f) =>
    FoodItem(
      id: 'bundled_$slug',
      source: 'bundled',
      sourceFoodId: slug,
      name: name,
      per100g: Macros(calories: kcal, protein: p, carbs: c, fat: f),
    );

final List<FoodItem> bundledFoods = [
  _b('white_rice', 'White rice, cooked', 130, 2.7, 28.2, 0.3),
  _b('brown_rice', 'Brown rice, cooked', 123, 2.7, 25.6, 1.0),
  _b('chapati', 'Chapati / roti (whole wheat)', 300, 9, 46, 7),
  _b('paratha', 'Paratha, plain', 300, 7, 42, 11),
  _b('idli', 'Idli', 146, 4.5, 30, 0.6),
  _b('dosa', 'Dosa, plain', 168, 3.9, 29, 3.7),
  _b('poha', 'Poha', 130, 2.5, 25, 2.5),
  _b('upma', 'Upma', 120, 3, 18, 4),
  _b('dal', 'Dal (cooked, with tadka)', 120, 7, 16, 3),
  _b('sambar', 'Sambar', 50, 2.5, 7, 1.5),
  _b('rajma', 'Rajma (kidney beans), cooked', 127, 8.7, 22.8, 0.5),
  _b('chana', 'Chickpeas (chana), cooked', 164, 8.9, 27.4, 2.6),
  _b('paneer', 'Paneer', 265, 18, 1.2, 21),
  _b('egg_boiled', 'Egg, boiled', 155, 12.6, 1.1, 10.6),
  _b('chicken_breast', 'Chicken breast, cooked', 165, 31, 0, 3.6),
  _b('chicken_thigh', 'Chicken thigh, cooked, skinless', 209, 26, 0, 10.9),
  _b('chicken_curry', 'Chicken curry (home style)', 150, 13, 4, 9),
  _b('chicken_biryani', 'Chicken biryani', 180, 9, 22, 6),
  _b('chicken_rice', 'Chicken rice (mixed dish, home style)', 165, 8, 22, 4.5),
  _b('curd_rice', 'Curd rice', 120, 3.5, 20, 2.5),
  _b('veg_pulao', 'Veg pulao', 150, 3, 25, 4),
  _b('veg_curry', 'Vegetable curry (home style)', 90, 2.5, 9, 5),
  _b('curd', 'Curd / plain yogurt (whole milk)', 61, 3.5, 4.7, 3.3),
  _b('milk', 'Milk, whole', 61, 3.2, 4.8, 3.3),
  _b('banana', 'Banana', 89, 1.1, 22.8, 0.3),
  _b('apple', 'Apple', 52, 0.3, 13.8, 0.2),
  _b('orange', 'Orange', 47, 0.9, 11.8, 0.1),
  _b('oats', 'Oats, dry', 389, 16.9, 66.3, 6.9),
  _b('bread_white', 'Bread, white', 265, 9, 49, 3.2),
  _b('bread_wheat', 'Bread, whole wheat', 247, 13, 41, 3.4),
  _b('pasta', 'Pasta, cooked', 158, 5.8, 30.9, 0.9),
  _b('potato', 'Potato, boiled', 87, 1.9, 20.1, 0.1),
  _b('sweet_potato', 'Sweet potato, boiled', 76, 1.4, 17.7, 0.1),
  _b('peanut_butter', 'Peanut butter', 588, 25, 20, 50),
  _b('almonds', 'Almonds', 579, 21.2, 21.6, 49.9),
  _b('peanuts', 'Peanuts, roasted', 585, 23.7, 21.5, 49.7),
  _b('oil', 'Cooking oil (vegetable)', 884, 0, 0, 100),
  _b('ghee', 'Ghee', 876, 0, 0, 99.5),
  _b('butter', 'Butter', 717, 0.9, 0.1, 81.1),
  _b('cheese', 'Cheese, cheddar', 403, 24.9, 1.3, 33.1),
  _b('tuna', 'Tuna, canned in water', 116, 25.5, 0, 0.8),
  _b('tofu', 'Tofu, firm', 76, 8, 1.9, 4.8),
  _b('whey', 'Whey protein powder (typical)', 400, 80, 8, 6),
  _b('sugar', 'Sugar', 387, 0, 100, 0),
];
