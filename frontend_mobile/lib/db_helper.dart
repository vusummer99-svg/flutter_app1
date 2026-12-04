import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'cart.dart';

class DbHelper {
  DbHelper._init();
  static final DbHelper instance = DbHelper._init();
  Database? _database;
  final List<CartItem> _inMemoryCart = [];

  Future<Database?> get database async {
    try {
      _database ??= await _initDb();
      return _database;
    } catch (e) {
      debugPrint('Lỗi khởi tạo SQLite local DB: $e');
      return null;
    }
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'healthcare_local.db');
    final db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await _ensureTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await _ensureTables(db);
      },
      onOpen: (db) async {
        await _ensureTables(db);
      },
    );
    await _ensureTables(db);
    return db;
  }

  Future<void> _ensureTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS temp_cart(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        productId INTEGER,
        product_id INTEGER,
        name TEXT,
        product_name TEXT,
        price REAL,
        unit_price REAL,
        imageUrl TEXT,
        product_image TEXT,
        quantity INTEGER NOT NULL DEFAULT 1
      )
    ''');
    final cols = <String, String>{
      'productId': 'INTEGER',
      'product_id': 'INTEGER',
      'name': 'TEXT',
      'product_name': 'TEXT',
      'price': 'REAL',
      'unit_price': 'REAL',
      'imageUrl': 'TEXT',
      'product_image': 'TEXT',
      'quantity': 'INTEGER DEFAULT 1',
    };
    for (final entry in cols.entries) {
      try {
        await db.execute('ALTER TABLE temp_cart ADD COLUMN ${entry.key} ${entry.value}');
      } catch (_) {}
    }
  }

  Future<List<CartItem>> getTempCartItems() async {
    try {
      final db = await database;
      if (db != null) {
        final maps = await db.query('temp_cart');
        final items = maps.map((m) => CartItem.fromMap(m)).toList();
        if (items.isNotEmpty) return items;
      }
    } catch (e) {
      debugPrint('Lỗi đọc giỏ hàng SQLite: $e');
    }
    return List<CartItem>.from(_inMemoryCart);
  }

  Future<void> addToTempCart(int productId, String name, double price, String? imageUrl, int quantity) async {
    // 1. Luôn cập nhật bộ nhớ fallback
    final memIdx = _inMemoryCart.indexWhere((c) => c.productId == productId);
    if (memIdx >= 0) {
      _inMemoryCart[memIdx].quantity += quantity;
    } else {
      _inMemoryCart.add(CartItem(
        id: productId,
        productId: productId,
        name: name,
        price: price,
        imageUrl: imageUrl,
        quantity: quantity,
      ));
    }

    // 2. Lưu vào SQLite
    try {
      final db = await database;
      if (db != null) {
        await _ensureTables(db);
        final existing = await db.rawQuery(
          'SELECT * FROM temp_cart WHERE productId = ? OR product_id = ?',
          [productId, productId],
        );
        if (existing.isNotEmpty) {
          final currentQty = (existing.first['quantity'] as int?) ?? 1;
          await db.rawUpdate(
            'UPDATE temp_cart SET quantity = ? WHERE productId = ? OR product_id = ?',
            [currentQty + quantity, productId, productId],
          );
        } else {
          await db.rawInsert(
            'INSERT INTO temp_cart(productId, product_id, name, product_name, price, unit_price, imageUrl, product_image, quantity) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [productId, productId, name, name, price, price, imageUrl, imageUrl, quantity],
          );
        }
      }
    } catch (e) {
      debugPrint('Lỗi ghi giỏ hàng SQLite: $e');
    }
  }

  Future<void> updateTempCartQuantity(int productId, int quantity) async {
    // 1. Cập nhật fallback
    final memIdx = _inMemoryCart.indexWhere((c) => c.productId == productId);
    if (memIdx >= 0) {
      if (quantity <= 0) {
        _inMemoryCart.removeAt(memIdx);
      } else {
        _inMemoryCart[memIdx].quantity = quantity;
      }
    }

    // 2. Cập nhật SQLite
    try {
      final db = await database;
      if (db != null) {
        if (quantity <= 0) {
          await db.rawDelete('DELETE FROM temp_cart WHERE productId = ? OR product_id = ?', [productId, productId]);
        } else {
          await db.rawUpdate(
            'UPDATE temp_cart SET quantity = ? WHERE productId = ? OR product_id = ?',
            [quantity, productId, productId],
          );
        }
      }
    } catch (e) {
      debugPrint('Lỗi cập nhật số lượng SQLite: $e');
    }
  }

  Future<void> removeTempCartItem(int productId) async {
    _inMemoryCart.removeWhere((c) => c.productId == productId);
    try {
      final db = await database;
      if (db != null) {
        await db.rawDelete('DELETE FROM temp_cart WHERE productId = ? OR product_id = ?', [productId, productId]);
      }
    } catch (e) {
      debugPrint('Lỗi xóa mục giỏ hàng SQLite: $e');
    }
  }

  Future<void> clearTempCart() async {
    _inMemoryCart.clear();
    try {
      final db = await database;
      if (db != null) {
        await db.delete('temp_cart');
      }
    } catch (e) {
      debugPrint('Lỗi dọn giỏ hàng SQLite: $e');
    }
  }
}
