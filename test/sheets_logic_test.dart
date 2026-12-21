import 'package:card_scan/models/business_card.dart';
import 'package:card_scan/services/sheets_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SheetsLogic', () {
    final card = BusinessCard(
      name: '=IMPORTXML("bad")',
      designation: 'Director',
      company: '+Acme',
      phone: '+0123-456-789',
      email: 'ME@example.com',
      website: '@site.test',
      address: '-1 Example Road',
      notes: 'safe note',
      scannedAt: DateTime(2026, 12, 20, 11, 5, 9),
    );

    test('builds all ten cells in header order with readable date and ID', () {
      final row = SheetsLogic.buildRow(card);
      expect(row, hasLength(10));
      expect(businessCardSheetHeaders, hasLength(10));
      expect(row[8], '2026-12-20 11:05:09');
      expect(row[9], card.cardId);
      expect(row[1], 'Director');
    });

    test('protects formula-like OCR and always writes phone as text', () {
      final row = SheetsLogic.buildRow(card);
      expect(row[0], "'=IMPORTXML(\"bad\")");
      expect(row[2], "'+Acme");
      expect(row[3], "'+0123-456-789");
      expect(row[5], "'@site.test");
      expect(row[6], "'-1 Example Road");
    });

    test('detects duplicate email without case sensitivity', () {
      final match = SheetsLogic.findDuplicate(<List<Object?>>[
        <Object?>['Other', '', '', '5550001111', 'me@EXAMPLE.com'],
      ], card);
      expect(match?.rowNumber, 2);
      expect(match?.emailMatched, isTrue);
      expect(match?.phoneMatched, isFalse);
    });

    test('detects duplicate phone by digits only', () {
      final match = SheetsLogic.findDuplicate(<List<Object?>>[
        <Object?>['Other', '', '', '0123-456-789', 'other@example.com'],
      ], card);
      expect(match?.rowNumber, 2);
      expect(match?.phoneMatched, isTrue);
    });

    test('does not match empty email and phone values', () {
      final blankCard = BusinessCard(scannedAt: DateTime(2026));
      expect(
        SheetsLogic.findDuplicate(<List<Object?>>[
          <Object?>['', '', '', '', ''],
        ], blankCard),
        isNull,
      );
    });
  });
}
