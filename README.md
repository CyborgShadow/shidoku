# Shidoku: Shiba Puzzle

A cozy, ad-free logic puzzle with shiba inu. Place one shiba in every row, every column and every color region, and never let two shibas touch, not even diagonally.

**Play:** https://cyborgshadow.github.io/shidoku/ · coming to the App Store, Google Play and Steam

## Features
- Freshly generated puzzles, each with exactly one answer that can be reached by logic alone (no guessing)
- Levels from 5×5 up to 9×9, a daily puzzle, and free play at Easy, Medium or Hard
- Paw-mark notes (tap or drag), undo, explained hints, optional hearts
- Calm generated music and sound effects, haptics on phones
- No ads, no tracking, no accounts. Progress is stored only on your device.

## How puzzles are made
1. Hide an answer: one shiba per row and column with no two touching.
2. Grow a color region around each shiba with a weighted random flood fill.
3. Search for other answers; while one exists, hand one of its squares to a neighboring region so that answer breaks.
4. Check the puzzle with a solver that reasons like a person (single spots, line and color confinement, one-step look-ahead). That also sets Easy, Medium or Hard.

## Code
- `app/`: the Flutter app for web, Android, iOS, Windows, Linux and macOS. `lib/engine.dart` is the puzzle engine, `lib/game.dart` the rules and saving, `lib/ui/` the screens, `lib/audio/` the synthesized sound.
- `index.html` (repo root): the original single-file web version, kept as the reference the Flutter engine is tested against.
- `docs/RELEASING.md`: store setup and how updates ship.

```sh
cd app
flutter run -d chrome     # or windows, macos, linux, an attached phone
flutter test
```
