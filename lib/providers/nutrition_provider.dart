import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/utilities/dates.dart';
import '../database/food_repository.dart';
import '../models/food_model.dart';
import '../models/nutrition_model.dart';

class NutritionProvider extends ChangeNotifier {
  NutritionProvider(this._repo);

  final FoodRepository _repo;

  static String newId() => const Uuid().v4();

  DateTime _selected = dayStart(DateTime.now());
  DateTime _today = dayStart(DateTime.now());

  List<FoodEntry> entries = [];
  Macros todayTotals = Macros.zero;
  bool loading = true;

  DateTime get selectedDate => _selected;
  bool get isToday => isSameDay(_selected, DateTime.now());

  Macros get totals =>
      entries.fold<Macros>(Macros.zero, (s, e) => s + e.macros);

  List<FoodEntry> entriesFor(MealType m) =>
      entries.where((e) => e.meal == m).toList();

  Macros mealTotals(MealType m) =>
      entriesFor(m).fold<Macros>(Macros.zero, (s, e) => s + e.macros);

  Future<void> load() async {
    entries = await _repo.entriesForDate(toDateKey(_selected));
    todayTotals = await _repo.totalsForDate(toDateKey(_today));
    loading = false;
    notifyListeners();
  }

  Future<void> selectDate(DateTime d) async {
    _selected = dayStart(d);
    await load();
  }

  /// Call when the app resumes: handles the day rolling over past midnight.
  Future<void> refreshToday() async {
    final wasToday = isSameDay(_selected, _today);
    _today = dayStart(DateTime.now());
    if (wasToday) _selected = _today;
    await load();
  }

  Future<void> addEntry(FoodEntry e) async {
    await _repo.insertEntry(e);
    await load();
  }

  Future<void> updateEntry(FoodEntry e) async {
    await _repo.updateEntry(e);
    await load();
  }

  Future<void> deleteEntry(String id) async {
    await _repo.softDeleteEntry(id);
    await load();
  }

  Future<void> restoreEntry(String id) async {
    await _repo.restoreEntry(id);
    await load();
  }
}
