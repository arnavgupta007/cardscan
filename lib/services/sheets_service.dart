import 'dart:async';
import 'dart:io';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis/sheets/v4.dart' as sheets;
import 'package:googleapis_auth/googleapis_auth.dart' as google_auth;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/business_card.dart';
import '../models/card_category.dart';
import 'auth_service.dart';
import 'local_db.dart';
import 'sheets_logic.dart';

abstract interface class SheetsGateway {
  Future<void> verifySpreadsheet(String spreadsheetId);
  Future<String> createSpreadsheet();
  Future<List<List<Object?>>> readContactRows(String spreadsheetId);
  Future<List<List<Object?>>> readRowsWithIds(String spreadsheetId);
  Future<int?> findCardRow(String spreadsheetId, String cardId);
  Future<void> deleteCardRow(String spreadsheetId, String cardId);
  Future<bool> updateCardRow(String spreadsheetId, BusinessCard card);
  Future<void> appendRow(String spreadsheetId, List<String> row);
  Future<void> updateRow(String spreadsheetId, int rowNumber, List<String> row);
  Future<void> writeCardIdCell(
    String spreadsheetId,
    int rowNumber,
    String cardId,
  );
  Future<void> hideCardIdColumn(String spreadsheetId);
  void close();
}

abstract interface class CategorySheetsGateway {
  Future<String> createSpreadsheetNamed(String title);
  Future<void> renameSpreadsheet(String spreadsheetId, String title);
  Future<void> deleteSpreadsheet(String spreadsheetId);
}

typedef SheetsGatewayFactory =
    Future<SheetsGateway> Function({bool forceReauthorize});

abstract interface class SheetIdStore {
  Future<String?> read(String email);
  Future<void> write(String email, String spreadsheetId);
  Future<void> remove(String email);
}

class PreferencesSheetIdStore implements SheetIdStore {
  PreferencesSheetIdStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  String _key(String email) =>
      'cardscan_spreadsheet_${email.trim().toLowerCase()}';

  @override
  Future<String?> read(String email) => _preferences.getString(_key(email));

  @override
  Future<void> write(String email, String spreadsheetId) async {
    await _preferences.setString(_key(email), spreadsheetId);
  }

  @override
  Future<void> remove(String email) async {
    await _preferences.remove(_key(email));
  }
}

/// Production bridge to the version-pinned Sheets v4 and Drive v3 clients.
class GoogleSheetsGateway implements SheetsGateway, CategorySheetsGateway {
  GoogleSheetsGateway(this._client)
    : _sheets = sheets.SheetsApi(_client),
      _drive = drive.DriveApi(_client);

  final google_auth.AuthClient _client;
  final sheets.SheetsApi _sheets;
  final drive.DriveApi _drive;

  @override
  Future<void> verifySpreadsheet(String spreadsheetId) async {
    final file =
        await _drive.files.get(
              spreadsheetId,
              $fields: 'id,name,trashed,mimeType',
            )
            as drive.File;
    if (file.trashed == true ||
        file.mimeType != 'application/vnd.google-apps.spreadsheet') {
      throw const SheetsSyncException(
        'The saved spreadsheet is no longer available.',
        statusCode: 404,
      );
    }
  }

  @override
  Future<String> createSpreadsheet() async {
    return createSpreadsheetNamed('CardScan - My Business Cards');
  }

  @override
  Future<String> createSpreadsheetNamed(String title) async {
    final created = await _sheets.spreadsheets.create(
      sheets.Spreadsheet(
        properties: sheets.SpreadsheetProperties(title: title),
        sheets: <sheets.Sheet>[
          sheets.Sheet(
            properties: sheets.SheetProperties(title: 'Cards', sheetId: 0),
          ),
        ],
      ),
    );
    final id = created.spreadsheetId;
    if (id == null || id.isEmpty) {
      throw const SheetsSyncException(
        'Google did not return a spreadsheet ID.',
      );
    }

    await _sheets.spreadsheets.values.update(
      sheets.ValueRange(values: <List<Object?>>[businessCardSheetHeaders]),
      id,
      'Cards!A1:J1',
      valueInputOption: 'RAW',
    );

    final requests = <sheets.Request>[
      sheets.Request(
        repeatCell: sheets.RepeatCellRequest(
          range: sheets.GridRange(
            sheetId: 0,
            startRowIndex: 0,
            endRowIndex: 1,
            startColumnIndex: 0,
            endColumnIndex: businessCardSheetHeaders.length,
          ),
          cell: sheets.CellData(
            userEnteredFormat: sheets.CellFormat(
              textFormat: sheets.TextFormat(bold: true),
            ),
          ),
          fields: 'userEnteredFormat.textFormat.bold',
        ),
      ),
      sheets.Request(
        updateSheetProperties: sheets.UpdateSheetPropertiesRequest(
          properties: sheets.SheetProperties(
            sheetId: 0,
            gridProperties: sheets.GridProperties(frozenRowCount: 1),
          ),
          fields: 'gridProperties.frozenRowCount',
        ),
      ),
      sheets.Request(
        repeatCell: sheets.RepeatCellRequest(
          range: sheets.GridRange(
            sheetId: 0,
            startColumnIndex: 3,
            endColumnIndex: 4,
          ),
          cell: sheets.CellData(
            userEnteredFormat: sheets.CellFormat(
              numberFormat: sheets.NumberFormat(type: 'TEXT'),
            ),
          ),
          fields: 'userEnteredFormat.numberFormat',
        ),
      ),
      for (final entry in <(int, int)>[
        (0, 180),
        (1, 150),
        (2, 180),
        (3, 140),
        (4, 220),
        (5, 200),
        (6, 300),
        (7, 300),
        (8, 170),
        (9, 54),
      ])
        sheets.Request(
          updateDimensionProperties: sheets.UpdateDimensionPropertiesRequest(
            range: sheets.DimensionRange(
              sheetId: 0,
              dimension: 'COLUMNS',
              startIndex: entry.$1,
              endIndex: entry.$1 + 1,
            ),
            properties: sheets.DimensionProperties(pixelSize: entry.$2),
            fields: 'pixelSize',
          ),
        ),
      sheets.Request(
        updateDimensionProperties: sheets.UpdateDimensionPropertiesRequest(
          range: sheets.DimensionRange(
            sheetId: 0,
            dimension: 'COLUMNS',
            startIndex: 9,
            endIndex: 10,
          ),
          properties: sheets.DimensionProperties(hiddenByUser: true),
          fields: 'hiddenByUser',
        ),
      ),
    ];
    await _sheets.spreadsheets.batchUpdate(
      sheets.BatchUpdateSpreadsheetRequest(requests: requests),
      id,
    );
    return id;
  }

  @override
  Future<void> renameSpreadsheet(String spreadsheetId, String title) async {
    await _drive.files.update(drive.File(name: title), spreadsheetId,
        $fields: 'id,name');
  }

  @override
  Future<void> deleteSpreadsheet(String spreadsheetId) async {
    await _drive.files.delete(spreadsheetId);
  }

  @override
  Future<List<List<Object?>>> readContactRows(String spreadsheetId) async {
    final result = await _sheets.spreadsheets.values.get(
      spreadsheetId,
      'Cards!A2:I',
    );
    return result.values ?? const <List<Object?>>[];
  }

  @override
  Future<List<List<Object?>>> readRowsWithIds(String spreadsheetId) async {
    final result = await _sheets.spreadsheets.values.get(
      spreadsheetId,
      'Cards!A1:J',
    );
    return result.values ?? const <List<Object?>>[];
  }

  Future<int> _sheetId(String spreadsheetId) async {
    final spreadsheet = await _sheets.spreadsheets.get(spreadsheetId);
    for (final sheet in spreadsheet.sheets ?? const <sheets.Sheet>[]) {
      if ((sheet.properties?.title ?? 'Cards') == 'Cards')
        return sheet.properties?.sheetId ?? 0;
    }
    throw const SheetsSyncException(
      'The Cards tab was not found in this spreadsheet.',
    );
  }

  @override
  Future<int?> findCardRow(String spreadsheetId, String cardId) async {
    final rows = await readRowsWithIds(spreadsheetId);
    final dataRows = rows.length <= 1 ? <List<Object?>>[] : rows.sublist(1);
    final index = SheetsLogic.rowIndexForCardId(dataRows, cardId);
    return index == null ? null : index + 2;
  }

  @override
  Future<void> deleteCardRow(String spreadsheetId, String cardId) async {
    final rowNumber = await findCardRow(spreadsheetId, cardId);
    if (rowNumber == null) return;
    final id = await _sheetId(spreadsheetId);
    await _sheets.spreadsheets.batchUpdate(
      sheets.BatchUpdateSpreadsheetRequest(
        requests: <sheets.Request>[
          sheets.Request(
            deleteDimension: sheets.DeleteDimensionRequest(
              range: sheets.DimensionRange(
                sheetId: id,
                dimension: 'ROWS',
                startIndex: rowNumber - 1,
                endIndex: rowNumber,
              ),
            ),
          ),
        ],
      ),
      spreadsheetId,
    );
  }

  @override
  Future<bool> updateCardRow(String spreadsheetId, BusinessCard card) async {
    final rowNumber = await findCardRow(spreadsheetId, card.cardId);
    if (rowNumber == null) return false;
    await _sheets.spreadsheets.values.update(
      sheets.ValueRange(values: <List<Object?>>[SheetsLogic.buildRow(card)]),
      spreadsheetId,
      'Cards!A$rowNumber:J$rowNumber',
      valueInputOption: 'USER_ENTERED',
    );
    return true;
  }

  @override
  Future<void> appendRow(String spreadsheetId, List<String> row) async {
    await _sheets.spreadsheets.values.append(
      sheets.ValueRange(values: <List<Object?>>[row]),
      spreadsheetId,
      'Cards!A:J',
      valueInputOption: 'USER_ENTERED',
    );
  }

  @override
  Future<void> updateRow(
    String spreadsheetId,
    int rowNumber,
    List<String> row,
  ) async {
    await _sheets.spreadsheets.values.update(
      sheets.ValueRange(values: <List<Object?>>[row]),
      spreadsheetId,
      'Cards!A$rowNumber:J$rowNumber',
      valueInputOption: 'USER_ENTERED',
    );
  }

  @override
  Future<void> writeCardIdCell(
    String spreadsheetId,
    int rowNumber,
    String cardId,
  ) async {
    await _sheets.spreadsheets.values.update(
      sheets.ValueRange(
        values: <List<Object?>>[
          [cardId],
        ],
      ),
      spreadsheetId,
      'Cards!J$rowNumber',
      valueInputOption: 'RAW',
    );
  }

  @override
  Future<void> hideCardIdColumn(String spreadsheetId) async {
    final id = await _sheetId(spreadsheetId);
    await _sheets.spreadsheets.batchUpdate(
      sheets.BatchUpdateSpreadsheetRequest(
        requests: <sheets.Request>[
          sheets.Request(
            updateDimensionProperties: sheets.UpdateDimensionPropertiesRequest(
              range: sheets.DimensionRange(
                sheetId: id,
                dimension: 'COLUMNS',
                startIndex: 9,
                endIndex: 10,
              ),
              properties: sheets.DimensionProperties(hiddenByUser: true),
              fields: 'hiddenByUser',
            ),
          ),
        ],
      ),
      spreadsheetId,
    );
  }

  @override
  void close() => _client.close();
}

class SheetsSyncException implements Exception {
  const SheetsSyncException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class SheetsService {
  SheetsService({SheetsGatewayFactory? gatewayFactory, SheetIdStore? idStore})
    : _gatewayFactory = gatewayFactory ?? _defaultGatewayFactory,
      _idStore = idStore ?? PreferencesSheetIdStore();

  final SheetsGatewayFactory _gatewayFactory;
  final SheetIdStore _idStore;
  final Map<String, String> _noticesByEmail = <String, String>{};

  String? takeNotice(String email) =>
      _noticesByEmail.remove(email.trim().toLowerCase());

  static Future<SheetsGateway> _defaultGatewayFactory({
    bool forceReauthorize = false,
  }) async {
    // A new authenticated client repeats the silent scope authorization check;
    // after a 401 this asks google_sign_in for a fresh token before one retry.
    final client = await AuthService.instance.authenticatedClient();
    return GoogleSheetsGateway(client);
  }

  Future<String> getOrCreateSpreadsheetId(String email, {String categoryId = CardCategory.generalId}) async {
    final db = LocalDb.instance;
    final category = (await db.getCategories()).where((item) => item.id == categoryId).firstOrNull;
    final categoryName = category?.name ?? 'General';
    var saved = await db.readCategorySheet(email, categoryId);
    // Preserve the Step 7/8/9 preference key as the General sheet mapping.
    if (saved == null && categoryId == CardCategory.generalId) {
      saved = await _idStore.read(email);
      if (saved != null) await db.writeCategorySheet(email, categoryId, saved);
    }
    if (saved != null && saved.isNotEmpty) {
      final savedId = saved;
      try {
        await _run<void>((gateway) => gateway.verifySpreadsheet(savedId));
        return savedId;
      } on SheetsSyncException catch (error) {
        if (error.statusCode != 403 && error.statusCode != 404) rethrow;
        await db.removeCategorySheet(email, categoryId);
        if (categoryId == CardCategory.generalId) await _idStore.remove(email);
        _noticesByEmail[email.trim().toLowerCase()] =
            'Your ${categoryName} Google Sheet was deleted or inaccessible. CardScan created a replacement. ';
      }
    }
    final title = categoryId == CardCategory.generalId && saved == null
        ? 'CardScan - My Business Cards' : 'CardScan - $categoryName';
    final id = await _run<String>((gateway) {
      if (gateway is CategorySheetsGateway) {
        return (gateway as CategorySheetsGateway).createSpreadsheetNamed(title);
      }
      return gateway.createSpreadsheet();
    });
    await db.writeCategorySheet(email, categoryId, id);
    if (categoryId == CardCategory.generalId) await _idStore.write(email, id);
    return id;
  }

  Future<void> _ensureCardIdColumn(String email, String spreadsheetId, String categoryId) async {
    // This migration only writes IDs for rows whose identity and scan time map
    // to a local card. Other manually maintained rows remain untouched.
    await _run<void>((gateway) async {
      final allRows = await gateway.readRowsWithIds(spreadsheetId);
      if (allRows.isEmpty) return;
      final header = allRows.first;
      final hasId =
          header.length > 9 && '${header[9] ?? ''}'.trim() == 'Card ID';
      if (!hasId) {
        await gateway.writeCardIdCell(spreadsheetId, 1, 'Card ID');
      }
      await gateway.hideCardIdColumn(spreadsheetId);
      final local = (await LocalDb.instance.getAll())
          .where((saved) => saved.card.categoryId == categoryId).toList();
      final rows = await gateway.readRowsWithIds(spreadsheetId);
      for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
        final row = rows[rowIndex];
        if (row.length > 9 && '${row[9] ?? ''}'.trim().isNotEmpty) continue;
        for (final saved in local) {
          if (_legacyRowMatches(row, saved.card)) {
            await gateway.writeCardIdCell(
              spreadsheetId,
              rowIndex + 1,
              saved.card.cardId,
            );
            break;
          }
        }
      }
    });
  }

  bool _legacyRowMatches(List<Object?> row, BusinessCard card) {
    String value(int i) => i < row.length ? '${row[i] ?? ''}'.trim() : '';
    final email = value(4).toLowerCase();
    final phone = SheetsLogic.phoneDigits(value(3));
    final emailMatch =
        card.email.trim().isNotEmpty &&
        card.email.trim().toLowerCase() == email;
    final phoneMatch =
        phone != null &&
        phone.isNotEmpty &&
        phone == SheetsLogic.phoneDigits(card.phone);
    if (!(emailMatch || phoneMatch)) return false;
    final date = DateTime.tryParse(value(8));
    if (date == null) return false;
    return date.difference(card.scannedAt).inSeconds.abs() <= 2;
  }

  Future<SheetDuplicate?> findDuplicate(String email, BusinessCard card) async {
    final id = await getOrCreateSpreadsheetId(email, categoryId: card.categoryId);
    final rows = await _run<List<List<Object?>>>(
      (gateway) => gateway.readContactRows(id),
    );
    return SheetsLogic.findDuplicate(rows, card);
  }

  Future<String> appendCard(String email, BusinessCard card) async {
    final id = await getOrCreateSpreadsheetId(email, categoryId: card.categoryId);
    await _ensureCardIdColumn(email, id, card.categoryId);
    final row = SheetsLogic.buildRow(card);
    await _run<void>((gateway) => gateway.appendRow(id, row));
    return id;
  }

  Future<String> updateExisting(
    String email,
    int rowNumber,
    BusinessCard card,
  ) async {
    final id = await getOrCreateSpreadsheetId(email, categoryId: card.categoryId);
    await _run<void>(
      (gateway) => gateway.updateRow(id, rowNumber, SheetsLogic.buildRow(card)),
    );
    return id;
  }

  Future<void> deleteByCardId(String email, String cardId, {String categoryId = CardCategory.generalId}) async {
    final id = await getOrCreateSpreadsheetId(email, categoryId: categoryId);
    await _ensureCardIdColumn(email, id, categoryId);
    await _run<void>((gateway) => gateway.deleteCardRow(id, cardId));
  }

  Future<void> updateByCardId(String email, BusinessCard card) async {
    final id = await getOrCreateSpreadsheetId(email, categoryId: card.categoryId);
    await _ensureCardIdColumn(email, id, card.categoryId);
    final found = await _run<bool>(
      (gateway) => gateway.updateCardRow(id, card),
    );
    if (!found)
      await _run<void>(
        (gateway) => gateway.appendRow(id, SheetsLogic.buildRow(card)),
      );
  }

  Future<String> spreadsheetUrl(String email, {String categoryId = CardCategory.generalId}) async {
    final id = await getOrCreateSpreadsheetId(email, categoryId: categoryId);
    return 'https://docs.google.com/spreadsheets/d/$id/edit';
  }

  Future<String?> existingSpreadsheetId(String email, {String categoryId = CardCategory.generalId}) async {
    final dbId = await LocalDb.instance.readCategorySheet(email, categoryId);
    if (dbId != null) return dbId;
    return categoryId == CardCategory.generalId ? _idStore.read(email) : null;
  }

  Future<void> renameCategorySheet(String email, String categoryId, String name) async {
    final id = await LocalDb.instance.readCategorySheet(email, categoryId);
    if (id == null) return;
    await _run<void>((gateway) {
      if (gateway is CategorySheetsGateway) {
        return (gateway as CategorySheetsGateway).renameSpreadsheet(id, 'CardScan - $name');
      }
      throw const SheetsSyncException('This Google Sheets connection cannot rename files.');
    });
  }

  Future<int> syncPending(String email, {LocalDb? database}) async {
    final db = database ?? LocalDb.instance;
    var synced = await syncPendingOperations(email, database: db);
    final pending = await db.getPendingForEmail(email);
    for (final saved in pending) {
      try {
        final duplicate = await findDuplicate(email, saved.card);
        if (duplicate == null) {
          await appendCard(email, saved.card);
        }
        await db.setSyncStatus(
          saved.id,
          CardSyncStatus.synced,
          syncEmail: email,
        );
        synced++;
      } on SheetsSyncException {
        // Keep this row pending and continue trying the rest when possible.
      }
    }
    return synced;
  }

  Future<int> syncPendingOperations(String email, {LocalDb? database}) async {
    final db = database ?? LocalDb.instance;
    final operations = await db.getPendingOperations(email);
    var completed = 0;
    // Process in SQLite insertion order. Stop on first failure so a later edit
    // cannot overtake a delete or earlier update for the same card.
    for (final operation in operations) {
      try {
        if (operation.type == 'delete') {
          await deleteByCardId(email, operation.cardId,
              categoryId: operation.card?.categoryId ?? CardCategory.generalId);
        } else if (operation.type == 'move' && operation.card != null) {
          // Destination first; updateByCardId is idempotent because it updates
          // an existing Card ID row on retry instead of appending a duplicate.
          await updateByCardId(email, operation.card!);
          final source = operation.sourceCategoryId;
          if (source != null) {
            await deleteByCardId(email, operation.cardId, categoryId: source);
          }
          final matches = (await db.getAll()).where((item) => item.card.cardId == operation.cardId);
          if (matches.isNotEmpty) await db.setSyncStatus(matches.first.id, CardSyncStatus.synced, syncEmail: email);
        } else if (operation.type == 'rename') {
          final raw = operation.payload;
          if (raw != null) {
            await renameCategorySheet(email, raw['categoryId'] as String, raw['name'] as String);
          }
        } else if (operation.type == 'deleteSheet') {
          final id = operation.payload?['spreadsheetId'] as String?;
          if (id != null && id.isNotEmpty) {
            await _run<void>((gateway) {
              if (gateway is CategorySheetsGateway) {
                return (gateway as CategorySheetsGateway).deleteSpreadsheet(id);
              }
              throw const SheetsSyncException('This Google Drive connection cannot delete files.');
            });
          }
        } else if (operation.card != null) {
          await updateByCardId(email, operation.card!);
          final matches = (await db.getAll()).where(
            (item) => item.card.cardId == operation.cardId,
          );
          if (matches.isNotEmpty)
            await db.setSyncStatus(
              matches.first.id,
              CardSyncStatus.synced,
              syncEmail: email,
            );
        }
        await db.removePendingOperation(operation.id);
        completed++;
      } on SheetsSyncException {
        break;
      }
    }
    return completed;
  }

  Future<T> _run<T>(Future<T> Function(SheetsGateway) action) async {
    for (var authAttempt = 0; authAttempt < 2; authAttempt++) {
      final gateway = await _gatewayFactory(forceReauthorize: authAttempt == 1);
      try {
        for (var rateAttempt = 0; rateAttempt < 2; rateAttempt++) {
          try {
            return await action(gateway);
          } catch (error) {
            final status = _statusOf(error);
            if (rateAttempt == 0 && _isRateLimit(error, status)) {
              await Future<void>.delayed(const Duration(milliseconds: 500));
              continue;
            }
            rethrow;
          }
        }
      } catch (error) {
        if (_statusOf(error) == 401 && authAttempt == 0) continue;
        throw _friendlyException(error);
      } finally {
        gateway.close();
      }
    }
    throw const SheetsSyncException(
      'Google authorization expired. Sign in again to retry the backup.',
      statusCode: 401,
    );
  }

  int? _statusOf(Object error) {
    if (error is SheetsSyncException) return error.statusCode;
    try {
      final dynamic apiError = error;
      final status = apiError.status;
      return status is int ? status : null;
    } catch (_) {
      return null;
    }
  }

  bool _isRateLimit(Object error, int? status) {
    final text = error.toString().toLowerCase();
    return status == 429 ||
        status == 503 ||
        text.contains('ratelimitexceeded') ||
        text.contains('userratelimitexceeded');
  }

  SheetsSyncException _friendlyException(Object error) {
    if (error is SheetsSyncException) return error;
    final status = _statusOf(error);
    final text = error.toString().toLowerCase();
    if (status == 401) {
      return const SheetsSyncException(
        'Google authorization expired. Sign in again to retry the backup.',
        statusCode: 401,
      );
    }
    if (status == 403) {
      return const SheetsSyncException(
        'Google Drive access was denied. Sign in again and allow CardScan to access its files.',
        statusCode: 403,
      );
    }
    if (status == 429 || status == 503 || text.contains('quota')) {
      return SheetsSyncException(
        'Google Sheets is busy or its rate limit was reached. The card is saved locally and will retry.',
        statusCode: status,
      );
    }
    if (error is SocketException ||
        error is TimeoutException ||
        text.contains('socketexception') ||
        text.contains('clientexception')) {
      return const SheetsSyncException(
        'No reliable internet connection. The card is saved locally and will sync when you reconnect.',
      );
    }
    if (status == 404) {
      return const SheetsSyncException(
        'The Google spreadsheet could not be found.',
        statusCode: 404,
      );
    }
    return const SheetsSyncException(
      'Google Sheets is unavailable. The card is saved locally and will retry.',
    );
  }
}
