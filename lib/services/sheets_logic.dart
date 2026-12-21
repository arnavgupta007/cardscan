import 'package:intl/intl.dart';

import '../models/business_card.dart';

const List<String> businessCardSheetHeaders = <String>[
  'Name',
  'Designation',
  'Company',
  'Phone',
  'Email',
  'Website',
  'Address',
  'Notes',
  'Scanned At',
  'Card ID',
];

class SheetDuplicate {
  const SheetDuplicate({
    required this.rowNumber,
    required this.emailMatched,
    required this.phoneMatched,
  });

  /// 1-based sheet row number, including the header row.
  final int rowNumber;
  final bool emailMatched;
  final bool phoneMatched;
}

/// Pure sheet row and duplicate matching logic, independent of Google APIs.
abstract final class SheetsLogic {
  static List<String> buildRow(BusinessCard card) => <String>[
    _protect(card.name),
    _protect(card.designation),
    _protect(card.company),
    _protect(card.phone, forceText: true),
    _protect(card.email),
    _protect(card.website),
    _protect(card.address),
    _protect(card.notes),
    DateFormat('yyyy-MM-dd HH:mm:ss').format(card.scannedAt.toLocal()),
    card.cardId,
  ];

  static String _protect(String value, {bool forceText = false}) {
    if (value.isEmpty) return value;
    if (value.startsWith("'")) return value;
    final formulaLike = RegExp(r'^\s*[=+\-@]').hasMatch(value);
    return forceText || formulaLike ? "'$value" : value;
  }

  static SheetDuplicate? findDuplicate(
    List<List<Object?>> rows,
    BusinessCard card,
  ) {
    final targetEmail = card.email.trim().toLowerCase();
    final targetPhone = phoneDigits(card.phone);
    if (targetEmail.isEmpty && (targetPhone == null || targetPhone.isEmpty)) {
      return null;
    }

    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      final existingPhone = row.length > 3
          ? phoneDigits('${row[3] ?? ''}')
          : null;
      final existingEmail = row.length > 4
          ? '${row[4] ?? ''}'.trim().toLowerCase()
          : '';
      final emailMatched =
          targetEmail.isNotEmpty && targetEmail == existingEmail;
      final phoneMatched =
          targetPhone != null &&
          targetPhone.isNotEmpty &&
          targetPhone == existingPhone;
      if (emailMatched || phoneMatched) {
        return SheetDuplicate(
          rowNumber: index + 2,
          emailMatched: emailMatched,
          phoneMatched: phoneMatched,
        );
      }
    }
    return null;
  }

  static String? phoneDigits(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.isEmpty ? null : digits;
  }

  static int? rowIndexForCardId(List<List<Object?>> rows, String cardId) {
    for (var index = 0; index < rows.length; index++) {
      if (rows[index].length > 9 && '${rows[index][9] ?? ''}' == cardId)
        return index;
    }
    return null;
  }
}
