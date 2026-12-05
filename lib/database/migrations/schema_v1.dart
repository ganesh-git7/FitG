/// Schema version 1. Conventions (to support future cloud sync):
///  - TEXT uuid primary keys, created_at / updated_at (UTC ISO-8601),
///    deleted_at for soft deletes on user-editable tables.
///  - Calendar days are stored as local 'yyyy-MM-dd' text.
const List<String> schemaV1 = [
  '''
CREATE TABLE user_profile (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  age INTEGER NOT NULL CHECK (age BETWEEN 10 AND 120),
  sex TEXT NOT NULL CHECK (sex IN ('male','female')),
  weight_kg REAL NOT NULL CHECK (weight_kg > 0),
  height_cm REAL NOT NULL CHECK (height_cm > 0),
  activity_level TEXT NOT NULL,
  goal TEXT NOT NULL,
  weight_unit TEXT NOT NULL DEFAULT 'kg',
  target_weight_kg REAL,
  step_goal INTEGER,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''',
  '''
CREATE TABLE target_history (
  id TEXT PRIMARY KEY,
  profile_id TEXT NOT NULL REFERENCES user_profile(id) ON DELETE CASCADE,
  effective_from TEXT NOT NULL,
  weight_kg REAL NOT NULL,
  height_cm REAL NOT NULL,
  age INTEGER NOT NULL,
  sex TEXT NOT NULL,
  activity_level TEXT NOT NULL,
  goal TEXT NOT NULL,
  bmr REAL NOT NULL,
  tdee REAL NOT NULL,
  calorie_target INTEGER NOT NULL,
  protein_target_g INTEGER NOT NULL,
  created_at TEXT NOT NULL
)''',
  'CREATE INDEX idx_target_history_effective ON target_history(effective_from)',
  '''
CREATE TABLE food_entries (
  id TEXT PRIMARY KEY,
  logged_date TEXT NOT NULL,
  logged_at TEXT NOT NULL,
  meal TEXT NOT NULL CHECK (meal IN
    ('breakfast','lunch','evening_snack','dinner','other_snack')),
  name TEXT NOT NULL,
  weight_g REAL NOT NULL CHECK (weight_g >= 0),
  calories REAL NOT NULL CHECK (calories >= 0),
  protein_g REAL NOT NULL CHECK (protein_g >= 0),
  carbs_g REAL NOT NULL CHECK (carbs_g >= 0),
  fat_g REAL NOT NULL CHECK (fat_g >= 0),
  source TEXT NOT NULL CHECK (source IN ('ai_scan','search','manual')),
  confidence REAL,
  image_path TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT
)''',
  'CREATE INDEX idx_food_entries_date ON food_entries(logged_date)',
  '''
CREATE TABLE food_components (
  id TEXT PRIMARY KEY,
  food_entry_id TEXT NOT NULL REFERENCES food_entries(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  weight_g REAL NOT NULL,
  calories REAL NOT NULL,
  protein_g REAL NOT NULL,
  carbs_g REAL NOT NULL,
  fat_g REAL NOT NULL,
  nutrition_cache_id TEXT REFERENCES nutrition_cache(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL
)''',
  'CREATE INDEX idx_food_components_entry ON food_components(food_entry_id)',
  '''
CREATE TABLE nutrition_cache (
  id TEXT PRIMARY KEY,
  source TEXT NOT NULL,
  source_food_id TEXT NOT NULL,
  name TEXT NOT NULL,
  calories_per_100g REAL NOT NULL,
  protein_per_100g REAL NOT NULL,
  carbs_per_100g REAL NOT NULL,
  fat_per_100g REAL NOT NULL,
  fetched_at TEXT NOT NULL,
  UNIQUE (source, source_food_id)
)''',
  '''
CREATE TABLE exercises (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL COLLATE NOCASE UNIQUE,
  muscle_group TEXT NOT NULL CHECK (muscle_group IN
    ('chest','back','shoulders','biceps','triceps','legs','abs','full_body')),
  is_custom INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT
)''',
  '''
CREATE TABLE exercise_variations (
  id TEXT PRIMARY KEY,
  exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE CASCADE,
  name TEXT NOT NULL COLLATE NOCASE,
  is_custom INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  UNIQUE (exercise_id, name)
)''',
  '''
CREATE TABLE workout_sessions (
  id TEXT PRIMARY KEY,
  performed_date TEXT NOT NULL,
  started_at TEXT NOT NULL,
  ended_at TEXT,
  name TEXT,
  notes TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT
)''',
  'CREATE INDEX idx_workout_sessions_date ON workout_sessions(performed_date)',
  '''
CREATE TABLE workout_exercise_entries (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES workout_sessions(id) ON DELETE CASCADE,
  variation_id TEXT NOT NULL REFERENCES exercise_variations(id) ON DELETE RESTRICT,
  position INTEGER NOT NULL,
  rest_seconds INTEGER,
  notes TEXT,
  UNIQUE (session_id, position)
)''',
  'CREATE INDEX idx_wee_variation ON workout_exercise_entries(variation_id)',
  '''
CREATE TABLE workout_sets (
  id TEXT PRIMARY KEY,
  entry_id TEXT NOT NULL REFERENCES workout_exercise_entries(id) ON DELETE CASCADE,
  set_number INTEGER NOT NULL,
  weight_kg REAL NOT NULL CHECK (weight_kg >= 0),
  reps INTEGER NOT NULL CHECK (reps > 0),
  is_warmup INTEGER NOT NULL DEFAULT 0,
  rest_seconds INTEGER,
  UNIQUE (entry_id, set_number)
)''',
  // Append-only: new records are inserted, old ones are never overwritten.
  '''
CREATE TABLE personal_records (
  id TEXT PRIMARY KEY,
  variation_id TEXT NOT NULL REFERENCES exercise_variations(id) ON DELETE CASCADE,
  pr_type TEXT NOT NULL CHECK (pr_type IN
    ('max_weight','best_reps_at_weight','estimated_1rm')),
  value REAL NOT NULL,
  weight_kg REAL,
  reps INTEGER,
  previous_value REAL,
  is_baseline INTEGER NOT NULL DEFAULT 0,
  source_set_id TEXT REFERENCES workout_sets(id) ON DELETE SET NULL,
  achieved_at TEXT NOT NULL,
  created_at TEXT NOT NULL
)''',
  'CREATE INDEX idx_pr_variation_type ON personal_records(variation_id, pr_type, achieved_at)',
  '''
CREATE TABLE body_weight_history (
  id TEXT PRIMARY KEY,
  measured_date TEXT NOT NULL UNIQUE,
  weight_kg REAL NOT NULL CHECK (weight_kg > 0),
  note TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''',
  '''
CREATE TABLE daily_steps (
  id TEXT PRIMARY KEY,
  step_date TEXT NOT NULL,
  source TEXT NOT NULL,
  steps INTEGER NOT NULL CHECK (steps >= 0),
  is_manual INTEGER NOT NULL DEFAULT 0,
  synced_at TEXT,
  UNIQUE (step_date, source)
)''',
  '''
CREATE TABLE daily_activity_summaries (
  id TEXT PRIMARY KEY,
  summary_date TEXT NOT NULL UNIQUE,
  steps_total INTEGER NOT NULL DEFAULT 0,
  active_calories REAL NOT NULL DEFAULT 0,
  workout_completed INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
)''',
];

/// Children first, so rows can be deleted without breaking foreign keys.
const List<String> allTablesDeleteOrder = [
  'personal_records',
  'workout_sets',
  'workout_exercise_entries',
  'workout_sessions',
  'exercise_variations',
  'exercises',
  'food_components',
  'food_entries',
  'nutrition_cache',
  'body_weight_history',
  'daily_steps',
  'daily_activity_summaries',
  'target_history',
  'user_profile',
];
