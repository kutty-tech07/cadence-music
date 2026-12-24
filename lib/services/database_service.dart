import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/custom_source.dart';
import '../models/detected_track.dart';
import '../models/song.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'cadence_music.db');

    _db = await openDatabase(
      path,
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createV1Tables(db);
        await _createDetectedTracksTable(db);
        await _createPlayHistoryTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createDetectedTracksTable(db);
        }
        if (oldVersion < 3) {
          await _createPlayHistoryTable(db);
        }
      },
    );

    return _db!;
  }

  Future<void> _createV1Tables(Database db) async {
    await db.execute('''
      CREATE TABLE songs (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL,
        genre TEXT NOT NULL DEFAULT 'Music',
        duration_ms INTEGER NOT NULL DEFAULT 0,
        source_url TEXT,
        app_file_path TEXT,
        device_file_uri TEXT,
        device_display_path TEXT,
        cover_path TEXT,
        lyrics TEXT,
        storage_mode TEXT NOT NULL DEFAULT 'both',
        is_favorite INTEGER NOT NULL DEFAULT 0,
        play_count INTEGER NOT NULL DEFAULT 0,
        file_size_bytes INTEGER NOT NULL DEFAULT 0,
        mime_type TEXT NOT NULL DEFAULT 'audio/mpeg',
        date_added INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE playlists (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE playlist_songs (
        playlist_id TEXT NOT NULL,
        song_id TEXT NOT NULL,
        position INTEGER NOT NULL,
        PRIMARY KEY (playlist_id, song_id),
        FOREIGN KEY (playlist_id) REFERENCES playlists(id) ON DELETE CASCADE,
        FOREIGN KEY (song_id) REFERENCES songs(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createDetectedTracksTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS detected_tracks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL DEFAULT '',
        duration_ms INTEGER NOT NULL DEFAULT 0,
        source_app TEXT NOT NULL,
        source_url TEXT,
        direct_audio_url TEXT,
        playlist_name TEXT,
        cover_url TEXT,
        detected_at INTEGER NOT NULL,
        matched_song_id TEXT
      )
    ''');
  }

  Future<void> _createPlayHistoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS play_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_id TEXT NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL DEFAULT '',
        played_at INTEGER NOT NULL
      )
    ''');
  }

  // ---- Songs ----
  Future<List<Song>> getAllSongs() async {
    final db = await database;
    final rows = await db.query('songs', orderBy: 'date_added DESC');
    return rows.map(Song.fromMap).toList();
  }

  Future<void> upsertSong(Song song) async {
    final db = await database;
    await db.insert(
      'songs',
      song.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSong(String id) async {
    final db = await database;
    await db.delete('songs', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> incrementPlayCount(String id) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE songs SET play_count = play_count + 1 WHERE id = ?',
      [id],
    );
  }

  // ---- Play History (in-app player data) ----
  Future<void> insertPlayHistory(PlayHistoryEntry entry) async {
    final db = await database;
    await db.insert('play_history', entry.toMap());
  }

  Future<List<PlayHistoryEntry>> getPlayHistory({int limit = 150}) async {
    final db = await database;
    final rows = await db.query(
      'play_history',
      orderBy: 'played_at DESC',
      limit: limit,
    );
    return rows.map(PlayHistoryEntry.fromMap).toList();
  }

  Future<void> clearPlayHistory() async {
    final db = await database;
    await db.delete('play_history');
  }

  // ---- Playlists ----
  Future<List<Playlist>> getAllPlaylists() async {
    final db = await database;
    final rows = await db.query('playlists', orderBy: 'created_at DESC');
    final result = <Playlist>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final songsRows = await db.query(
        'playlist_songs',
        columns: ['song_id'],
        where: 'playlist_id = ?',
        whereArgs: [id],
        orderBy: 'position ASC',
      );
      result.add(
        Playlist(
          id: id,
          name: row['name'] as String,
          description: (row['description'] as String?) ?? '',
          songIds: songsRows.map((e) => e['song_id'] as String).toList(),
          createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        ),
      );
    }
    return result;
  }

  Future<void> upsertPlaylist(Playlist playlist) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'playlists',
        {
          'id': playlist.id,
          'name': playlist.name,
          'description': playlist.description,
          'created_at': playlist.createdAt.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'playlist_songs',
        where: 'playlist_id = ?',
        whereArgs: [playlist.id],
      );
      for (var i = 0; i < playlist.songIds.length; i++) {
        await txn.insert(
          'playlist_songs',
          {
            'playlist_id': playlist.id,
            'song_id': playlist.songIds[i],
            'position': i,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  Future<void> deletePlaylist(String id) async {
    final db = await database;
    await db.delete('playlists', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Detected / Radar Tracks ----
  Future<List<DetectedTrack>> getAllDetectedTracks() async {
    final db = await database;
    final rows = await db.query('detected_tracks', orderBy: 'detected_at DESC');
    return rows.map(DetectedTrack.fromMap).toList();
  }

  Future<void> upsertDetectedTrack(DetectedTrack track) async {
    final db = await database;
    await db.insert(
      'detected_tracks',
      track.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDetectedTrack(String id) async {
    final db = await database;
    await db.delete('detected_tracks', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearDetectedTracks() async {
    final db = await database;
    await db.delete('detected_tracks');
  }
}
