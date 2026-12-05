import 'package:flutter/foundation.dart';

import '../database/database_helper.dart';
import '../models/user_model.dart';
import '../services/calorie_calculator.dart';
import '../services/target_resolver.dart';

class UserProvider extends ChangeNotifier {
  UserProvider(this._db);

  final DatabaseHelper _db;

  bool loading = true;
  UserProfile? profile;
  NutritionTargets? targets;

  /// Target history, oldest first.
  List<TargetSnapshot> history = [];

  bool get hasProfile => profile != null;

  /// The calorie/protein target that applied on [day].
  TargetSnapshot? targetFor(DateTime day) => resolveTargetForDay(history, day);

  static NutritionTargets targetsFor(UserProfile p) => CalorieCalculator.compute(
        sex: p.sex,
        weightKg: p.weightKg,
        heightCm: p.heightCm,
        age: p.age,
        activity: p.activityLevel,
        goal: p.goal,
      );

  Future<void> load() async {
    profile = await _db.getProfile();
    targets = profile == null ? null : targetsFor(profile!);
    history = profile == null ? [] : await _db.getTargetHistory();
    loading = false;
    notifyListeners();
  }

  Future<void> saveProfile(UserProfile p) async {
    final t = targetsFor(p);
    await _db.saveProfile(p, t);
    profile = p;
    targets = t;
    history = await _db.getTargetHistory();
    notifyListeners();
  }

  Future<void> deleteAllData() async {
    await _db.deleteAllData();
    profile = null;
    targets = null;
    history = [];
    notifyListeners();
  }
}
