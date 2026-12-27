import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Quản lý JWT Token bằng SQLite.
class TokenStorage {
  TokenStorage._();

  static Database? _database;

  static const String _databaseName = 'parking_client.db';
  static const String _tableName = 'auth_token';
  static const int _tokenId = 1;

  /// Khởi tạo cơ sở dữ liệu.
  static Future<Database> get _db async {
    if (_database != null) {
      return _database!;
    }

    final databasePath = await getDatabasesPath();

    final path = join(
      databasePath,
      _databaseName,
    );

    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableName (
            id INTEGER PRIMARY KEY,
            token TEXT NOT NULL
          )
        ''');
      },
    );

    return _database!;
  }

  /// Đọc JWT.
  static Future<String?> read() async {
    final db = await _db;

    final result = await db.query(
      _tableName,
      columns: ['token'],
      where: 'id = ?',
      whereArgs: [_tokenId],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    final token = result.first['token'] as String;

    if (token.trim().isEmpty) {
      return null;
    }

    return token;
  }

  /// Lưu JWT.
  static Future<void> save(String token) async {
    final value = token.trim();

    if (value.isEmpty) {
      throw ArgumentError(
        'JWT Token không được để trống.',
      );
    }

    final db = await _db;

    await db.insert(
      _tableName,
      {
        'id': _tokenId,
        'token': value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Xóa JWT khi đăng xuất.
  static Future<void> clear() async {
    final db = await _db;

    await db.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [_tokenId],
    );
  }

  /// Kiểm tra đã có JWT hay chưa.
  static Future<bool> hasToken() async {
    final token = await read();

    return token != null;
  }
}