import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/business_card.dart';
import '../models/card_category.dart';

class SavedCard {
  const SavedCard({
    required this.id,
    required this.card,
    required this.syncStatus,
    required this.syncEmail,
    this.everSynced = false,
  });
  final int id;
  final BusinessCard card;
  final String syncStatus;
  final String? syncEmail;
  final bool everSynced;
}

class PendingCardOperation {
  const PendingCardOperation({
    required this.id,
    required this.cardId,
    required this.type,
    required this.email,
    this.card,
    this.sourceCategoryId,
    this.payload,
  });
  final int id;
  final String cardId;
  final String type;
  final String email;
  final BusinessCard? card;
  final String? sourceCategoryId;
  final Map<String, dynamic>? payload;
}

abstract final class CardSyncStatus {
  static const pending = 'pending';
  static const synced = 'synced';
  static const localOnly = 'local only';
}

abstract final class CardMigrationLogic {
  static Map<int, String> fillMissingCardIds(
    Iterable<Map<String, Object?>> rows,
  ) {
    final ids = <int, String>{};
    for (final row in rows) {
      final existing = row['cardId'] as String?;
      ids[row['id'] as int] = existing == null || existing.isEmpty
          ? const Uuid().v4()
          : existing;
    }
    return ids;
  }
}

abstract final class PendingOperationLogic {
  static List<PendingCardOperation> inQueueOrder(
    Iterable<PendingCardOperation> operations,
  ) => operations.toList()..sort((a, b) => a.id.compareTo(b.id));
}

/// Local storage plus a durable, ordered queue for remote edits and deletes.
class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();
  Future<Database>? _database;
  Future<Database> get database => _database ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final directory = await getApplicationDocumentsDirectory();
    return openDatabase(
      path.join(directory.path, 'cardscan.db'),
      version: 8,
      onCreate: (db, version) async {
        await db.execute(
          '''CREATE TABLE cards (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL UNIQUE, categoryId TEXT NOT NULL DEFAULT '${CardCategory.generalId}', name TEXT NOT NULL, designation TEXT NOT NULL, company TEXT NOT NULL, phone TEXT NOT NULL, email TEXT NOT NULL, website TEXT NOT NULL, address TEXT NOT NULL, notes TEXT NOT NULL, scannedAt TEXT NOT NULL, syncStatus TEXT NOT NULL DEFAULT 'local only', syncEmail TEXT, everSynced INTEGER NOT NULL DEFAULT 0)''',
        );
        await _createQueue(db);
        await _createPhotos(db);
        await _createCategoryTables(db);
        await _seedCategories(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE cards ADD COLUMN syncStatus TEXT NOT NULL DEFAULT 'local only'",
          );
          await db.execute('ALTER TABLE cards ADD COLUMN syncEmail TEXT');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE cards ADD COLUMN cardId TEXT');
          await db.execute(
            'ALTER TABLE cards ADD COLUMN everSynced INTEGER NOT NULL DEFAULT 0',
          );
          final rows = await db.query(
            'cards',
            columns: ['id', 'cardId', 'syncStatus'],
          );
          final ids = CardMigrationLogic.fillMissingCardIds(rows);
          for (final row in rows) {
            final id = row['id'] as int;
            final synced = row['syncStatus'] == CardSyncStatus.synced ? 1 : 0;
            await db.update(
              'cards',
              {'cardId': ids[id], 'everSynced': synced},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
          await db.execute(
            'CREATE UNIQUE INDEX cards_cardId_idx ON cards(cardId)',
          );
        }
        if (oldVersion < 4) await _createQueue(db);
        if (oldVersion < 5) await _createPhotos(db);
        if (oldVersion < 6) {
          await db.execute(
            "ALTER TABLE cards ADD COLUMN categoryId TEXT NOT NULL DEFAULT '${CardCategory.generalId}'",
          );
          await _createCategoryTables(db);
          await _seedCategories(db);
        }
        if (oldVersion < 7) {
          await db.execute('ALTER TABLE pending_operations RENAME TO pending_operations_v6');
          await db.execute('''CREATE TABLE pending_operations (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL, type TEXT NOT NULL CHECK(type IN ('update','delete','move','rename')), email TEXT NOT NULL, payload TEXT, createdAt TEXT NOT NULL)''');
          await db.execute('''INSERT INTO pending_operations (id, cardId, type, email, payload, createdAt)
            SELECT id, cardId, type, email, payload, createdAt FROM pending_operations_v6''');
          await db.execute('DROP TABLE pending_operations_v6');
        }
        if (oldVersion < 8) {
          await db.execute('ALTER TABLE pending_operations RENAME TO pending_operations_v7');
          await db.execute('''CREATE TABLE pending_operations (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL, type TEXT NOT NULL CHECK(type IN ('update','delete','move','rename','deleteSheet')), email TEXT NOT NULL, payload TEXT, createdAt TEXT NOT NULL)''');
          await db.execute('''INSERT INTO pending_operations (id, cardId, type, email, payload, createdAt)
            SELECT id, cardId, type, email, payload, createdAt FROM pending_operations_v7''');
          await db.execute('DROP TABLE pending_operations_v7');
        }
      },
    );
  }

  static Future<void> _createQueue(DatabaseExecutor db) => db.execute(
    '''CREATE TABLE pending_operations (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL, type TEXT NOT NULL CHECK(type IN ('update','delete','move','rename','deleteSheet')), email TEXT NOT NULL, payload TEXT, createdAt TEXT NOT NULL)''',
  );

  static Future<void> _createPhotos(DatabaseExecutor db) => db.execute(
    '''CREATE TABLE card_photos (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL, side TEXT NOT NULL, path TEXT NOT NULL, UNIQUE(cardId, side))''',
  );

  static Future<void> _createCategoryTables(DatabaseExecutor db) async {
    await db.execute('''CREATE TABLE categories (
      id TEXT PRIMARY KEY, name TEXT NOT NULL COLLATE NOCASE UNIQUE,
      colorValue INTEGER NOT NULL, sortOrder INTEGER NOT NULL,
      createdAt TEXT NOT NULL, isDefault INTEGER NOT NULL DEFAULT 0)''');
    await db.execute('''CREATE TABLE category_sheets (
      email TEXT NOT NULL, categoryId TEXT NOT NULL, spreadsheetId TEXT NOT NULL,
      PRIMARY KEY(email, categoryId))''');
  }

  static Future<void> _seedCategories(DatabaseExecutor db) async {
    final now = DateTime.now().toIso8601String();
    const seeds = <(String, String, int, int, bool)>[
      (CardCategory.generalId, 'General', 0xff0b765f, 0, true),
      ('00000000-0000-4000-8000-000000000002', 'Defence', 0xff3157a4, 1, false),
      ('00000000-0000-4000-8000-000000000003', 'Private Business', 0xffa45b20, 2, false),
      ('00000000-0000-4000-8000-000000000004', 'Education & Government', 0xff7556a8, 3, false),
    ];
    for (final seed in seeds) {
      await db.insert('categories', {
        'id': seed.$1,
        'name': seed.$2,
        'colorValue': seed.$3,
        'sortOrder': seed.$4,
        'createdAt': now,
        'isDefault': seed.$5 ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<List<CardCategory>> getCategories() async =>
      (await (await database).query('categories', orderBy: 'sortOrder, name'))
          .map((row) => CardCategory.fromJson(row))
          .toList();

  Future<int> categoryCount(String categoryId) async =>
      Sqflite.firstIntValue(await (await database).rawQuery(
        'SELECT COUNT(*) FROM cards WHERE categoryId = ?', [categoryId],
      )) ?? 0;

  Future<void> saveCategory(CardCategory category) async {
    await (await database).insert('categories', category.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateCategory(CardCategory category) async {
    await (await database).update('categories', category.toJson(),
        where: 'id = ?', whereArgs: [category.id]);
  }

  Future<void> renameCategory(CardCategory category, String name, int colorValue) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('categories', {'name': name.trim(), 'colorValue': colorValue}, where: 'id = ?', whereArgs: [category.id]);
      final links = await txn.query('category_sheets', columns: ['email'], where: 'categoryId = ?', whereArgs: [category.id]);
      for (final link in links) {
        await txn.insert('pending_operations', {
          'cardId': 'category:${category.id}', 'type': 'rename',
          'email': link['email'], 'payload': jsonEncode({'categoryId': category.id, 'name': name.trim()}),
          'createdAt': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  Future<void> moveCardsToCategory(String fromId, String toId) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('cards', where: 'categoryId = ?', whereArgs: [fromId]);
      for (final row in rows) {
        final saved = _saved(row);
        final moved = saved.card.copyWith(categoryId: toId);
        await txn.update('cards', {...moved.toJson(), 'syncStatus': saved.everSynced ? CardSyncStatus.pending : saved.syncStatus}, where: 'id = ?', whereArgs: [saved.id]);
        if (saved.everSynced && saved.syncEmail != null) {
          await txn.insert('pending_operations', {
            'cardId': moved.cardId, 'type': 'move', 'email': saved.syncEmail,
            'payload': jsonEncode({...moved.toJson(), 'sourceCategoryId': fromId}),
            'createdAt': DateTime.now().toIso8601String(),
          });
        }
      }
    });
  }

  Future<void> reorderCategories(List<CardCategory> categories) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var i = 0; i < categories.length; i++) {
        await txn.update('categories', {'sortOrder': i},
            where: 'id = ?', whereArgs: [categories[i].id]);
      }
    });
  }

  Future<void> deleteCategory(String id) async {
    if (id == CardCategory.generalId) throw StateError('General cannot be deleted.');
    final db = await database;
    await db.transaction((txn) async {
      final references = await txn.query('cards', columns: ['id'], where: 'categoryId = ?', whereArgs: [id], limit: 1);
      if (references.isNotEmpty) throw StateError('Move cards before deleting this category.');
      final sheets = await txn.query('category_sheets', where: 'categoryId = ?', whereArgs: [id]);
      for (final sheet in sheets) {
        await txn.insert('pending_operations', {
          'cardId': 'sheet:$id',
          'type': 'deleteSheet',
          'email': sheet['email'],
          'payload': jsonEncode({'spreadsheetId': sheet['spreadsheetId']}),
          'createdAt': DateTime.now().toIso8601String(),
        });
      }
      await txn.delete('category_sheets', where: 'categoryId = ?', whereArgs: [id]);
      await txn.delete('categories', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<String?> readCategorySheet(String email, String categoryId) async {
    final rows = await (await database).query('category_sheets', columns: ['spreadsheetId'],
      where: 'email = ? AND categoryId = ?', whereArgs: [email.trim().toLowerCase(), categoryId], limit: 1);
    return rows.isEmpty ? null : rows.first['spreadsheetId'] as String;
  }

  Future<void> writeCategorySheet(String email, String categoryId, String spreadsheetId) async {
    await (await database).insert('category_sheets', {
      'email': email.trim().toLowerCase(), 'categoryId': categoryId, 'spreadsheetId': spreadsheetId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeCategorySheet(String email, String categoryId) async {
    await (await database).delete('category_sheets', where: 'email = ? AND categoryId = ?',
      whereArgs: [email.trim().toLowerCase(), categoryId]);
  }

  /// Picker images are temporary. Keep saved card photos in app-private
  /// Documents/card_photos until the user deletes photos or the card.
  Future<void> saveCardPhotos(String cardId, List<String> sourcePaths) async {
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory(path.join(root.path, 'card_photos'));
    await folder.create(recursive: true);
    final db = await database;
    for (var i = 0; i < sourcePaths.length && i < 2; i++) {
      final source = File(sourcePaths[i]);
      if (!await source.exists()) continue;
      final side = i == 0 ? 'front' : 'back';
      final target = File(path.join(folder.path, '${cardId}_$side.jpg'));
      await source.copy(target.path);
      await db.insert('card_photos', {
        'cardId': cardId,
        'side': side,
        'path': target.path,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<int> deleteStoredPhotos() async {
    final db = await database;
    final rows = await db.query('card_photos', columns: ['path']);
    await db.delete('card_photos');
    var removed = 0;
    for (final row in rows) {
      try {
        final file = File(row['path'] as String);
        if (await file.exists()) {
          await file.delete();
          removed++;
        }
      } catch (_) {}
    }
    return removed;
  }

  Future<int> insert(
    BusinessCard card, {
    String syncStatus = CardSyncStatus.localOnly,
    String? syncEmail,
  }) async {
    final db = await database;
    return db.insert('cards', {
      ...card.toJson(),
      'syncStatus': syncStatus,
      'syncEmail': syncEmail,
      'everSynced': 0,
    });
  }

  Future<List<SavedCard>> getAll() async {
    final db = await database;
    return (await db.query(
      'cards',
      orderBy: 'scannedAt DESC, id DESC',
    )).map(_saved).toList();
  }

  Future<SavedCard?> getById(int id) async {
    final rows = await (await database).query(
      'cards',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : _saved(rows.first);
  }

  SavedCard _saved(Map<String, Object?> row) => SavedCard(
    id: row['id'] as int,
    card: BusinessCard.fromJson(Map<String, dynamic>.from(row)),
    syncStatus: row['syncStatus'] as String? ?? CardSyncStatus.localOnly,
    syncEmail: row['syncEmail'] as String?,
    everSynced: (row['everSynced'] as int? ?? 0) == 1,
  );

  Future<int> update(int id, BusinessCard card, {String? syncEmail}) async {
    final db = await database;
    return db.transaction((txn) async {
      final oldRows = await txn.query(
        'cards',
        columns: ['everSynced', 'syncEmail', 'categoryId'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (oldRows.isEmpty) return 0;
      final row = oldRows.first;
      final synced = (row['everSynced'] as int? ?? 0) == 1;
      // A synced record belongs to the account that owns its existing sheet.
      // A newly pending local record may adopt the currently signed-in account.
      final email = synced
          ? row['syncEmail'] as String?
          : syncEmail ?? row['syncEmail'] as String?;
      final status = synced
          ? CardSyncStatus.pending
          : (email == null ? CardSyncStatus.localOnly : CardSyncStatus.pending);
      await txn.update(
        'cards',
        {
          ...card.toJson(),
          'syncStatus': status,
          'syncEmail': email,
          'everSynced': synced ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (synced && email != null) {
        await txn.delete(
          'pending_operations',
          where: "cardId = ? AND type = 'update'",
          whereArgs: [card.cardId],
        );
        final moved = row['categoryId'] != card.categoryId;
        await txn.insert('pending_operations', {
          'cardId': card.cardId,
          'type': moved ? 'move' : 'update',
          'email': email,
          'payload': jsonEncode(moved
              ? {...card.toJson(), 'sourceCategoryId': row['categoryId']}
              : card.toJson()),
          'createdAt': DateTime.now().toIso8601String(),
        });
      }
      return 1;
    });
  }

  Future<void> setSyncStatus(int id, String status, {String? syncEmail}) async {
    await (await database).update(
      'cards',
      {
        'syncStatus': status,
        'syncEmail': syncEmail,
        if (status == CardSyncStatus.synced) 'everSynced': 1,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<SavedCard>> getPendingForEmail(String email) async {
    final rows = await (await database).query(
      'cards',
      where: 'syncStatus = ? AND lower(syncEmail) = ?',
      whereArgs: [CardSyncStatus.pending, email.toLowerCase()],
      orderBy: 'scannedAt ASC, id ASC',
    );
    return rows.map(_saved).toList();
  }

  Future<List<PendingCardOperation>> getPendingOperations(String email) async {
    final rows = await (await database).query(
      'pending_operations',
      where: 'lower(email) = ?',
      whereArgs: [email.toLowerCase()],
      orderBy: 'id ASC',
    );
    return PendingOperationLogic.inQueueOrder(
      rows.map(
        (r) => PendingCardOperation(
          id: r['id'] as int,
          cardId: r['cardId'] as String,
          type: r['type'] as String,
          email: r['email'] as String,
          card: r['payload'] == null || r['type'] == 'rename'
              ? null
              : BusinessCard.fromJson(
                  jsonDecode(r['payload'] as String) as Map<String, dynamic>,
                ),
          sourceCategoryId: r['payload'] == null
              ? null
              : (jsonDecode(r['payload'] as String) as Map<String, dynamic>)['sourceCategoryId'] as String?,
          payload: r['payload'] == null
              ? null
              : jsonDecode(r['payload'] as String) as Map<String, dynamic>,
        ),
      ),
    );
  }

  Future<void> removePendingOperation(int id) async => (await database).delete(
    'pending_operations',
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Deletes locally and persists a remote delete in the same SQLite transaction.
  Future<bool> deleteSaved(SavedCard saved) async {
    final db = await database;
    final photos = await db.query(
      'card_photos',
      columns: ['path'],
      where: 'cardId = ?',
      whereArgs: [saved.card.cardId],
    );
    final queued = await db.transaction((txn) async {
      final currentRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [saved.id],
        limit: 1,
      );
      if (currentRows.isEmpty) return false;
      final current = _saved(currentRows.first);
      await txn.delete('cards', where: 'id = ?', whereArgs: [saved.id]);
      await txn.delete(
        'card_photos',
        where: 'cardId = ?',
        whereArgs: [current.card.cardId],
      );
      await txn.delete(
        'pending_operations',
        where: 'cardId = ? AND type = ?',
        whereArgs: [current.card.cardId, 'update'],
      );
      if (current.everSynced && current.syncEmail != null) {
        await txn.insert('pending_operations', {
          'cardId': current.card.cardId,
          'type': 'delete',
          'email': current.syncEmail,
          'payload': jsonEncode(current.card.toJson()),
          'createdAt': DateTime.now().toIso8601String(),
        });
        return true;
      }
      return false;
    });
    for (final row in photos) {
      try {
        final file = File(row['path'] as String);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    return queued;
  }

  Future<int> delete(int id) async =>
      (await database).delete('cards', where: 'id = ?', whereArgs: [id]);
  Future<void> deleteAllLocalData() async {
    final db = await database;
    final photos = await db.query('card_photos', columns: ['path']);
    await db.transaction((txn) async {
      await txn.delete('cards');
      await txn.delete('pending_operations');
      await txn.delete('card_photos');
      await txn.delete('category_sheets');
      await txn.delete('categories');
      await _seedCategories(txn);
    });
    for (final row in photos) {
      try {
        final file = File(row['path'] as String);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }
}
