# Shidoku

A cozy, ad-free logic puzzle with shiba inu. Place one shiba in every row, every column and every colour region, and never let two shibas touch, not even diagonally.

**Play:** https://cyborgshadow.github.io/shidoku/

## Features
- Freshly generated puzzles, each with exactly one answer that can be reached by logic alone (no guessing)
- Levels from 5×5 up to 9×9, a daily puzzle, and free play at Easy, Medium or Hard
- Paw-mark notes (tap or drag), undo, explained hints, optional hearts
- Calm generated music and sound effects (Web Audio, no audio files)
- Works offline and can be added to a phone's home screen
- No ads, no tracking, no accounts. Progress is stored only in the browser's local storage on that device.

## How puzzles are made
1. Hide an answer: one shiba per row and column with no two touching.
2. Grow a colour region around each shiba with a weighted random flood fill.
3. Search for other answers; while one exists, hand one of its squares to a neighbouring region so that answer breaks.
4. Check the puzzle with a solver that reasons like a person (single spots, line and colour confinement, one-step look-ahead). That also sets Easy, Medium or Hard.

## Run locally
It is one static page. Open `index.html`, or serve the folder with any static server, e.g. `python3 -m http.server`.
