class CardCategory {
  const CardCategory({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.sortOrder,
    required this.createdAt,
    required this.isDefault,
  });

  static const generalId = '00000000-0000-4000-8000-000000000001';

  final String id;
  final String name;
  final int colorValue;
  final int sortOrder;
  final DateTime createdAt;
  final bool isDefault;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'colorValue': colorValue,
    'sortOrder': sortOrder,
    'createdAt': createdAt.toIso8601String(),
    'isDefault': isDefault ? 1 : 0,
  };

  factory CardCategory.fromJson(Map<String, Object?> json) => CardCategory(
    id: json['id'] as String,
    name: json['name'] as String,
    colorValue: json['colorValue'] as int,
    sortOrder: json['sortOrder'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String),
    isDefault: (json['isDefault'] as int? ?? 0) == 1,
  );

  CardCategory copyWith({String? name, int? colorValue, int? sortOrder}) =>
      CardCategory(
        id: id,
        name: name ?? this.name,
        colorValue: colorValue ?? this.colorValue,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
        isDefault: isDefault,
      );
}
