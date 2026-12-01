import 'package:sqflite/sqflite.dart';

import '../models/history_entry.dart';

class HistoryRepository {
  HistoryRepository(this._database);

  final Database _database;

  Future<List<HistoryEntry>> list({int limit = 200}) async {
    final rows = await _database.query(
      'history',
      orderBy: 'saved_at DESC',
      limit: limit,
    );
    return rows.map(HistoryEntry.fromMap).toList(growable: false);
  }

  Future<HistoryEntry> insert(HistoryEntry entry) async {
    final id = await _database.insert('history', entry.toMap()..remove('id'));
    return entry.copyWith(id: id);
  }

  Future<void> delete(int id) async {
    await _database.delete('history', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clear() async {
    await _database.delete('history');
  }
}
