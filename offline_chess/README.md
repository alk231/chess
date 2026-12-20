# Offline Chess

A free, offline-first Flutter chess app for Android and iOS. Play Stockfish at five
difficulty levels, with legal move validation, unlimited hints, undo, move notes,
board flipping, settings, and automatic in-progress game saving. The app does not
make network requests and has no login, ads, subscriptions, or cloud AI.

## Requirements and run

- Flutter SDK with Dart 3.13 or newer.
- Android Studio/Android SDK for Android builds.
- JDK 17 for Android builds (the Stockfish plugin's Android build still uses legacy Gradle conventions).
- Xcode 15 or newer for iOS builds (iOS deployment target is 15.0).

```powershell
cd offline_chess
flutter pub get
flutter run
```

The Stockfish package includes its native engine and runs it off the UI isolate.
No Stockfish download or internet connection is needed at runtime.

## Android setup

- The app uses `minSdk = 21`, matching the Stockfish package minimum.
- The NDK version follows the Flutter SDK's `flutter.ndkVersion` setting.
- No permissions are required; in particular, the app does not request internet access.
- The Stockfish Android binary supports `arm64-v8a`, `armeabi-v7a`, and `x86_64`.
- If Flutter selects a newer Java runtime, point it at JDK 17 before building:

```powershell
flutter config --jdk-dir "C:\path\to\jdk-17"
```

Build an APK with:

```powershell
flutter build apk
```

## Project layout

```text
lib/
  models/       game settings and move commentary models
  providers/    Riverpod game state and turn orchestration
  screens/      home, game, and settings screens
  services/     Stockfish, hint, commentary, and local storage
  widgets/      chessboard, move feed, and game-over dialog
```

Game settings and an unfinished game are stored locally with `shared_preferences`.
Saved moves are replayed through the chess rules library on resume.

## Asset preparation

The app is fully offline at runtime. Optional assets are documented in
`assets/README.md`.

1. Download the Inter or Poppins font under an allowed license.
2. Add the font files to `assets/fonts/` and add matching `fonts:` entries.
3. Add CC0 move/capture/check/castle/promote/game-end audio to `assets/sounds/`.
4. Add Cburnett and Merida SVG piece sets and their licenses to
   `assets/pieces/licenses/`.
5. The app bundles 10,000 real Lichess puzzles from the 2026-12-02 CC0
   database snapshot in `assets/data/puzzles.json.gz`. To rebuild the pack
   from an extracted CSV, run:
   `dart run tools/build_puzzles.dart lichess_db_puzzle.csv assets/data/puzzles.json.gz`
   The importer streams the CSV and writes gzip-compressed JSON. An optional
   third argument sets the maximum rows, for example `5000`; use `all` to
   import every row in the source. The app loads the bundled asset
   asynchronously and uses its built-in starter set if the asset is absent.
   The full source contains over six million puzzles; importing all of them
   would make the app substantially larger. See `assets/data/LICHESS-CC0.txt`.
6. The Lichess ECO opening catalog is bundled in `assets/openings/` as
   `a.tsv`–`e.tsv` and is available offline. The dataset is from
   [lichess-org/chess-openings](https://github.com/lichess-org/chess-openings)
   and is released under CC0 1.0; see `assets/openings/COPYING.txt`.

## Verification

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
