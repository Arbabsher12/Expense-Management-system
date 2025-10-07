import 'dart:convert';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/transaction_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  
  // Web-specific in-memory storage
  static List<Map<String, dynamic>> _webTransactions = [];
  static List<Map<String, dynamic>> _webCategories = [];

  DatabaseHelper._init() {
    if (kIsWeb) {
      _initializeWebData();
    }
  }

  void _initializeWebData() {
    // Initialize with some default categories if empty
    print('Web: Initializing web data...');
    if (_webCategories.isEmpty) {
      print('Web: Adding default categories...');
      final defaultCategories = [
        {'id': 1, 'name': 'Other', 'type': 'income', 'subcategories': '[]', 'isDeletable': 0},
        {'id': 2, 'name': 'Salary', 'type': 'income', 'subcategories': '[]', 'isDeletable': 1},
        {'id': 3, 'name': 'Investment', 'type': 'income', 'subcategories': '[]', 'isDeletable': 1},
        {'id': 4, 'name': 'Other', 'type': 'expense', 'subcategories': '[]', 'isDeletable': 0},
        {'id': 5, 'name': 'Food', 'type': 'expense', 'subcategories': '["Groceries", "Dining"]', 'isDeletable': 1},
        {'id': 6, 'name': 'Transport', 'type': 'expense', 'subcategories': '["Taxi", "Fuel"]', 'isDeletable': 1},
      ];
      _webCategories.addAll(defaultCategories);
      print('Web: Added ${_webCategories.length} default categories');
    } else {
      print('Web: Categories already initialized: ${_webCategories.length}');
    }
  }

  Future<Database> get database async {
    if (kIsWeb) {
      // For web, return a mock database
      throw UnsupportedError('Web platform uses in-memory storage');
    }
    if (_database != null) return _database!;
    try {
      _database = await _initDB("transactions.db");
      return _database!;
    } catch (error) {
      // Handle database initialization errors
      print('Database initialization error: $error');
      rethrow;
    }
  }

  Future<Database> _initDB(String filePath) async {
    String path;
    
    if (kIsWeb) {
      // For web, use in-memory database
      path = ':memory:';
    } else {
      // For mobile/desktop, use the standard path
      final dbPath = await getDatabasesPath();
      path = join(dbPath, filePath);
    }

    // Ensure database factory is properly initialized
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      try {
        if (databaseFactory == null) {
          sqfliteFfiInit();
          databaseFactory = databaseFactoryFfi;
        }
      } catch (error) {
        print('Database factory initialization error: $error');
        rethrow;
      }
    }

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
      {'name': 'Investment', 'type': 'income', 'subcategories': []},
      {'name': 'Other', 'type': 'expense', 'subcategories': [], 'isDeletable': false},
      {'name': 'Food', 'type': 'expense', 'subcategories': ['Groceries', 'Dining']},
      {'name': 'Transport', 'type': 'expense', 'subcategories': ['Taxi', 'Fuel']},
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
    if (kIsWeb) {
      // Web implementation using in-memory storage
      print('Web: Getting categories for type: $type');
      print('Web: Available categories: ${_webCategories.length}');
      return _webCategories
          .where((c) => c['type'] == type)
          .map((r) {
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
          })
          .toList();
    }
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
    if (kIsWeb) {
      // Web implementation using in-memory storage
      final existing = _webCategories.where((c) => c['name'] == name && c['type'] == type).toList();
      if (existing.isNotEmpty) {
        return existing.first['id'] as int;
      }
      final id = _webCategories.length + 1;
      _webCategories.add({
        'id': id,
        'name': name,
        'type': type,
        'subcategories': jsonEncode(subcategories ?? []),
        'isDeletable': 1,
      });
      return id;
    }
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
    if (kIsWeb) {
      // Web implementation using in-memory storage
      final index = _webCategories.indexWhere((c) => c['id'] == id);
      if (index != -1) {
        _webCategories[index]['name'] = name;
        _webCategories[index]['subcategories'] = jsonEncode(subcategories ?? []);
        return 1;
      }
      return 0;
    }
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
    if (kIsWeb) {
      // Web implementation using in-memory storage
      final index = _webCategories.indexWhere((c) => c['id'] == id);
      if (index != -1) {
        _webCategories.removeAt(index);
        return 1;
      }
      return 0;
    }
    final db = await database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // Export/import/CSV/transaction methods...
  Future<Map<String, dynamic>> exportData() async {
    if (kIsWeb) {
      // Web implementation using in-memory storage
      return {
        'transactions': List<Map<String, dynamic>>.from(_webTransactions),
        'categories': List<Map<String, dynamic>>.from(_webCategories),
      };
    }
    final db = await database;
    final txns = await db.query('transactions');
    final cats = await db.query('categories');
    return {
      'transactions': txns,
      'categories': cats,
    };
  }

  Future<bool> importData(Map<String, dynamic> data) async {
    if (kIsWeb) {
      // Web implementation using in-memory storage
      try {
        if (data['categories'] is List) {
          _webCategories.clear();
          for (final c in data['categories']) {
            _webCategories.add(Map<String, dynamic>.from(c));
          }
        }
        if (data['transactions'] is List) {
          _webTransactions.clear();
          for (final t in data['transactions']) {
            _webTransactions.add(Map<String, dynamic>.from(t));
          }
        }
        return true;
      } catch (e) {
        return false;
      }
    }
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
    if (kIsWeb) {
      // Web implementation using in-memory storage
      final id = _webTransactions.length + 1;
      row['id'] = id;
      _webTransactions.add(Map<String, dynamic>.from(row));
      return id;
    }
    final db = await database;
    return await db.insert('transactions', row);
  }
  static Future<int> insertTransactionStatic(Map<String, dynamic> row) async {
    return await DatabaseHelper.instance.insertTransaction(row);
  }
  Future<int> updateTransaction(int id, Map<String, dynamic> row) async {
    if (kIsWeb) {
      // Web implementation using in-memory storage
      final index = _webTransactions.indexWhere((t) => t['id'] == id);
      if (index != -1) {
        _webTransactions[index] = Map<String, dynamic>.from(row);
        _webTransactions[index]['id'] = id;
        return 1;
      }
      return 0;
    }
    final db = await database;
    return await db.update('transactions', row, where: 'id = ?', whereArgs: [id]);
  }
  static Future<int> updateTransactionStatic(int id, Map<String, dynamic> row) async {
    return await DatabaseHelper.instance.updateTransaction(id, row);
  }
  Future<int> deleteTransaction(int id) async {
    if (kIsWeb) {
      // Web implementation using in-memory storage
      final index = _webTransactions.indexWhere((t) => t['id'] == id);
      if (index != -1) {
        _webTransactions.removeAt(index);
        return 1;
      }
      return 0;
    }
    final db = await database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }
  static Future<int> deleteTransactionStatic(int id) async {
    return await DatabaseHelper.instance.deleteTransaction(id);
  }

  Future<List<Map<String, dynamic>>> fetchTransactions() async {
    if (kIsWeb) {
      // Web implementation using in-memory storage
      return List<Map<String, dynamic>>.from(_webTransactions);
    }
    final db = await database;
    return await db.query('transactions', orderBy: "date DESC");
  }

  // Add compatibility method expected by TransactionProvider
  static Future<List<Map<String, dynamic>>> getAllTransactions() async {
    if (kIsWeb) {
      // Web implementation using in-memory storage
      return List<Map<String, dynamic>>.from(_webTransactions);
    }
    final db = await DatabaseHelper.instance.database;
    return await db.query('transactions', orderBy: "date DESC");
  }
}
