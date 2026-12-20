enum Difficulty {
  beginner('Beginner', 1320, 0, 300),
  easy('Easy', 1500, 5, 500),
  medium('Medium', 1800, 10, 700),
  hard('Hard', 2200, 15, 900),
  expert('Expert', 2600, 20, 1100),
  maximum('Maximum', 3200, 20, 1800);

  const Difficulty(this.label, this.rating, this.skillLevel, this.moveTimeMs);

  final String label;
  final int rating;
  final int skillLevel;
  final int moveTimeMs;
}

enum PlayerColor { white, black, random }

enum BoardTheme {
  forest(ColorPair(0xFFEEEED2, 0xFF769656)),
  wood(ColorPair(0xFFF0D9B5, 0xFFB58863)),
  ocean(ColorPair(0xFFDDECF2, 0xFF5A8FA3)),
  slate(ColorPair(0xFFE6E8EB, 0xFF718096)),
  purple(ColorPair(0xFFE8DDF2, 0xFF75518A));

  const BoardTheme(this.colors);

  final ColorPair colors;
}

class ColorPair {
  const ColorPair(this.light, this.dark);
  final int light;
  final int dark;
}

class GameSettings {
  const GameSettings({
    this.soundOn = true,
    this.showLegalMoves = true,
    this.boardTheme = BoardTheme.wood,
    this.hapticsOn = true,
    this.coordinatesOn = true,
    this.autoQueen = true,
    this.showEvaluationBar = false,
    this.themeMode = 2,
    this.pieceSet = 'Cburnett',
    this.playerName = 'Player',
    this.avatar = 0,
  });

  final bool soundOn;
  final bool showLegalMoves;
  final BoardTheme boardTheme;
  final bool hapticsOn;
  final bool coordinatesOn;
  final bool autoQueen;
  final bool showEvaluationBar;
  final int themeMode;
  final String pieceSet;
  final String playerName;
  final int avatar;

  GameSettings copyWith({
    bool? soundOn,
    bool? showLegalMoves,
    BoardTheme? boardTheme,
    bool? hapticsOn,
    bool? coordinatesOn,
    bool? autoQueen,
    bool? showEvaluationBar,
    int? themeMode,
    String? pieceSet,
    String? playerName,
    int? avatar,
  }) => GameSettings(
    soundOn: soundOn ?? this.soundOn,
    showLegalMoves: showLegalMoves ?? this.showLegalMoves,
    boardTheme: boardTheme ?? this.boardTheme,
    hapticsOn: hapticsOn ?? this.hapticsOn,
    coordinatesOn: coordinatesOn ?? this.coordinatesOn,
    autoQueen: autoQueen ?? this.autoQueen,
    showEvaluationBar: showEvaluationBar ?? this.showEvaluationBar,
    themeMode: themeMode ?? this.themeMode,
    pieceSet: pieceSet ?? this.pieceSet,
    playerName: playerName ?? this.playerName,
    avatar: avatar ?? this.avatar,
  );
}
