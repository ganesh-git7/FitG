# FitG – Phase 1 & 2 (plus foundations for later phases)

**Status: source code only. It was written without a Flutter SDK available,
so NOTHING here has been compiled, analyzed, tested or run.** Run the steps
below and expect to fix a few small errors on first compile.

## What is implemented
- Dark / neon-green theme, 5-tab shell (Home, Nutrition, Workout, Progress, Profile)
- Onboarding (4 steps): profile, kg/lb, activity, goal -> BMI, BMR (Mifflin-St Jeor),
  TDEE, goal calorie target, protein target, with estimate disclaimers
- Profile editing that recalculates targets and APPENDS to `target_history`
  (old targets are never rewritten)
- "Delete all my data"
- SQLite schema v1 with all 14 tables, indexes, foreign keys, CHECK constraints,
  a migration hook, transactions, sync-friendly uuid/updated_at columns
- Pure-logic services with unit tests: calorie calculator, Epley 1RM, volume,
  progressive-overload classifier (distinguishes real progress from
  volume-only increases, flags >10% jumps, confirmed-trend check),
  PR detection (append-only, baselines not celebrated)

## What is NOT implemented yet (tabs show "Not built yet")
Food diary, manual food search, AI scanner + backend, exercise library,
workout logging UI, PR/overload screens, body weight, Health Connect steps,
analytics/charts. Dashboard shows 0 consumed because food logging doesn't exist yet.

## Setup
1. Install Flutter (stable, Dart >= 3.3) and Android Studio / SDK.
2. In this folder, generate the Android platform files:
   `flutter create --org com.fitg --project-name fitg --platforms android .`
   (it keeps the existing `lib/`, `test/` and `pubspec.yaml`; if it overwrites
   `pubspec.yaml`, restore the dependencies listed there)
3. `flutter pub get`
4. `flutter analyze`
5. `flutter test`
6. `flutter run` (device/emulator) or `flutter build apk --debug`

## Roadmap
3 nutrition DB + manual logging · 4 AI scanner (backend holds the vision API
key and USDA key; never put keys in the app) · 5 workouts · 6 overload/PR UI ·
7 body weight + Health Connect · 8 analytics · 9 testing/APK.
