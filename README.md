# Weather Austria

Minimalist Android weather app for Austria, using forecast data from
**[GeoSphere Austria](https://www.geosphere.at)**.

## Features

- **Daily overview** — per-day high/low, weather symbol, rain (next ~8 days).
- **Graphs** — temperature line + rain bars for the coming days.
- **Location picker** — searchable catalog of all GeoSphere forecast points;
  star locations to keep them in your favourites (seeded with Vienna).
- German UI, light/dark Material 3 theme.

## Data source

Forecasts come from the GeoSphere Austria frontend API (no auth):

- `https://www.geosphere.at/data/forecasts/daily/{point_id}` — daily overview
- `https://www.geosphere.at/data/forecasts/flexi/{point_id}` — chart time-series
- `https://www.geosphere.at/data/forecasts/points` — location catalog

Credit to GeoSphere Austria is shown in-app (each tab footer + the About dialog).

## Develop / test

```bash
flutter pub get
flutter analyze   # clean
flutter test      # 26 tests
```

## Run on Linux desktop

The app also runs as a native Linux desktop app (handy for quick testing):

```bash
flutter run -d linux            # debug run
flutter build linux --release   # -> build/linux/x64/release/bundle/
```

Requires the Linux desktop toolchain (GTK3 + CMake + ninja + clang + pkg-config).
Check with `flutter doctor` — the `Linux toolchain` line must be `[✓]`.

## Build the Android APK

Building an installable APK needs the **Android SDK** (not required for tests).
`flutter` + a JDK are assumed present; check with `flutter doctor`.

1. Install the Android SDK command-line tools (or Android Studio), then:

   ```bash
   # point flutter at the SDK and accept licenses
   flutter config --android-sdk "$ANDROID_HOME"
   sdkmanager "platform-tools" "platforms;android-35" "build-tools;35.0.0"
   yes | flutter doctor --android-licenses
   flutter doctor                       # expect [✓] Android toolchain
   ```

2. Build / run:

   ```bash
   flutter run                                  # on a connected device/emulator
   flutter build apk --release                  # -> build/app/outputs/flutter-apk/app-release.apk
   flutter install                              # install the built APK
   ```

App id: `at.lukas.weather_austria`. Targets Android (iOS not supported).

## Project layout

```
lib/
  models/    JSON parsing (weather_symbol, forecast_point, daily/flexi forecast)
  data/      geosphere_api (http), forecast_repository (cache), favourites_store
  providers/ Riverpod 3 providers
  ui/        home_screen, daily_overview, forecast_graphs, location_picker, widgets/
```

Implementation plan: `docs/superpowers/plans/2026-05-29-weather-austria-flutter-app.md`.
