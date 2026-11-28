import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// SQLite persistence layer for the SamLoad download queue and history.
class DatabaseService {
  DatabaseService({this.databaseName = defaultDatabaseName});

  static const String defaultDatabaseName = 'samload.db';
  static const int databaseVersion = 1;

  static const String _queueTable = 'download_queue';
  static const String _historyTable = 'download_history';

  final String databaseName;
  Database? _db;

  bool get isOpen => _db?.isOpen ?? false;

  /// Opens (and initializes if needed) the SQLite database.
  Future<void> init() async {
    if (_db != null && _db!.isOpen) return;

    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, databaseName);

    _db = await openDatabase(
      dbPath,
      version: databaseVersion,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_queueTable (
        id TEXT PRIMARY KEY,
        status TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        payload TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_download_queue_status ON $_queueTable (status)',
    );
    await db.execute(
      'CREATE INDEX idx_download_queue_created_at ON $_queueTable (created_at DESC)',
    );

    await db.execute('''
      CREATE TABLE $_historyTable (
        id TEXT PRIMARY KEY,
        url TEXT NOT NULL,
        title TEXT NOT NULL,
        thumbnail TEXT,
        uploader TEXT,
        extractor TEXT,
        mode TEXT NOT NULL,
        format TEXT NOT NULL,
        quality TEXT NOT NULL,
        file_path TEXT NOT NULL,
        file_size INTEGER,
        duration INTEGER,
        completed_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_download_history_completed_at ON $_historyTable (completed_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_download_history_mode ON $_historyTable (mode)',
    );
  }

  Future<Database> _ensureDb() async {
    if (_db == null || !_db!.isOpen) {
      await init();
    }
    return _db!;
  }

  /// Returns all persisted queue tasks ordered newest-first.
  Future<List<DownloadTask>> getQueue() async {
    final db = await _ensureDb();
    final rows = await db.query(
      _queueTable,
      orderBy: 'created_at DESC',
    );

    final tasks = <DownloadTask>[];
    for (final row in rows) {
      final rawPayload = row['payload'] as String?;
      if (rawPayload == null || rawPayload.isEmpty) continue;
      try {
        final decoded = jsonDecode(rawPayload);
        if (decoded is Map<String, dynamic>) {
          tasks.add(DownloadTask.fromJson(decoded));
        } else if (decoded is Map) {
          tasks.add(DownloadTask.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {
        // Ignore corrupted queue rows instead of failing app startup.
      }
    }
    return tasks;
  }

  /// Inserts or updates a [DownloadTask] in the queue table.
  Future<void> upsertTask(DownloadTask task) async {
    final db = await _ensureDb();
    await db.insert(
      _queueTable,
      <String, Object?>{
        'id': task.id,
        'status': task.status.value,
        'created_at': task.createdAt,
        'payload': jsonEncode(task.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes a single task from the queue table by [id].
  Future<void> deleteTask(String id) async {
    final db = await _ensureDb();
    await db.delete(
      _queueTable,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Deletes all completed tasks from the queue table.
  Future<void> clearCompletedTasks() async {
    final db = await _ensureDb();
    await db.delete(
      _queueTable,
      where: 'status = ?',
      whereArgs: <Object?>[DownloadStatus.completed.value],
    );
  }

  /// Returns persisted history items, optionally filtered by [query] and [mode].
  Future<List<HistoryItem>> getHistory({
    String? query,
    DownloadMode? mode,
  }) async {
    final db = await _ensureDb();
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (mode != null) {
      whereClauses.add('mode = ?');
      whereArgs.add(mode.value);
    }

    final trimmedQuery = query?.trim().toLowerCase() ?? '';
    if (trimmedQuery.isNotEmpty) {
      final likePattern = '%$trimmedQuery%';
      whereClauses.add(
        "(LOWER(title) LIKE ? OR LOWER(COALESCE(uploader, '')) LIKE ? OR LOWER(url) LIKE ?)",
      );
      whereArgs.addAll(<Object?>[likePattern, likePattern, likePattern]);
    }

    final rows = await db.query(
      _historyTable,
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'completed_at DESC',
    );

    return rows.map(_historyFromRow).toList();
  }

  /// Inserts or replaces a [HistoryItem] in the history table.
  Future<void> insertHistory(HistoryItem item) async {
    final db = await _ensureDb();
    await db.insert(
      _historyTable,
      <String, Object?>{
        'id': item.id,
        'url': item.url,
        'title': item.title,
        'thumbnail': item.thumbnail,
        'uploader': item.uploader,
        'extractor': item.extractor,
        'mode': item.mode.value,
        'format': item.format,
        'quality': item.quality,
        'file_path': item.filePath,
        'file_size': item.fileSize,
        'duration': item.duration,
        'completed_at': item.completedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes a single history record by [id].
  Future<void> deleteHistory(String id) async {
    final db = await _ensureDb();
    await db.delete(
      _historyTable,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Deletes all rows from the history table.
  Future<void> clearHistory() async {
    final db = await _ensureDb();
    await db.delete(_historyTable);
  }

  /// Closes the database connection if open.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  HistoryItem _historyFromRow(Map<String, Object?> row) {
    return HistoryItem(
      id: (row['id'] ?? '').toString(),
      url: (row['url'] ?? '').toString(),
      title: (row['title'] ?? '').toString(),
      thumbnail: row['thumbnail'] as String?,
      uploader: row['uploader'] as String?,
      extractor: row['extractor'] as String?,
      mode: DownloadMode.fromString(row['mode']?.toString()),
      format: (row['format'] ?? 'mp4').toString(),
      quality: (row['quality'] ?? 'best').toString(),
      filePath: (row['file_path'] ?? '').toString(),
      fileSize: row['file_size'] as int?,
      duration: row['duration'] as int?,
      completedAt: (row['completed_at'] as int?) ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}
