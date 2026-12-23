import 'package:flutter_test/flutter_test.dart';
import 'package:card_scan/models/card_category.dart';
import 'package:card_scan/services/category_logic.dart';

void main() {
  final existing = [
    CardCategory(
      id: CardCategory.generalId,
      name: 'General',
      colorValue: 0xff0b765f,
      sortOrder: 0,
      createdAt: DateTime(2025),
      isDefault: true,
    ),
  ];

  test('category name trims and rejects empty, too long and file characters', () {
    expect(CategoryLogic.validateName(' Defence ', existing), isNull);
    expect(CategoryLogic.validateName('  ', existing), isNotNull);
    expect(CategoryLogic.validateName('a' * 41, existing), isNotNull);
    expect(CategoryLogic.validateName('A/B', existing), isNotNull);
  });

  test('category name uniqueness ignores case but allows editing itself', () {
    expect(CategoryLogic.validateName('general', existing), isNotNull);
    expect(CategoryLogic.validateName('general', existing, excludingId: CardCategory.generalId), isNull);
  });

  test('duplicate contact matches email case-insensitively or phone digits', () {
    expect(CategoryLogic.sameContact('A@EXAMPLE.COM', '', 'a@example.com', ''), isTrue);
    expect(CategoryLogic.sameContact('', '+1 555-123-4567', '', '15551234567'), isTrue);
    expect(CategoryLogic.sameContact('', '123', '', '123'), isFalse);
  });

  test('spreadsheet title is category scoped and strips file characters', () {
    expect(CategoryLogic.spreadsheetTitle('Defence'), 'CardScan - Defence');
    expect(CategoryLogic.spreadsheetTitle('A/B'), 'CardScan - A_B');
  });
}
