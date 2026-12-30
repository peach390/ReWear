import 'compatibility_rules.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'schema_v3.dart';
import 'sync_queue.dart';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final instance = DatabaseHelper();

  final String filename;
  final DatabaseFactory _factory;
  Future<Database>? _opening;

  DatabaseHelper({String? uid, DatabaseFactory? factory})
    : filename = uid == null ? 'rewear.db' : _accountFilename(uid),
      _factory = factory ?? databaseFactory;

  static String _accountFilename(String uid) {
    if (uid.trim().isEmpty) throw ArgumentError('UID lipsă');
    return 'rewear_${sha256.convert(utf8.encode(uid))}.db';
  }

  Future<Database> get database => _opening ??= _initDatabase();

  Future<void> close() async {
    final pending = _opening;
    if (pending == null) return;
    try {
      await (await pending).close();
    } finally {
      _opening = null;
    }
  }

  Future<Database> _initDatabase() async {
    final path = join(await _factory.getDatabasesPath(), filename);
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _createDB,
        onUpgrade: _upgradeDB,
      ),
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await _upgradeDB(db, 1, version);
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createVersion2Tables(db);
    }
    if (oldVersion < 3) await createVersion3(db);
    if (oldVersion < 4) await createVersion4(db);
    if (oldVersion < 5) await seedCompatibility(db);
  }

  Future<void> _createVersion2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE subcategories (
        id INTEGER PRIMARY KEY,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        FOREIGN KEY (category_id)
          REFERENCES categories(id),
        UNIQUE (category_id, name)
      )
    ''');

    await db.execute('''
      CREATE TABLE colors (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE materials (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE styles (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE seasons (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )
    ''');
  }
}
