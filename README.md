# FitG – AI-Powered Fitness Companion

FitG is a Flutter-based fitness application designed to help users track nutrition, manage workouts, monitor fitness progress, and make informed training decisions.

## Technology Stack

- Flutter & Dart
- SQLite (sqflite)
- Provider (State Management)
- Material 3
- Android & Web development support

## Implemented Features

### Phase 1 – Foundation & Onboarding
- Premium dark theme with neon-green accents
- User onboarding and profile management
- Height, weight, age, biological sex and activity level
- Fitness goal selection

### Phase 2 – Fitness Calculations & Dashboard
- BMI calculation
- BMR using Mifflin-St Jeor equation
- TDEE calculation
- Daily calorie and protein targets
- Historical target tracking
- Five-tab navigation

### Phase 3 – Nutrition Tracking
- Bundled food database
- Food search
- Manual food logging
- Meal-wise nutrition diary
- Portion-based macro calculations
- Custom food entries
- Edit and delete food entries
- Undo deletion
- Daily calorie and macronutrient summaries
- Date-specific nutrition targets

## Upcoming Features

- AI-powered food image recognition
- Food portion and nutrition estimation
- Workout logging and exercise library
- Progressive overload tracking
- Personal records (PRs)
- Body weight tracking
- Android Health Connect integration
- Fitness analytics and charts

## Architecture

The application follows a modular architecture:

- `core/` – Constants, theme and utilities
- `models/` – Application data models
- `database/` – SQLite database and migrations
- `providers/` – State management
- `services/` – Business logic and calculations
- `screens/` – Application screens
- `widgets/` – Reusable UI components
- `test/` – Automated tests

## Getting Started

### Requirements
- Flutter SDK
- Dart SDK
- Android Studio / Android SDK
- Visual Studio Code (recommended)

### Installation

```bash
git clone https://github.com/ganesh-git7/FitG.git
cd FitG
flutter pub get
```

### Run the Application

```bash
flutter run
```

### Run Tests

```bash
flutter analyze
flutter test
```

## Development Status

Phases 1, 2 and 3 have been implemented and tested by the developer.

Upcoming phases are under development. Features such as AI food scanning and Health Connect must not be considered functional until their integrations are implemented and verified.

## Security

API keys and backend credentials must never be stored directly in the Flutter application.

## License

All rights reserved. Licensing details to be determined.