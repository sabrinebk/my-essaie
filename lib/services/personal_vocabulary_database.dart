import 'package:sqflite/sqflite.dart';

/// Carnet SQLite privé à chaque compte connecté.
class PersonalVocabularyDatabase {
  PersonalVocabularyDatabase._();
  static final instance = PersonalVocabularyDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await openDatabase(
      'flu_ingua_vocabulary.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE vocabulary_words (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT NOT NULL,
            word TEXT NOT NULL,
            translation TEXT NOT NULL,
            example TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE UNIQUE INDEX idx_vocabulary_user_word
          ON vocabulary_words(user_id, word COLLATE NOCASE)
        ''');
        await db.execute('''
          CREATE INDEX idx_vocabulary_user_created
          ON vocabulary_words(user_id, created_at)
        ''');
      },
    );
    return _db!;
  }

  Future<List<Map<String, Object?>>> getWords(
    String uid, {String search = ''}
  ) async {
    final db = await database;
    final term = search.trim();
    return db.query(
      'vocabulary_words',
      where: term.isEmpty
          ? 'user_id = ?'
          : 'user_id = ? AND (word LIKE ? OR translation LIKE ?)',
      whereArgs: term.isEmpty ? [uid] : [uid, '%$term%', '%$term%'],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> addWord({
    required String uid,
    required String word,
    required String translation,
    String example = '',
  }) async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    return db.insert('vocabulary_words', {
      'user_id': uid,
      'word': word.trim(),
      'translation': translation.trim(),
      'example': example.trim(),
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<int> updateWord({
    required int id,
    required String uid,
    required String word,
    required String translation,
    String example = '',
  }) async {
    final db = await database;
    return db.update('vocabulary_words', {
      'word': word.trim(),
      'translation': translation.trim(),
      'example': example.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, where: 'id = ? AND user_id = ?', whereArgs: [id, uid]);
  }

  Future<int> deleteWord({required int id, required String uid}) async {
    final db = await database;
    return db.delete(
      'vocabulary_words',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, uid],
    );
  }
}
