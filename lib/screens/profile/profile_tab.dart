import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/nutrition_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/nutrition_database_service.dart';
import '../../widgets/fit_card.dart';
import '../onboarding/onboarding_screen.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Future<void> _confirmDelete(BuildContext context) async {
    final user = context.read<UserProvider>();
    final nutrition = context.read<NutritionProvider>();
    final workouts = context.read<WorkoutProvider>();
    final foods = context.read<NutritionDatabaseService>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text(
            'This permanently removes your profile and all logs from this '
            'device. It cannot be undone.'),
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
      await user.deleteAllData();
      // The wipe also clears the food and exercise reference tables; restore
      // the starter data and refresh the views.
      await foods.seedBundledFoods();
      await nutrition.load();
      await workouts.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final p = user.profile!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Profile',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            children: [
              StatRow('Name', p.name),
              StatRow('Age', '${p.age}'),
              StatRow('Sex', p.sex.label),
              StatRow('Height', '${p.heightCm.toStringAsFixed(0)} cm'),
              StatRow('Weight',
                  '${p.weightUnit.fromKg(p.weightKg).toStringAsFixed(1)} ${p.weightUnit.name}'),
              StatRow('Activity', p.activityLevel.label),
              StatRow('Goal', p.goal.label),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => OnboardingScreen(existing: p)),
          ),
          child: const Text('Update measurements & recalculate'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Updating adds a new entry to your target history; earlier targets '
          'are kept unchanged.',
          style: TextStyle(fontSize: 13, color: Colors.white54),
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => _confirmDelete(context),
          child: const Text('Delete all my data'),
        ),
      ],
    );
  }
}
