import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<Database> openTrioloadDatabase() async {
  final directory = await getDatabasesPath();
  final path = p.join(directory, 'trioload.db');
  return openDatabase(
    path,
    version: 1,
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    },
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE history (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          source_url TEXT NOT NULL,
          platform TEXT NOT NULL,
          content_type TEXT NOT NULL,
          title TEXT,
          thumbnail_url TEXT,
          file_name TEXT,
          location TEXT,
          mime_type TEXT,
          size_bytes INTEGER,
          saved_at TEXT NOT NULL,
          kind TEXT NOT NULL,
          status TEXT NOT NULL
        )
      ''');
      await db.execute('CREATE INDEX idx_history_saved_at ON history(saved_at DESC)');
    },
  );
}
