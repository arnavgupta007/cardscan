import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/auth/auth_provider.dart';
import '../../models/card_category.dart';
import '../../services/category_logic.dart';
import '../../services/local_db.dart';
import '../../features/sync/sync_providers.dart';
import 'category_providers.dart';

class ManageCategoriesScreen extends ConsumerWidget {
  const ManageCategoriesScreen({super.key});

  static const colors = [0xff0b765f, 0xff3157a4, 0xffa45b20, 0xff7556a8, 0xffbf466b];

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Manage categories'), actions: [
      IconButton(onPressed: () => _edit(context, ref), icon: const Icon(Icons.add), tooltip: 'Add category'),
    ]),
    body: ref.watch(categoriesProvider).when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Could not load categories.')),
      data: (items) => ReorderableListView.builder(
        padding: const EdgeInsets.all(12), itemCount: items.length,
        onReorderItem: (from, to) {
          final changed = [...items];
          final item = changed.removeAt(from); changed.insert(to, item);
          ref.read(categoriesProvider.notifier).reorder(changed);
        },
        itemBuilder: (context, index) {
          final category = items[index];
          return FutureBuilder<int>(
            key: ValueKey(category.id), future: LocalDb.instance.categoryCount(category.id),
            builder: (context, count) => ListTile(
              leading: CircleAvatar(backgroundColor: Color(category.colorValue), radius: 12),
              title: Text(category.name), subtitle: Text('${count.data ?? 0} cards'),
              trailing: Wrap(children: [
                IconButton(tooltip: 'Open sheet', icon: const Icon(Icons.open_in_new), onPressed: () => _open(context, ref, category)),
                IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, ref, category)),
                if (!category.isDefault) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, ref, category)),
                const Icon(Icons.drag_handle),
              ]),
            ),
          );
        },
      ),
    ),
  );

  Future<void> _edit(BuildContext context, WidgetRef ref, [CardCategory? category]) async {
    final controller = TextEditingController(text: category?.name ?? '');
    var color = category?.colorValue ?? colors.first;
    String? error;
    final existing = ref.read(categoriesProvider).asData?.value ?? const <CardCategory>[];
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setState) => AlertDialog(
      title: Text(category == null ? 'New category' : 'Edit category'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: controller, maxLength: 40, decoration: InputDecoration(labelText: 'Name', errorText: error)),
        Wrap(spacing: 8, children: [for (final value in colors) IconButton(onPressed: () => setState(() => color = value), icon: Icon(Icons.circle, color: Color(value)))])
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          final message = CategoryLogic.validateName(controller.text, existing, excludingId: category?.id);
          if (message != null) { setState(() => error = message); return; }
          if (category == null) {
            await ref.read(categoriesProvider.notifier).add(controller.text, color);
          } else {
            if (category.id == CardCategory.generalId) {
              final user = ref.read(authProvider).asData?.value;
              if (user != null) {
                final id = await ref.read(sheetsServiceProvider).existingSpreadsheetId(user.email, categoryId: category.id);
                if (id != null) await LocalDb.instance.writeCategorySheet(user.email, category.id, id);
              }
            }
            await ref.read(categoriesProvider.notifier).rename(category, controller.text, color);
          }
          if (ctx.mounted) Navigator.pop(ctx);
        }, child: const Text('Save'))],
    )));
    controller.dispose();
  }

  Future<void> _open(BuildContext context, WidgetRef ref, CardCategory category) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to open this category spreadsheet.')));
      return;
    }
    try {
      final id = await ref.read(sheetsServiceProvider).existingSpreadsheetId(user.email, categoryId: category.id);
      if (id == null) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This category has no spreadsheet yet. It is created when its first card syncs.')));
        return;
      }
      final url = 'https://docs.google.com/spreadsheets/d/$id/edit';
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, CardCategory category) async {
    final count = await LocalDb.instance.categoryCount(category.id);
    if (!context.mounted) return;
    final all = ref.read(categoriesProvider).asData?.value ?? const <CardCategory>[];
    var destination = all.firstWhere((item) => item.id != category.id).id;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setState) => AlertDialog(
      title: Text('Delete ${category.name}?'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(count == 0 ? 'This category is empty.' : 'Move all $count cards to another category before deleting.'),
        if (count > 0) DropdownButton<String>(value: destination, items: [for (final item in all.where((x) => x.id != category.id)) DropdownMenuItem(value: item.id, child: Text(item.name))], onChanged: (id) { if (id != null) setState(() => destination = id); }),
        const SizedBox(height: 8), const Text('Its Google spreadsheet will also be deleted from your Drive.'),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete category'))],
    )));
    if (!context.mounted) return;
    if (confirmed != true) return;
    if (count > 0) await LocalDb.instance.moveCardsToCategory(category.id, destination);
    await ref.read(categoriesProvider.notifier).remove(category.id);
    final user = ref.read(authProvider).asData?.value;
    var pending = false;
    if (user != null) {
      try {
        await ref.read(sheetsServiceProvider).syncPendingOperations(user.email);
      } catch (_) {}
      pending = (await LocalDb.instance.getPendingOperations(user.email)).any(
        (operation) => operation.cardId == 'sheet:${category.id}' || operation.type == 'move',
      );
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        pending
            ? 'Category removed. Card moves and spreadsheet deletion are queued until Google Drive is reachable.'
            : 'Category removed. Its cards were moved and its spreadsheet was deleted from Google Drive.',
      )));
    }
  }
}
