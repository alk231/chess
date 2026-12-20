import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_settings.dart';

class StorageService {
  static const _savedGameKey = 'saved_game_v1';
  static const _soundKey = 'setting_sound';
  static const _legalKey = 'setting_legal_moves';
  static const _themeKey = 'setting_board_theme';
  static const _hapticsKey = 'setting_haptics';
  static const _coordinatesKey = 'setting_coordinates';
  static const _themeModeKey = 'setting_theme_mode';
  static const _playerNameKey = 'setting_player_name';
  static const _avatarKey = 'setting_avatar';
  static const _pieceSetKey = 'setting_piece_set';
  static const _autoQueenKey = 'setting_auto_queen';
  static const _evaluationBarKey = 'setting_evaluation_bar';

  Future<GameSettings> loadSettings() async {
    final preferences = await SharedPreferences.getInstance();
    final themeIndex = preferences.getInt(_themeKey) ?? BoardTheme.wood.index;
    return GameSettings(
      soundOn: preferences.getBool(_soundKey) ?? true,
      showLegalMoves: preferences.getBool(_legalKey) ?? true,
      boardTheme:
          BoardTheme.values[themeIndex.clamp(0, BoardTheme.values.length - 1)],
      hapticsOn: preferences.getBool(_hapticsKey) ?? true,
      coordinatesOn: preferences.getBool(_coordinatesKey) ?? true,
      autoQueen: preferences.getBool(_autoQueenKey) ?? true,
      showEvaluationBar: preferences.getBool(_evaluationBarKey) ?? false,
      themeMode: preferences.getInt(_themeModeKey) ?? 2,
      playerName: preferences.getString(_playerNameKey) ?? 'Player',
      avatar: preferences.getInt(_avatarKey) ?? 0,
      pieceSet: preferences.getString(_pieceSetKey) ?? 'Cburnett',
    );
  }

  Future<void> saveSettings(GameSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_soundKey, settings.soundOn);
    await preferences.setBool(_legalKey, settings.showLegalMoves);
    await preferences.setInt(_themeKey, settings.boardTheme.index);
    await preferences.setBool(_hapticsKey, settings.hapticsOn);
    await preferences.setBool(_coordinatesKey, settings.coordinatesOn);
    await preferences.setBool(_autoQueenKey, settings.autoQueen);
    await preferences.setBool(_evaluationBarKey, settings.showEvaluationBar);
    await preferences.setInt(_themeModeKey, settings.themeMode);
    await preferences.setString(_playerNameKey, settings.playerName);
    await preferences.setInt(_avatarKey, settings.avatar);
    await preferences.setString(_pieceSetKey, settings.pieceSet);
  }

  Future<Map<String, dynamic>?> loadGame() async {
    final preferences = await SharedPreferences.getInstance();
    final json = preferences.getString(_savedGameKey);
    if (json == null) return null;
    return jsonDecode(json) as Map<String, dynamic>;
  }

  Future<void> saveGame({
    required List<String> sanMoves,
    required String playerColor,
    required String difficulty,
    Duration? whiteTime,
    Duration? blackTime,
    Duration? increment,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _savedGameKey,
      jsonEncode({
        'moves': sanMoves,
        'playerColor': playerColor,
        'difficulty': difficulty,
        if (whiteTime != null) 'whiteTimeSeconds': whiteTime.inSeconds,
        if (blackTime != null) 'blackTimeSeconds': blackTime.inSeconds,
        if (increment != null) 'incrementSeconds': increment.inSeconds,
      }),
    );
  }

  Future<void> clearGame() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_savedGameKey);
  }
}
