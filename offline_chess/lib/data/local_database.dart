import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    final directory = await getApplicationDocumentsDirectory();
    final path = p.join(directory.path, 'offline_chess.db');
    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE game_history(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            played_at TEXT NOT NULL,
            result TEXT,
            opening TEXT,
            difficulty TEXT,
            player_color TEXT,
            san_moves TEXT,
            accuracy REAL
          )
        ''');
        await db.execute('''
          CREATE TABLE weak_spots(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            fen TEXT NOT NULL,
            played_move TEXT,
            best_move TEXT,
            phase TEXT,
            tactic TEXT,
            classification TEXT,
            correct_streak INTEGER DEFAULT 0,
            next_review TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE progress(
            key TEXT PRIMARY KEY,
            value INTEGER NOT NULL
          )
        ''');
      },
    );
    return _database!;
  }

  Future<int> saveGame({
    required String result,
    required String difficulty,
    required String playerColor,
    required List<String> sanMoves,
    double accuracy = 100,
  }) async {
    final db = await database;
    return db.insert('game_history', {
      'played_at': DateTime.now().toIso8601String(),
      'result': result,
      'opening': 'Opening analysis pending',
      'difficulty': difficulty,
      'player_color': playerColor,
      'san_moves': sanMoves.join(' '),
      'accuracy': accuracy,
    });
  }

  Future<List<Map<String, Object?>>> gameHistory() async {
    final db = await database;
    return db.query('game_history', orderBy: 'played_at DESC');
  }

  Future<int> saveWeakSpot({
    required String fen,
    required String playedMove,
    required String bestMove,
    required String phase,
    required String tactic,
    required String classification,
  }) async {
    final db = await database;
    return db.insert('weak_spots', {
      'fen': fen,
      'played_move': playedMove,
      'best_move': bestMove,
      'phase': phase,
      'tactic': tactic,
      'classification': classification,
      'correct_streak': 0,
      'next_review': DateTime.now()
          .add(const Duration(days: 1))
          .toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> weakSpots() async {
    final db = await database;
    return db.query(
      'weak_spots',
      where: 'correct_streak < 3',
      orderBy: 'next_review ASC',
    );
  }

  Future<void> updateWeakSpotStreak(int id, int streak) async {
    final db = await database;
    final nextReview = streak >= 3
        ? DateTime.now()
        : DateTime.now().add(Duration(days: streak == 0 ? 1 : 3));
    await db.update(
      'weak_spots',
      {'correct_streak': streak, 'next_review': nextReview.toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> setProgress(String key, int value) async {
    final db = await database;
    await db.insert('progress', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> progress(String key, {int fallback = 0}) async {
    final db = await database;
    final rows = await db.query(
      'progress',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return fallback;
    return (rows.first['value'] as num).toInt();
  }
}
