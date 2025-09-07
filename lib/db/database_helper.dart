import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB("transactions.db");
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onOpen: (db) async {
        await _ensureCategoriesTable(db);
        await _ensureNotesColumn(db);
        await _ensureStatusColumn(db);
        await _ensureIsDeletableColumn(db);
        await _ensureCategoriesUniqueIndex(db);
      },
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
    CREATE TABLE transactions(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      date INTEGER NOT NULL,
      amount REAL NOT NULL,
      isIncome INTEGER NOT NULL,
      category TEXT,
      subcategory TEXT,
      notes TEXT,
      isDone INTEGER DEFAULT 0
    )
    ''');

    await db.execute('''
    CREATE TABLE categories(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      type TEXT NOT NULL,
      subcategories TEXT,
      isDeletable INTEGER DEFAULT 1
    )
    ''');

    // Add unique index for (name, type)
    await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_name_type ON categories(name, type)');

    await _insertDefaultCategories(db);
  }

  Future<void> _ensureNotesColumn(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(transactions)');
    final hasNotes = info.any((c) => (c['name'] as String?) == 'notes');
    if (!hasNotes) {
      await db.execute('ALTER TABLE transactions ADD COLUMN notes TEXT');
    }
  }

  Future<void> _ensureStatusColumn(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(transactions)');
    final hasStatus = info.any((c) => (c['name'] as String?) == 'isDone');
    if (!hasStatus) {
      await db.execute('ALTER TABLE transactions ADD COLUMN isDone INTEGER DEFAULT 0');
    }
  }

  Future<void> _ensureIsDeletableColumn(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(categories)');
    final hasIsDeletable = info.any((c) => (c['name'] as String?) == 'isDeletable');
    if (!hasIsDeletable) {
      await db.execute('ALTER TABLE categories ADD COLUMN isDeletable INTEGER DEFAULT 1');
      // Update existing "Other" categories to be non-deletable
      await db.update('categories', {'isDeletable': 0}, where: 'name = ?', whereArgs: ['Other']);
    }
  }

  Future<void> _insertDefaultCategories(Database db) async {
    final defaultCategories = [
      {'name': 'Other', 'type': 'income', 'subcategories': [], 'isDeletable': false},
      {'name': 'Salary', 'type': 'income', 'subcategories': []},
      {'name': 'Overtime', 'type': 'income', 'subcategories': []},
      {'name': 'Investment', 'type': 'income', 'subcategories': []},
      {'name': 'Other', 'type': 'expense', 'subcategories': [], 'isDeletable': false},
      {'name': 'Food', 'type': 'expense', 'subcategories': ['Groceries', 'Dining']},
      {'name': 'Transport', 'type': 'expense', 'subcategories': ['Taxi', 'Fuel']},
      {'name': 'Field', 'type': 'expense', 'subcategories': ['A', 'B', 'C']},
    ];

    for (final cat in defaultCategories) {
      try {
        await db.insert('categories', {
          'name': cat['name'],
          'type': cat['type'],
          'subcategories': jsonEncode(cat['subcategories']),
          'isDeletable': (cat['isDeletable'] as bool?) == false ? 0 : 1,
        });
      } catch (_) {
        // Ignore duplicates on fresh install
      }
    }
  }

  Future<void> _ensureCategoriesTable(Database db) async {
    final result = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='categories'");
    final exists = result.isNotEmpty;
    if (!exists) {
      await db.execute('''
      CREATE TABLE categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        subcategories TEXT,
        isDeletable INTEGER DEFAULT 1
      )
      ''');
    }
  }

  Future<void> _ensureCategoriesUniqueIndex(Database db) async {
    // create unique index on (name,type) if not exists to preserve uniqueness
    await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_name_type ON categories(name, type)');
  }

  Future<List<Map<String, dynamic>>> getCategories(String type) async {
    final db = await database;
    final rows = await db.query('categories', where: 'type = ?', whereArgs: [type], orderBy: 'name ASC');
    return rows.map((r) {
      final subsRaw = r['subcategories'] as String?;
      List<String> subs = [];
      if (subsRaw != null && subsRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(subsRaw);
          if (decoded is List) subs = decoded.cast<String>();
        } catch (_) {}
      }
      return {
        'id': r['id'],
        'name': r['name'],
        'type': r['type'],
        'subcategories': subs,
        'isDeletable': (r['isDeletable'] as int?) == 1,
      };
    }).toList();
  }

  Future<int> insertCategory(String name, String type, List<String>? subcategories) async {
    final db = await database;
    // if category exists return its id, otherwise insert
    final existing = await db.query('categories', where: 'name = ? AND type = ?', whereArgs: [name, type], limit: 1);
    if (existing.isNotEmpty) {
      return existing.first['id'] as int;
    }
    return await db.insert('categories', {
      'name': name,
      'type': type,
      'subcategories': jsonEncode(subcategories ?? []),
    });
  }
  
  Future<int> updateCategory(int id, String name, List<String>? subcategories) async {
    final db = await database;
    return await db.update(
      'categories',
      {
        'name': name,
        'subcategories': jsonEncode(subcategories ?? []),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteCategory(int id) async {
    final db = await database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // Export/import/CSV/transaction methods...
  Future<Map<String, dynamic>> exportData() async {
    final db = await database;
    final txns = await db.query('transactions');
    final cats = await db.query('categories');
    return {
      'transactions': txns,
      'categories': cats,
    };
  }

  Future<bool> importData(Map<String, dynamic> data) async {
    final db = await database;
    final batch = db.batch();
    if (data['categories'] is List) {
      await db.delete('categories');
      for (final c in data['categories']) {
        batch.insert('categories', c);
      }
    }
    if (data['transactions'] is List) {
      await db.delete('transactions');
      for (final t in data['transactions']) {
        batch.insert('transactions', t);
      }
    }
    await batch.commit(noResult: true);
    return true;
  }

  // placeholder transaction CRUD (implement as needed)
  Future<int> insertTransaction(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('transactions', row);
  }
  static Future<int> insertTransactionStatic(Map<String, dynamic> row) async {
    return await DatabaseHelper.instance.insertTransaction(row);
  }
  Future<int> updateTransaction(int id, Map<String, dynamic> row) async {
    final db = await database;
    return await db.update('transactions', row, where: 'id = ?', whereArgs: [id]);
  }
  static Future<int> updateTransactionStatic(int id, Map<String, dynamic> row) async {
    return await DatabaseHelper.instance.updateTransaction(id, row);
  }
  Future<int> deleteTransaction(int id) async {
    final db = await database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }
  static Future<int> deleteTransactionStatic(int id) async {
    return await DatabaseHelper.instance.deleteTransaction(id);
  }

  Future<List<Map<String, dynamic>>> fetchTransactions() async {
    final db = await database;
    return await db.query('transactions', orderBy: "date DESC");
  }

  // Add compatibility method expected by TransactionProvider
  static Future<List<Map<String, dynamic>>> getAllTransactions() async {
    final db = await DatabaseHelper.instance.database;
    return await db.query('transactions', orderBy: "date DESC");
  }
}
