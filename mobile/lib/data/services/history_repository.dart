import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/history_entry.dart';

abstract class HistoryRepository {
  Future<List<HistoryEntry>> list({int limit = 200});
  Future<HistoryEntry> insert(HistoryEntry entry);
  Future<void> delete(int id);
  Future<void> clear();
}

class SqfliteHistoryRepository implements HistoryRepository {
  SqfliteHistoryRepository(this._database);

  final Database _database;

  @override
  Future<List<HistoryEntry>> list({int limit = 200}) async {
    final rows = await _database.query(
      'history',
      orderBy: 'saved_at DESC',
      limit: limit,
    );
    return rows.map(HistoryEntry.fromMap).toList(growable: false);
  }

  @override
  Future<HistoryEntry> insert(HistoryEntry entry) async {
    final id = await _database.insert('history', entry.toMap()..remove('id'));
    return entry.copyWith(id: id);
  }

  @override
  Future<void> delete(int id) async {
    await _database.delete('history', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> clear() async {
    await _database.delete('history');
  }
}

class WebHistoryRepository implements HistoryRepository {
  WebHistoryRepository(this._preferences);

  final SharedPreferences _preferences;

  static const _entriesKey = 'history.entries';
  static const _nextIdKey = 'history.next_id';

  List<HistoryEntry> _readAll() {
    final raw = _preferences.getString(_entriesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((item) => HistoryEntry.fromMap(item.map((k, v) => MapEntry(k.toString(), v))))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeAll(List<HistoryEntry> entries) async {
    final encoded = jsonEncode(entries.map((entry) => entry.toMap()).toList(growable: false));
    await _preferences.setString(_entriesKey, encoded);
  }

  @override
  Future<List<HistoryEntry>> list({int limit = 200}) async {
    final entries = _readAll()..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    if (entries.length > limit) {
      return entries.take(limit).toList(growable: false);
    }
    return entries;
  }

  @override
  Future<HistoryEntry> insert(HistoryEntry entry) async {
    final nextId = (_preferences.getInt(_nextIdKey) ?? 0) + 1;
    await _preferences.setInt(_nextIdKey, nextId);
    final saved = entry.copyWith(id: nextId);
    final entries = _readAll()..insert(0, saved);
    await _writeAll(entries);
    return saved;
  }

  @override
  Future<void> delete(int id) async {
    final entries = _readAll()..removeWhere((entry) => entry.id == id);
    await _writeAll(entries);
  }

  @override
  Future<void> clear() async {
    await _preferences.remove(_entriesKey);
  }
}
