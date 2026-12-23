import 'package:flutter_test/flutter_test.dart';
import 'package:card_scan/models/business_card.dart';
import 'package:card_scan/models/card_category.dart';
import 'package:card_scan/services/local_db.dart';
import 'package:card_scan/services/sheets_logic.dart';

void main() {
  group('Step 8 sync logic', () {
    test('finds a sheet row by stable Card ID', () {
      final rows = <List<Object?>>[
        ['A', '', '', '', '', '', '', '', '', 'id-a'],
        ['B', '', '', '', '', '', '', '', '', 'target'],
      ];
      expect(SheetsLogic.rowIndexForCardId(rows, 'target'), 1);
    });

    test('missing Card ID row is a successful no-op', () {
      final rows = <List<Object?>>[
        ['A', '', '', '', '', '', '', '', '', 'id-a'],
      ];
      expect(SheetsLogic.rowIndexForCardId(rows, 'already-removed'), isNull);
    });

    test('pending operations preserve insertion order', () {
      final later = PendingCardOperation(
        id: 8,
        cardId: 'x',
        type: 'delete',
        email: 'a@b.com',
      );
      final earlier = PendingCardOperation(
        id: 3,
        cardId: 'y',
        type: 'update',
        email: 'a@b.com',
      );
      expect(
        PendingOperationLogic.inQueueOrder([later, earlier]).map((o) => o.id),
        [3, 8],
      );
    });

    test('migration fills missing card IDs and keeps existing IDs', () {
      final ids = CardMigrationLogic.fillMissingCardIds([
        {'id': 1, 'cardId': null},
        {'id': 2, 'cardId': 'already-stable'},
      ]);
      expect(ids[1], isNotEmpty);
      expect(ids[1], isNot('already-stable'));
      expect(ids[2], 'already-stable');
      expect(ids.values.toSet().length, 2);
    });

    test('pre-category card JSON migrates into General', () {
      final card = BusinessCard.fromJson({
        'cardId': 'old-id', 'name': 'Old card', 'designation': '', 'company': '',
        'phone': '', 'email': '', 'website': '', 'address': '', 'notes': '',
        'scannedAt': DateTime(2025).toIso8601String(),
      });
      expect(card.categoryId, CardCategory.generalId);
    });

    test('move operations remain ordered with other durable operations', () {
      final sourceDelete = PendingCardOperation(id: 4, cardId: 'c1', type: 'delete', email: 'a@b.com');
      final move = PendingCardOperation(id: 5, cardId: 'c2', type: 'move', email: 'a@b.com', sourceCategoryId: CardCategory.generalId);
      final rename = PendingCardOperation(id: 6, cardId: 'category', type: 'rename', email: 'a@b.com');
      expect(PendingOperationLogic.inQueueOrder([rename, move, sourceDelete]).map((item) => item.type), ['delete', 'move', 'rename']);
      expect(move.sourceCategoryId, CardCategory.generalId);
    });

    test('sheet row retains card ID in final column and phone text guard', () {
      final card = BusinessCard(
        cardId: 'stable',
        phone: '+0123456789',
        scannedAt: DateTime(2026),
      );
      final row = SheetsLogic.buildRow(card);
      expect(row[3], "'+0123456789");
      expect(row[9], 'stable');
    });
  });
}
