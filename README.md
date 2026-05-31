<div align="center">

<img src="assets/icon/app_icon.png" alt="Weather Austria logo" width="120" height="120">

# Weather Austria

**Minimalist Austrian weather forecasts — powered by [GeoSphere Austria](https://www.geosphere.at).**

![Flutter](https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20Linux-44CC11)
![Data](https://img.shields.io/badge/data-GeoSphere%20Austria-0E7C8B)

</div>

A clean, no-clutter weather app for Austria. Daily overview, fine-grained
temperature and precipitation graphs, and a searchable list of locations —
built with Flutter for Android and Linux.

This app is 100% vibes only. The goal was to recreate an approximate clone of
[GeoShere Wetterprognose](https://www.geosphere.at/de/karten/wetterprognose)
which is actually usable on phones.

## Features

- **Daily overview** — per-day high/low, weather symbol and rain for the next ~8 days.
- **Fine-grained graphs** — hourly temperature line + precipitation bars, horizontally
  scrollable with a sticky value-axis and a tap-to-inspect tooltip.
- **Location picker** — search the full catalog of GeoSphere forecast points and
  star the ones you use into a favourites list (starts with Vienna).
- **Looks right anywhere** — minimalist Material 3 UI, light & dark themes.

<!-- Add screenshots here once published, e.g.:
<p align="center">
  <img src="docs/screenshots/overview.png" width="240">
  <img src="docs/screenshots/graphs.png" width="240">
</p>
-->

## Install

Grab the latest `weather-austria-vX.Y.Z.apk` from the
[**Releases**](../../releases) page and open it on your Android phone. You may
need to allow installing apps from unknown sources. The APK is debug-signed
(not a Play Store build), which is fine for sideloading.

## Data source & credit

All forecasts come from the public GeoSphere Austria frontend API (no auth):

| Endpoint | Purpose |
| --- | --- |
| `https://www.geosphere.at/data/forecasts/daily/{point_id}` | daily overview |
| `https://www.geosphere.at/data/forecasts/flexi/{point_id}` | time-series for the graphs |
| `https://www.geosphere.at/data/forecasts/points` | location catalog |

Weather data © **GeoSphere Austria**.

## Build from source

Prerequisites: the [Flutter SDK](https://docs.flutter.dev/get-started/install)
(3.41+) and a JDK. Then:

```bash
flutter pub get
flutter analyze   # static analysis (clean)
flutter test      # unit + widget tests
```

### Android APK

Requires the Android SDK (`flutter doctor` should show `[✓] Android toolchain`):

```bash
flutter build apk --release   # -> build/app/outputs/flutter-apk/app-release.apk
flutter install               # install on a connected device
```

App id: `at.lukas.weather_austria`. iOS is not supported.

### Linux desktop

Handy for quick testing on a development machine:

```bash
flutter run -d linux            # debug run
flutter build linux --release   # -> build/linux/x64/release/bundle/
```

Requires the Linux desktop toolchain (GTK3 + CMake + ninja + clang + pkg-config);
`flutter doctor` should show `[✓] Linux toolchain`.

## Releases (maintainers)

Releases are automated. Pushing a version tag builds the Android APK and
publishes it to a GitHub Release via
[`.github/workflows/release.yml`](.github/workflows/release.yml):

```bash
git tag v1.0.0
git push origin v1.0.0
```

The workflow builds `flutter build apk --release` (debug-signed) and attaches
`weather-austria-v1.0.0.apk` to the Release, with auto-generated release notes.

## Tech stack

Flutter · [Riverpod](https://riverpod.dev) (state) · [fl_chart](https://pub.dev/packages/fl_chart)
(graphs) · `http` · `shared_preferences` · `intl`.

```
lib/
  models/    JSON parsing (weather_symbol, forecast_point, daily/flexi forecast)
  data/      geosphere_api (http), forecast_repository (cache), favourites_store
  providers/ Riverpod providers
  ui/        home_screen, daily_overview, forecast_graphs, location_picker, widgets/
```

## License

The application code is released under the MIT License — see [`LICENSE`](LICENSE).
Weather data is provided by and remains © GeoSphere Austria.
