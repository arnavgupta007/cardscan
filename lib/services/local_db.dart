import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/business_card.dart';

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
  });
  final int id;
  final String cardId;
  final String type;
  final String email;
  final BusinessCard? card;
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
      version: 5,
      onCreate: (db, version) async {
        await db.execute(
          '''CREATE TABLE cards (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL UNIQUE, name TEXT NOT NULL, designation TEXT NOT NULL, company TEXT NOT NULL, phone TEXT NOT NULL, email TEXT NOT NULL, website TEXT NOT NULL, address TEXT NOT NULL, notes TEXT NOT NULL, scannedAt TEXT NOT NULL, syncStatus TEXT NOT NULL DEFAULT 'local only', syncEmail TEXT, everSynced INTEGER NOT NULL DEFAULT 0)''',
        );
        await _createQueue(db);
        await _createPhotos(db);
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
      },
    );
  }

  static Future<void> _createQueue(DatabaseExecutor db) => db.execute(
    '''CREATE TABLE pending_operations (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL, type TEXT NOT NULL CHECK(type IN ('update','delete')), email TEXT NOT NULL, payload TEXT, createdAt TEXT NOT NULL)''',
  );

  static Future<void> _createPhotos(DatabaseExecutor db) => db.execute(
    '''CREATE TABLE card_photos (id INTEGER PRIMARY KEY AUTOINCREMENT, cardId TEXT NOT NULL, side TEXT NOT NULL, path TEXT NOT NULL, UNIQUE(cardId, side))''',
  );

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
        columns: ['everSynced', 'syncEmail'],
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
        await txn.insert('pending_operations', {
          'cardId': card.cardId,
          'type': 'update',
          'email': email,
          'payload': jsonEncode(card.toJson()),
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
          card: r['payload'] == null
              ? null
              : BusinessCard.fromJson(
                  jsonDecode(r['payload'] as String) as Map<String, dynamic>,
                ),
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
    });
    for (final row in photos) {
      try {
        final file = File(row['path'] as String);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }
}
