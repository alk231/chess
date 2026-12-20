# Offline assets

The app runs without network access. Optional asset packs can be added here:

- `fonts/`: place an Inter or Poppins `.ttf` file and register it in `pubspec.yaml`.
- `sounds/`: add CC0 WAV/MP3 files for move, capture, check, castle, promote,
  game start, game end, and illegal move.
- `pieces/`: add licensed SVG piece sets such as Cburnett and Merida.
- `data/`: bundled compressed JSON puzzle catalog. The current pack contains
  10,000 Lichess puzzles; `LICHESS-CC0.txt` records the source license.
- `openings/`: the `a.tsv`–`e.tsv` ECO catalog from
  [lichess-org/chess-openings](https://github.com/lichess-org/chess-openings),
  licensed under CC0 1.0. The app loads and searches these files offline;
  `COPYING.txt` contains the license text.

When distributing the app, retain each asset's license and attribution.
