import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../../services/calorie_calculator.dart';
import '../../widgets/fit_card.dart';

/// Used for first-run setup and (with [existing]) for updating measurements.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.existing});
  final UserProfile? existing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();

  Sex? _sex;
  ActivityLevel _activity = ActivityLevel.light;
  FitnessGoal _goal = FitnessGoal.maintain;
  WeightUnit _unit = WeightUnit.kg;
  int _page = 0;
  bool _saving = false;
  UserProfile? _draft;
  NutritionTargets? _targets;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e.name;
      _age.text = e.age.toString();
      _sex = e.sex;
      _unit = e.weightUnit;
      _weight.text = _unit.fromKg(e.weightKg).toStringAsFixed(1);
      _height.text = e.heightCm.toStringAsFixed(0);
      _activity = e.activityLevel;
      _goal = e.goal;
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  String? _validate(int page) {
    if (page == 0) {
      if (_name.text.trim().isEmpty) return 'Please enter your name.';
      final age = int.tryParse(_age.text.trim());
      if (age == null || age < 14 || age > 100) {
        return 'Enter an age between 14 and 100.';
      }
      if (_sex == null) return 'Please choose a biological sex.';
    } else if (page == 1) {
      final w = _num(_weight);
      final h = _num(_height);
      if (w == null) return 'Enter your weight.';
      final kg = _unit.toKg(w);
      if (kg < 25 || kg > 300) return 'Weight looks out of range.';
      if (h == null || h < 100 || h > 250) {
        return 'Enter height in cm (100-250).';
      }
    }
    return null;
  }

  UserProfile _buildProfile() => UserProfile(
        name: _name.text.trim(),
        age: int.parse(_age.text.trim()),
        sex: _sex!,
        weightKg: _unit.toKg(_num(_weight)!),
        heightCm: _num(_height)!,
        activityLevel: _activity,
        goal: _goal,
        weightUnit: _unit,
      );

  void _next() {
    final err = _validate(_page);
    if (err != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (_page == 2) {
      _draft = _buildProfile();
      _targets = UserProvider.targetsFor(_draft!);
    }
    _pages.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _back() {
    _pages.previousPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish() async {
    if (_saving || _draft == null) return;
    setState(() => _saving = true);
    final nav = Navigator.of(context);
    final user = context.read<UserProvider>();
    try {
      await user.saveProfile(_draft!);
      if (nav.canPop()) nav.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == 3;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Welcome to FitG' : 'Update profile'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LinearProgressIndicator(
                value: (_page + 1) / 4,
                color: AppColors.neon,
                backgroundColor: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _scroll(_basics()),
                  _scroll(_body()),
                  _scroll(_lifestyle()),
                  _scroll(_results()),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  if (_page > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        onPressed: _saving ? null : _back,
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _saving ? null : (last ? _finish : _next),
                      child: Text(last ? 'Save & start' : 'Continue'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scroll(Widget child) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: child,
      );

  Widget _heading(String t, String sub) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );

  Widget _basics() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('About you', 'Used to estimate your calorie needs.'),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _age,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Age'),
          ),
          const SizedBox(height: 18),
          const Text('Biological sex',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text(
            'Required by the Mifflin-St Jeor formula, which uses a different '
            'constant for each.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          for (final s in Sex.values)
            OptionTile(
              title: s.label,
              selected: _sex == s,
              onTap: () => setState(() => _sex = s),
            ),
        ],
      );

  Widget _body() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('Body measurements', 'You can update these any time.'),
          SegmentedButton<WeightUnit>(
            segments: const [
              ButtonSegment(value: WeightUnit.kg, label: Text('kg')),
              ButtonSegment(value: WeightUnit.lb, label: Text('lb')),
            ],
            selected: {_unit},
            onSelectionChanged: (s) {
              final newUnit = s.first;
              final w = _num(_weight);
              setState(() {
                if (w != null) {
                  _weight.text =
                      newUnit.fromKg(_unit.toKg(w)).toStringAsFixed(1);
                }
                _unit = newUnit;
              });
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Weight (${_unit.name})'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _height,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Height (cm)'),
          ),
        ],
      );

  Widget _lifestyle() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('Activity & goal', 'Pick what best matches a typical week.'),
          for (final a in ActivityLevel.values)
            OptionTile(
              title: a.label,
              subtitle: a.description,
              selected: _activity == a,
              onTap: () => setState(() => _activity = a),
            ),
          const SizedBox(height: 14),
          const Text('Goal', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          for (final g in FitnessGoal.values)
            OptionTile(
              title: g.label,
              subtitle: g.description,
              selected: _goal == g,
              onTap: () => setState(() => _goal = g),
            ),
        ],
      );

  Widget _results() {
    final t = _targets;
    if (t == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Your estimates', 'Review before saving.'),
        FitCard(
          child: Column(
            children: [
              StatRow('BMI',
                  '${t.bmi.toStringAsFixed(1)} (${t.bmiCategory})'),
              StatRow('BMR', '${t.bmr.round()} kcal/day'),
              StatRow('Maintenance (TDEE)', '${t.tdee.round()} kcal/day'),
              const Divider(),
              StatRow('Calorie target', '${t.calorieTarget} kcal/day'),
              StatRow('Protein target', '${t.proteinTargetG} g/day'),
            ],
          ),
        ),
        if (t.safeFloorApplied) ...[
          const SizedBox(height: 12),
          const Text(
            'Your deficit was limited to a minimum safe calorie level.',
            style: TextStyle(color: AppColors.warning),
          ),
        ],
        const SizedBox(height: 12),
        const Text(estimateDisclaimer,
            style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
        const SizedBox(height: 8),
        const Text(
          'BMI is a rough screening number and does not distinguish muscle '
          'from fat.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
  }
}
