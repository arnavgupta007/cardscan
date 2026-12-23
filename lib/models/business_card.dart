import 'package:uuid/uuid.dart';
import 'card_category.dart';

/// A business card and the fields saved to the user's spreadsheet.
class BusinessCard {
  BusinessCard({
    String? cardId,
    this.categoryId = CardCategory.generalId,
    this.name = '',
    this.designation = '',
    this.company = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.notes = '',
    required this.scannedAt,
  }) : cardId = cardId ?? const Uuid().v4();

  final String cardId;
  final String categoryId;
  final String name;
  final String designation;
  final String company;
  final String phone;
  final String email;
  final String website;
  final String address;
  final String notes;
  final DateTime scannedAt;

  Map<String, dynamic> toJson() => {
    'cardId': cardId,
    'categoryId': categoryId,
    'name': name,
    'designation': designation,
    'company': company,
    'phone': phone,
    'email': email,
    'website': website,
    'address': address,
    'notes': notes,
    'scannedAt': scannedAt.toIso8601String(),
  };

  factory BusinessCard.fromJson(Map<String, dynamic> json) {
    return BusinessCard(
      cardId: json['cardId'] as String?,
      categoryId: json['categoryId'] as String? ?? CardCategory.generalId,
      name: json['name'] as String? ?? '',
      designation: json['designation'] as String? ?? '',
      company: json['company'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      website: json['website'] as String? ?? '',
      address: json['address'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      scannedAt: DateTime.parse(json['scannedAt'] as String),
    );
  }

  BusinessCard copyWith({
    String? cardId,
    String? categoryId,
    String? name,
    String? designation,
    String? company,
    String? phone,
    String? email,
    String? website,
    String? address,
    String? notes,
    DateTime? scannedAt,
  }) {
    return BusinessCard(
      cardId: cardId ?? this.cardId,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      designation: designation ?? this.designation,
      company: company ?? this.company,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      scannedAt: scannedAt ?? this.scannedAt,
    );
  }

  /// Returns cells in sheet order: eight contact fields, date, stable ID.
  List<String> toSheetRow() => [
    name,
    designation,
    company,
    phone,
    email,
    website,
    address,
    notes,
    scannedAt.toIso8601String(),
    cardId,
  ];
}
