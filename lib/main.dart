import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app.dart';
import 'database/database_helper.dart';
import 'database/food_repository.dart';
import 'database/pr_repository.dart';
import 'database/workout_repository.dart';
import 'providers/nutrition_provider.dart';
import 'providers/user_provider.dart';
import 'providers/workout_provider.dart';
import 'services/nutrition_database_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  final db = DatabaseHelper.instance;
  final foodRepo = FoodRepository(db);
  final nutritionDb = NutritionDatabaseService(foodRepo);
  await nutritionDb.seedBundledFoods();

  final userProvider = UserProvider(db);
  await userProvider.load();

  final nutritionProvider = NutritionProvider(foodRepo);
  await nutritionProvider.load();

  final workoutProvider =
      WorkoutProvider(WorkoutRepository(db), PrRepository(db));
  await workoutProvider.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>.value(value: userProvider),
        ChangeNotifierProvider<NutritionProvider>.value(
            value: nutritionProvider),
        ChangeNotifierProvider<WorkoutProvider>.value(value: workoutProvider),
        Provider<NutritionDatabaseService>.value(value: nutritionDb),
      ],
      child: const FitGApp(),
    ),
  );
}