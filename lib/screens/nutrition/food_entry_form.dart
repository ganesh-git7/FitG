import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/format.dart';
import '../../models/food_model.dart';
import '../../models/nutrition_model.dart';
import '../../providers/nutrition_provider.dart';
import '../../services/nutrition_database_service.dart';

/// Screen wrapper used to edit an existing diary entry.
class FoodEntryFormScreen extends StatelessWidget {
  const FoodEntryFormScreen({super.key, required this.existing});
  final FoodEntry existing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit food')),
      body: SafeArea(
        child: FoodEntryForm(
          existing: existing,
          date: existing.loggedAt,
          initialMeal: existing.meal,
          onSaved: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}

/// Create (custom entry) or edit a diary entry. Values are totals for the
/// portion eaten.
class FoodEntryForm extends StatefulWidget {
  const FoodEntryForm({
    super.key,
    required this.date,
    required this.initialMeal,
    required this.onSaved,
    this.existing,
  });
  final DateTime date;
  final MealType initialMeal;
  final FoodEntry? existing;
  final VoidCallback onSaved;

  @override
  State<FoodEntryForm> createState() => _FoodEntryFormState();
}

class _FoodEntryFormState extends State<FoodEntryForm> {
  final _name = TextEditingController();
  final _weight = TextEditingController();
  final _cal = TextEditingController();
  final _pro = TextEditingController();
  final _carb = TextEditingController();
  final _fat = TextEditingController();

  late MealType _meal;
  Macros? _basePerGram;
  bool _macrosTouched = false;
  bool _saveToMine = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _meal = e?.meal ?? widget.initialMeal;
    if (e != null) {
      _name.text = e.name;
      _weight.text = fmt(e.weightG);
      _cal.text = fmt(_r1(e.macros.calories));
      _pro.text = fmt(_r1(e.macros.protein));
      _carb.text = fmt(_r1(e.macros.carbs));
      _fat.text = fmt(_r1(e.macros.fat));
      if (e.weightG > 0) _basePerGram = e.macros.scale(1 / e.weightG);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _weight, _cal, _pro, _carb, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  static double _r1(double v) => double.parse(v.toStringAsFixed(1));

  double? _req(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// Blank counts as 0; invalid text is null.
  double? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? 0 : _req(c);

  void _onWeightChanged(String _) {
    final base = _basePerGram;
    final w = _req(_weight);
    if (base != null && !_macrosTouched && w != null && w > 0) {
      final m = base.scale(w);
      _cal.text = fmt(_r1(m.calories));
      _pro.text = fmt(_r1(m.protein));
      _carb.text = fmt(_r1(m.carbs));
      _fat.text = fmt(_r1(m.fat));
    }
    setState(() {});
  }

  void _onMacroChanged(String _) {
    _macrosTouched = true;
    setState(() {});
  }

  Macros? _currentMacros() {
    final c = _req(_cal);
    final p = _opt(_pro);
    final cb = _opt(_carb);
    final f = _opt(_fat);
    if (c == null || p == null || cb == null || f == null) return null;
    return Macros(calories: c, protein: p, carbs: cb, fat: f);
  }

  String? _validate(String name, double? w, Macros? m) {
    if (name.isEmpty) return 'Enter a food name.';
    if (w == null || w <= 0 || w > 5000) {
      return 'Weight must be between 1 and 5000 g.';
    }
    if (m == null) return 'Check the calorie and macro numbers.';
    if (m.calories < 0 || m.calories > 10000) {
      return 'Calories must be between 0 and 10000.';
    }
    if (m.protein < 0 || m.carbs < 0 || m.fat < 0 ||
        m.protein > 1000 || m.carbs > 1000 || m.fat > 1000) {
      return 'Macros must be between 0 and 1000 g.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final w = _req(_weight);
    final m = _currentMacros();
    final problem = _validate(name, w, m);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    final nutrition = context.read<NutritionProvider>();
    final foods = context.read<NutritionDatabaseService>();
    final ex = widget.existing;
    final now = DateTime.now();
    final entry = FoodEntry(
      id: ex?.id ?? NutritionProvider.newId(),
      loggedAt: ex?.loggedAt ??
          DateTime(widget.date.year, widget.date.month, widget.date.day,
              now.hour, now.minute),
      meal: _meal,
      name: name,
      weightG: w!,
      macros: m!,
      source: ex?.source ?? FoodSource.manual,
      confidence: ex?.confidence,
      imagePath: ex?.imagePath,
    );

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (ex == null) {
        await nutrition.addEntry(entry);
        if (_saveToMine) {
          await foods.saveCustomFood(
            name: name,
            per100g: entry.macros.scale(100 / w),
          );
        }
      } else {
        await nutrition.updateEntry(entry);
      }
      if (!mounted) return;
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save: $e';
      });
    }
  }

  Widget _numField(TextEditingController c, String label,
      {ValueChanged<String>? onChanged}) {
    return TextField(
      controller: c,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = _currentMacros();
    final editing = widget.existing != null;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Food name'),
        ),
        const SizedBox(height: 12),
        _numField(_weight, 'Portion weight (g)', onChanged: _onWeightChanged),
        const SizedBox(height: 4),
        if (editing)
          const Text(
            'Changing the weight rescales the macros until you edit them by hand.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        const SizedBox(height: 12),
        const Text('Totals for this portion',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        _numField(_cal, 'Calories (kcal)', onChanged: _onMacroChanged),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child: _numField(_pro, 'Protein (g)',
                    onChanged: _onMacroChanged)),
            const SizedBox(width: 10),
            Expanded(
                child: _numField(_carb, 'Carbs (g)',
                    onChanged: _onMacroChanged)),
            const SizedBox(width: 10),
            Expanded(
                child: _numField(_fat, 'Fat (g)', onChanged: _onMacroChanged)),
          ],
        ),
        if (m != null && m.looksInconsistent) ...[
          const SizedBox(height: 8),
          Text(
            'Heads up: these macros add up to about '
            '${m.atwaterKcal.round()} kcal, not ${m.calories.round()}. '
            'Double-check the numbers.',
            style: const TextStyle(color: AppColors.warning, fontSize: 13),
          ),
        ],
        const SizedBox(height: 16),
        const Text('Meal', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final meal in MealType.values)
              ChoiceChip(
                label: Text(meal.label),
                selected: _meal == meal,
                onSelected: (_) => setState(() => _meal = meal),
              ),
          ],
        ),
        if (!editing)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _saveToMine,
            onChanged: (v) => setState(() => _saveToMine = v ?? false),
            title: const Text('Save to My foods for reuse'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: AppColors.warning)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(editing ? 'Save changes' : 'Add to diary'),
        ),
      ],
    );
  }
}
