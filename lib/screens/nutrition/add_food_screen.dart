import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/format.dart';
import '../../models/food_model.dart';
import '../../models/nutrition_model.dart';
import '../../providers/nutrition_provider.dart';
import '../../services/nutrition_database_service.dart';
import '../../widgets/fit_card.dart';
import 'food_entry_form.dart';

class AddFoodScreen extends StatelessWidget {
  const AddFoodScreen({
    super.key,
    required this.date,
    required this.initialMeal,
  });
  final DateTime date;
  final MealType initialMeal;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Add food'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Search'), Tab(text: 'Custom entry')],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _SearchTab(date: date, meal: initialMeal),
              FoodEntryForm(
                date: date,
                initialMeal: initialMeal,
                onSaved: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchTab extends StatefulWidget {
  const _SearchTab({required this.date, required this.meal});
  final DateTime date;
  final MealType meal;

  @override
  State<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<_SearchTab> {
  final _q = TextEditingController();
  late final NutritionDatabaseService _db;
  List<FoodItem> _results = [];
  bool _loading = true;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _db = context.read<NutritionDatabaseService>();
    _run('');
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _run(String q) async {
    final seq = ++_seq;
    final r = await _db.search(q);
    if (!mounted || seq != _seq) return;
    setState(() {
      _results = r;
      _loading = false;
    });
  }

  Future<void> _open(FoodItem item) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PortionScreen(
        item: item,
        date: widget.date,
        initialMeal: widget.meal,
      ),
    ));
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _confirmDeleteCustom(FoodItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete saved food?'),
        content: Text(
            '"${item.name}" will be removed from your foods. Diary entries '
            'already logged are not affected.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await _db.deleteCustomFood(item.id);
      await _run(_q.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _q,
            onChanged: _run,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search foods (e.g. chicken, idli, rice)',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _results.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No match. Use the Custom entry tab to add it.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, i) {
                        final f = _results[i];
                        final m = f.per100g;
                        return ListTile(
                          onTap: () => _open(f),
                          onLongPress:
                              f.isCustom ? () => _confirmDeleteCustom(f) : null,
                          title: Text(f.name),
                          subtitle: Text(
                            'per 100 g: ${m.calories.round()} kcal · '
                            'P ${fmt(m.protein)} · C ${fmt(m.carbs)} · F ${fmt(m.fat)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: f.isCustom
                              ? const Text('My food',
                                  style: TextStyle(
                                      color: AppColors.neon, fontSize: 12))
                              : null,
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class PortionScreen extends StatefulWidget {
  const PortionScreen({
    super.key,
    required this.item,
    required this.date,
    required this.initialMeal,
  });
  final FoodItem item;
  final DateTime date;
  final MealType initialMeal;

  @override
  State<PortionScreen> createState() => _PortionScreenState();
}

class _PortionScreenState extends State<PortionScreen> {
  final _grams = TextEditingController(text: '100');
  late MealType _meal = widget.initialMeal;
  bool _saving = false;

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  double? get _g => double.tryParse(_grams.text.trim().replaceAll(',', '.'));

  bool get _valid {
    final g = _g;
    return g != null && g > 0 && g <= 5000;
  }

  Future<void> _save() async {
    if (_saving || !_valid) return;
    final g = _g!;
    final nutrition = context.read<NutritionProvider>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await nutrition.addEntry(FoodEntry(
        id: NutritionProvider.newId(),
        loggedAt: DateTime(widget.date.year, widget.date.month,
            widget.date.day, now.hour, now.minute),
        meal: _meal,
        name: widget.item.name,
        weightG: g,
        macros: widget.item.forWeight(g),
        source: FoodSource.search,
      ));
      nav.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _valid ? widget.item.forWeight(_g!) : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.item.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: _grams,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Portion (grams)'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final g in [50, 100, 150, 200, 250, 300])
                  ActionChip(
                    label: Text('$g g'),
                    onPressed: () => setState(() => _grams.text = '$g'),
                  ),
              ],
            ),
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
            const SizedBox(height: 16),
            FitCard(
              child: m == null
                  ? const Text('Enter a portion between 1 and 5000 g.',
                      style: TextStyle(color: AppColors.warning))
                  : Column(
                      children: [
                        StatRow('Calories', '${m.calories.round()} kcal'),
                        StatRow('Protein', '${fmt(double.parse(m.protein.toStringAsFixed(1)))} g'),
                        StatRow('Carbohydrates', '${fmt(double.parse(m.carbs.toStringAsFixed(1)))} g'),
                        StatRow('Fat', '${fmt(double.parse(m.fat.toStringAsFixed(1)))} g'),
                      ],
                    ),
            ),
            if (!widget.item.isCustom) ...[
              const SizedBox(height: 10),
              const Text(
                'Typical reference values; real dishes vary with recipe, oil '
                'and portion. You can edit the entry afterwards.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _valid && !_saving ? _save : null,
              child: const Text('Add to diary'),
            ),
          ],
        ),
      ),
    );
  }
}
