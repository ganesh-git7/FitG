import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/dates.dart';
import '../../core/utilities/format.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/fit_card.dart';
import '../nutrition/nutrition_screen.dart';
import '../profile/profile_tab.dart';
import '../workouts/workout_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Handles the day rolling over while the app was in the background.
    if (state == AppLifecycleState.resumed) {
      context.read<NutritionProvider>().refreshToday();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      const DashboardTab(),
      const NutritionScreen(),
      const WorkoutScreen(),
      const PlaceholderTab(
        title: 'Progress',
        phase: 'Phases 7-8',
        items: ['Body weight trend', 'Steps', 'Analytics charts'],
      ),
      const ProfileTab(),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: tabs)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.restaurant_outlined), label: 'Nutrition'),
          NavigationDestination(
              icon: Icon(Icons.fitness_center), label: 'Workout'),
          NavigationDestination(
              icon: Icon(Icons.show_chart), label: 'Progress'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

class DashboardTab extends StatelessWidget {
  const DashboardTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final nutrition = context.watch<NutritionProvider>();
    final workouts = context.watch<WorkoutProvider>();
    final p = user.profile!;
    final t = user.targets!;
    final snap = user.targetFor(DateTime.now());
    final calTarget = snap?.calorieTarget ?? t.calorieTarget;
    final proTarget = snap?.proteinTargetG ?? t.proteinTargetG;
    final totals = nutrition.todayTotals;

    final remaining = calTarget - totals.calories;
    final over = remaining < 0;
    final ringValue = calTarget > 0
        ? (totals.calories / calTarget).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final proProgress = proTarget > 0
        ? (totals.protein / proTarget).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final last = workouts.lastCompleted;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Hi, ${p.name}',
            style:
                const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        FitCard(
          child: Row(
            children: [
              SizedBox(
                width: 110,
                height: 110,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 110,
                      height: 110,
                      child: CircularProgressIndicator(
                        value: ringValue,
                        strokeWidth: 10,
                        color: over ? AppColors.warning : AppColors.neon,
                        backgroundColor: AppColors.surfaceHigh,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${remaining.abs().round()}',
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w800)),
                        Text(over ? 'kcal over' : 'kcal left',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    StatRow('Target', '$calTarget kcal'),
                    StatRow('Consumed', '${totals.calories.round()} kcal'),
                    StatRow('Carbs', '${totals.carbs.round()} g'),
                    StatRow('Fat', '${totals.fat.round()} g'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Protein ${totals.protein.round()} / $proTarget g',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: proProgress,
                minHeight: 8,
                color: AppColors.neon,
                backgroundColor: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Strength',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              StatRow('Workout today',
                  workouts.workedOutToday ? 'Yes' : 'Not yet'),
              if (workouts.active != null)
                const StatRow('Status', 'Workout in progress'),
              if (last == null)
                const StatRow('Last workout', 'None logged yet')
              else ...[
                StatRow('Last workout', dayLabel(last.performedDate, now)),
                StatRow('Last volume',
                    '${fmt(last.totalVolume.roundToDouble())} kg · ${last.setCount} sets'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ProgressCards(workouts: workouts),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Body',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              StatRow('Current weight',
                  '${p.weightUnit.fromKg(p.weightKg).toStringAsFixed(1)} ${p.weightUnit.name}'),
              StatRow('BMI', '${t.bmi.toStringAsFixed(1)} · ${t.bmiCategory}'),
              StatRow('Maintenance', '${t.tdee.round()} kcal'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Steps arrive in a later phase; nothing here is simulated.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
  }
}

class PlaceholderTab extends StatelessWidget {
  const PlaceholderTab({
    super.key,
    required this.title,
    required this.phase,
    required this.items,
  });
  final String title;
  final String phase;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          FitCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Not built yet ($phase)',
                    style: const TextStyle(
                        color: AppColors.neon, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final i in items) Text('• $i'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCards extends StatelessWidget {
  const _ProgressCards({required this.workouts});
  final WorkoutProvider workouts;

  @override
  Widget build(BuildContext context) {
    final o = workouts.lastOverload;
    final prs = workouts.recentPrs;
    return Column(
      children: [
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Progressive overload',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              if (o == null)
                const Text(
                  'Finish a workout to see how it compares with last time.',
                  style: TextStyle(color: AppColors.textMuted),
                )
              else ...[
                Text(o.headline,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                if (o.details.isNotEmpty)
                  Text(o.details,
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 13)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Recent personal records',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              if (prs.isEmpty)
                const Text(
                  'No records beaten yet. Your first workouts set the '
                  'baselines.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              for (final p in prs)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.variationName,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${p.description} · ${dateLabel(p.achievedAt)}',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 13)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
