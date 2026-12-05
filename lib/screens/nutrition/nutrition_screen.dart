import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/dates.dart';
import '../../core/utilities/format.dart';
import '../../models/food_model.dart';
import '../../models/nutrition_model.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/user_provider.dart';
import '../../widgets/fit_card.dart';
import 'add_food_screen.dart';
import 'food_entry_form.dart';

const Color _carbColor = Color(0xFF4DA3FF);

class NutritionScreen extends StatelessWidget {
  const NutritionScreen({super.key});

  Future<void> _pickDate(BuildContext context, NutritionProvider n) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: n.selectedDate,
      firstDate: DateTime(now.year - 3),
      lastDate: dayStart(now),
    );
    if (picked != null) await n.selectDate(picked);
  }

  void _openAdd(BuildContext context, NutritionProvider n, MealType meal) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AddFoodScreen(date: n.selectedDate, initialMeal: meal),
    ));
  }

  void _openEdit(BuildContext context, FoodEntry e) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FoodEntryFormScreen(existing: e),
    ));
  }

  Future<void> _delete(
      BuildContext context, NutritionProvider n, FoodEntry e) async {
    final messenger = ScaffoldMessenger.of(context);
    await n.deleteEntry(e.id);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(
      content: Text('Deleted ${e.name}'),
      action: SnackBarAction(label: 'Undo', onPressed: () => n.restoreEntry(e.id)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final n = context.watch<NutritionProvider>();
    final user = context.watch<UserProvider>();
    final snap = user.targetFor(n.selectedDate);
    final calTarget = snap?.calorieTarget ?? user.targets?.calorieTarget ?? 0;
    final proTarget = snap?.proteinTargetG ?? user.targets?.proteinTargetG ?? 0;
    final now = DateTime.now();
    final suggested = n.isToday ? MealType.suggestFor(now) : MealType.lunch;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Nutrition',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              onPressed: () => n.selectDate(
                  n.selectedDate.subtract(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => _pickDate(context, n),
                child: Text(dayLabel(n.selectedDate, now),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            IconButton(
              onPressed: n.isToday
                  ? null
                  : () => n
                      .selectDate(n.selectedDate.add(const Duration(days: 1))),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FitCard(
          child: Row(
            children: [
              const Icon(Icons.camera_alt_outlined, color: AppColors.neon),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'AI food scanner arrives in Phase 4. For now, log food '
                  'by search or custom entry.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44)),
                onPressed: () => _openAdd(context, n, suggested),
                child: const Text('Add food'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SummaryCard(
          totals: n.totals,
          calTarget: calTarget,
          proTarget: proTarget,
        ),
        const SizedBox(height: 12),
        for (final meal in MealType.values) ...[
          _MealSection(
            meal: meal,
            entries: n.entriesFor(meal),
            kcal: n.mealTotals(meal).calories,
            onAdd: () => _openAdd(context, n, meal),
            onEdit: (e) => _openEdit(context, e),
            onDelete: (e) => _delete(context, n, e),
          ),
          const SizedBox(height: 12),
        ],
        const Text(
          'Food values are estimates. Bundled reference values are typical '
          'averages; edit an entry if you know the real numbers.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.totals,
    required this.calTarget,
    required this.proTarget,
  });
  final Macros totals;
  final int calTarget;
  final int proTarget;

  @override
  Widget build(BuildContext context) {
    final remaining = calTarget - totals.calories;
    final over = remaining < 0;
    final calProgress = calTarget > 0
        ? (totals.calories / calTarget).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final proRemaining = proTarget - totals.protein;
    final proProgress = proTarget > 0
        ? (totals.protein / proTarget).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${remaining.abs().round()}',
                  style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: over ? AppColors.warning : Colors.white)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(over ? 'kcal over target' : 'kcal remaining',
                    style: const TextStyle(color: AppColors.textMuted)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: calProgress,
            minHeight: 10,
            color: over ? AppColors.warning : AppColors.neon,
            backgroundColor: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 6),
          Text('${totals.calories.round()} / $calTarget kcal',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(height: 16),
          Text(
            'Protein ${totals.protein.round()} / $proTarget g'
            '${proRemaining > 0 ? ' · ${proRemaining.round()} g left' : ' · target reached'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: proProgress,
            minHeight: 8,
            color: AppColors.neon,
            backgroundColor: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 14),
          StatRow('Carbohydrates', '${totals.carbs.round()} g'),
          StatRow('Fat', '${totals.fat.round()} g'),
          const SizedBox(height: 10),
          _MacroDistribution(totals),
        ],
      ),
    );
  }
}

class _MacroDistribution extends StatelessWidget {
  const _MacroDistribution(this.m);
  final Macros m;

  @override
  Widget build(BuildContext context) {
    final pk = m.protein * 4;
    final ck = m.carbs * 4;
    final fk = m.fat * 9;
    final total = pk + ck + fk;
    if (total <= 0) {
      return const Text('Macro split appears once you log food.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13));
    }
    int flex(double v) => (v / total * 1000).round();
    String pct(double v) => '${(v / total * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Calories from',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                if (pk > 0)
                  Expanded(
                      flex: flex(pk),
                      child: const ColoredBox(color: AppColors.neon)),
                if (ck > 0)
                  Expanded(
                      flex: flex(ck),
                      child: const ColoredBox(color: _carbColor)),
                if (fk > 0)
                  Expanded(
                      flex: flex(fk),
                      child: const ColoredBox(color: AppColors.warning)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('Protein ${pct(pk)}  ·  Carbs ${pct(ck)}  ·  Fat ${pct(fk)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }
}

class _MealSection extends StatelessWidget {
  const _MealSection({
    required this.meal,
    required this.entries,
    required this.kcal,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });
  final MealType meal;
  final List<FoodEntry> entries;
  final double kcal;
  final VoidCallback onAdd;
  final void Function(FoodEntry) onEdit;
  final void Function(FoodEntry) onDelete;

  @override
  Widget build(BuildContext context) {
    return FitCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(meal.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              Text('${kcal.round()} kcal',
                  style: const TextStyle(color: AppColors.textMuted)),
              IconButton(
                onPressed: onAdd,
                icon: const Icon(Icons.add_circle, color: AppColors.neon),
                tooltip: 'Add to ${meal.label}',
              ),
            ],
          ),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Nothing logged',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            ),
          for (final e in entries)
            InkWell(
              onTap: () => onEdit(e),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            '${fmt(e.weightG)} g · P ${e.macros.protein.round()}'
                            ' · C ${e.macros.carbs.round()}'
                            ' · F ${e.macros.fat.round()}',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Text('${e.macros.calories.round()} kcal',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    IconButton(
                      onPressed: () => onDelete(e),
                      icon: const Icon(Icons.delete_outline, size: 20),
                      tooltip: 'Delete',
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
