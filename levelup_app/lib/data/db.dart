import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// Basit belge deposu: her kayıt (tür, id) anahtarıyla JSON olarak tutulur.
/// Tek dosya, yerel, internetsiz. Konum: %APPDATA%\com.levelup\levelup\levelup.db
class Db {
  Db._(this._db);
  final Database _db;

  static Future<Db> open() async {
    // LEVELUP_DATA_DIR verilirse veri orada tutulur (demo, ekran görüntüsü, test); yoksa %APPDATA%.
    final custom = Platform.environment['LEVELUP_DATA_DIR'];
    final dir = custom != null && custom.isNotEmpty ? Directory(custom) : await getApplicationSupportDirectory();
    await Directory(dir.path).create(recursive: true);
    final db = sqlite3.open('${dir.path}${Platform.pathSeparator}levelup.db');
    db.execute('PRAGMA journal_mode=WAL;');
    db.execute('CREATE TABLE IF NOT EXISTS items (kind TEXT NOT NULL, id TEXT NOT NULL, data TEXT NOT NULL, PRIMARY KEY (kind, id));');
    db.execute('CREATE TABLE IF NOT EXISTS kv (key TEXT PRIMARY KEY, value TEXT NOT NULL);');
    return Db._(db);
  }

  String get path => _db.select('PRAGMA database_list;').first['file'] as String;

  List<Map<String, Object?>> all(String kind) => [
        for (final r in _db.select('SELECT data FROM items WHERE kind = ?', [kind]))
          (jsonDecode(r['data'] as String) as Map).cast<String, Object?>()
      ];

  void put(String kind, String id, Map<String, Object?> data) =>
      _db.execute('INSERT OR REPLACE INTO items (kind, id, data) VALUES (?, ?, ?)', [kind, id, jsonEncode(data)]);

  void remove(String kind, String id) => _db.execute('DELETE FROM items WHERE kind = ? AND id = ?', [kind, id]);

  String? getKv(String key) {
    final r = _db.select('SELECT value FROM kv WHERE key = ?', [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  void setKv(String key, String? value) => value == null
      ? _db.execute('DELETE FROM kv WHERE key = ?', [key])
      : _db.execute('INSERT OR REPLACE INTO kv (key, value) VALUES (?, ?)', [key, value]);

  /// Yedek için bütün kayıtlar: {kind, id, data}.
  List<Map<String, Object?>> dumpItems() => [
        for (final r in _db.select('SELECT kind, id, data FROM items ORDER BY kind, id'))
          {'kind': r['kind'], 'id': r['id'], 'data': jsonDecode(r['data'] as String)}
      ];

  Map<String, String> dumpKv() => {for (final r in _db.select('SELECT key, value FROM kv')) r['key'] as String: r['value'] as String};

  /// Her şeyi siler ve verilenlerle değiştirir (tek işlem: yarıda kalırsa hiçbir şey değişmez).
  void replaceAll(List<Map<String, Object?>> items, Map<String, String> kv) => transaction(() {
        _db.execute('DELETE FROM items');
        _db.execute('DELETE FROM kv');
        for (final i in items) {
          _db.execute('INSERT OR REPLACE INTO items (kind, id, data) VALUES (?, ?, ?)', ['${i['kind']}', '${i['id']}', jsonEncode(i['data'])]);
        }
        kv.forEach((k, v) => _db.execute('INSERT OR REPLACE INTO kv (key, value) VALUES (?, ?)', [k, v]));
      });

  void transaction(void Function() body) {
    _db.execute('BEGIN');
    try {
      body();
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  void close() => _db.close();
}
