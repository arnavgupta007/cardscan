import '../models/card_category.dart';

abstract final class CategoryLogic {
  static String? validateName(
    String input,
    Iterable<CardCategory> existing, {
    String? excludingId,
  }) {
    final name = input.trim();
    if (name.isEmpty) return 'Enter a category name.';
    if (name.length > 40) return 'Use 40 characters or fewer.';
    if (name.contains(RegExp(r'[\\/:*?"<>|]'))) {
      return 'Remove / \\ : * ? " < > or | from the name.';
    }
    if (existing.any((category) =>
        category.id != excludingId &&
        category.name.trim().toLowerCase() == name.toLowerCase())) {
      return 'A category with this name already exists.';
    }
    return null;
  }

  static String spreadsheetTitle(String name) {
    final safe = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return 'CardScan - $safe';
  }

  static bool sameContact(String emailA, String phoneA, String emailB, String phoneB) {
    final a = emailA.trim().toLowerCase();
    final b = emailB.trim().toLowerCase();
    if (a.isNotEmpty && b.isNotEmpty && a == b) return true;
    String digits(String value) => value.replaceAll(RegExp(r'\D'), '');
    final pa = digits(phoneA);
    final pb = digits(phoneB);
    return pa.length >= 8 && pb.length >= 8 && pa == pb;
  }

  static List<T> ordered<T>(Iterable<T> items, int Function(T) id) =>
      items.toList()..sort((a, b) => id(a).compareTo(id(b)));
}
