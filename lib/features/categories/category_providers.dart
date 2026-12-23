import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/card_category.dart';
import '../../services/local_db.dart';

final categoriesProvider = AsyncNotifierProvider<CategoriesNotifier, List<CardCategory>>(
  CategoriesNotifier.new,
);

class CategoriesNotifier extends AsyncNotifier<List<CardCategory>> {
  @override
  Future<List<CardCategory>> build() => LocalDb.instance.getCategories();

  Future<CardCategory> add(String name, int colorValue) async {
    final category = CardCategory(
      id: const Uuid().v4(),
      name: name.trim(), colorValue: colorValue,
      sortOrder: (state.asData?.value.length ?? 0),
      createdAt: DateTime.now(), isDefault: false,
    );
    await LocalDb.instance.saveCategory(category);
    state = AsyncData(await LocalDb.instance.getCategories());
    return category;
  }

  Future<void> rename(CardCategory category, String name, int colorValue) async {
    await LocalDb.instance.renameCategory(category, name, colorValue);
    state = AsyncData(await LocalDb.instance.getCategories());
  }

  Future<void> reorder(List<CardCategory> categories) async {
    await LocalDb.instance.reorderCategories(categories);
    state = AsyncData(await LocalDb.instance.getCategories());
  }

  Future<void> remove(String id) async {
    await LocalDb.instance.deleteCategory(id);
    state = AsyncData(await LocalDb.instance.getCategories());
  }
}
