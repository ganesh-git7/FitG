enum Sex {
  male,
  female;

  String get label => this == Sex.male ? 'Male' : 'Female';
}

enum ActivityLevel {
  sedentary(1.2, 'Sedentary', 'Desk job, little or no exercise'),
  light(1.375, 'Lightly active', 'Light exercise 1-3 days/week'),
  moderate(1.55, 'Moderately active', 'Moderate exercise 3-5 days/week'),
  veryActive(1.725, 'Very active', 'Hard exercise 6-7 days/week'),
  extra(1.9, 'Extra active', 'Physical job plus hard training');

  const ActivityLevel(this.factor, this.label, this.description);
  final double factor;
  final String label;
  final String description;
}

enum FitnessGoal {
  maintain('Maintain weight', 'Stay at your current weight', 0.0, 1.6),
  loseFat('Lose fat', 'Moderate deficit (about 20%)', -0.20, 2.0),
  buildMuscle('Build muscle', 'Small surplus (about 10%)', 0.10, 1.8),
  recomposition(
    'Body recomposition',
    'Slight deficit (about 5%) with high protein',
    -0.05,
    2.0,
  );

  const FitnessGoal(
    this.label,
    this.description,
    this.calorieAdjustment,
    this.proteinPerKg,
  );
  final String label;
  final String description;

  /// Fraction of TDEE added (+) or removed (-).
  final double calorieAdjustment;

  /// Suggested protein in grams per kg of body weight.
  final double proteinPerKg;
}

enum WeightUnit {
  kg,
  lb;

  static const double _kgPerLb = 0.45359237;

  double toKg(double value) => this == WeightUnit.kg ? value : value * _kgPerLb;
  double fromKg(double kg) => this == WeightUnit.kg ? kg : kg / _kgPerLb;
}
