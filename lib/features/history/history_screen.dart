import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../../services/local_db.dart';
import '../../models/business_card.dart';
import '../../models/card_category.dart';
import '../categories/category_providers.dart';
import '../auth/auth_provider.dart';
import '../sync/sync_providers.dart';
import 'history_providers.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.initialCategoryId});
  final String? initialCategoryId;
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _search = TextEditingController();
  String _sort = 'Newest';
  String? _categoryFilter;
  final Set<int> _selectedIds = <int>{};
  @override
  void initState() {
    super.initState();
    _categoryFilter = widget.initialCategoryId;
  }
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(savedCardsProvider);
    final categories = ref.watch(categoriesProvider).asData?.value ?? const <CardCategory>[];
    final user = ref.watch(authProvider).asData?.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved cards'),
        actions: [
          if (_selectedIds.isNotEmpty)
            IconButton(tooltip: 'Move selected', icon: const Icon(Icons.drive_file_move_outline), onPressed: () => _moveSelected(context, ref)),
          if (_selectedIds.isNotEmpty)
            IconButton(tooltip: 'Clear selection', icon: const Icon(Icons.close), onPressed: () => setState(_selectedIds.clear)),
          if (user != null)
            IconButton(
              tooltip: 'Open my Google Sheet',
              icon: const Icon(Icons.open_in_new),
              onPressed: () => _openSheet(user.email),
            ),
        ],
      ),
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(savedCardsProvider),
            child: const Text('Could not load cards. Try again'),
          ),
        ),
        data: (items) {
          final query = _search.text.trim().toLowerCase();
          final shown = items
              .where((s) => _categoryFilter == null || s.card.categoryId == _categoryFilter)
              .where(
                (s) => [
                  s.card.name,
                  s.card.designation,
                  s.card.company,
                  s.card.phone,
                  s.card.email,
                  s.card.website,
                  s.card.address,
                  s.card.notes,
                ].any((v) => v.toLowerCase().contains(query)),
              )
              .toList();
          shown.sort(
            (a, b) => switch (_sort) {
              'Name' => a.card.name.toLowerCase().compareTo(
                b.card.name.toLowerCase(),
              ),
              'Company' => a.card.company.toLowerCase().compareTo(
                b.card.company.toLowerCase(),
              ),
              _ => b.card.scannedAt.compareTo(a.card.scannedAt),
            },
          );
          return Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                  ChoiceChip(label: const Text('All'), selected: _categoryFilter == null, onSelected: (_) => setState(() => _categoryFilter = null)),
                  for (final category in categories) Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(avatar: CircleAvatar(radius: 6, backgroundColor: Color(category.colorValue)), label: Text(category.name), selected: _categoryFilter == category.id, onSelected: (_) => setState(() => _categoryFilter = category.id)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'Search all card fields',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownButton<String>(
                    value: _sort,
                    items: const ['Newest', 'Name', 'Company']
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text('Sort: $s'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _sort = v ?? 'Newest'),
                  ),
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const Center(child: Text('No matching cards.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: shown.length,
                        itemBuilder: (context, index) {
                          final saved = shown[index];
                          final card = saved.card;
                          return Dismissible(
                            key: ValueKey('card-${saved.id}'),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) => _confirmDelete(saved),
                            onDismissed: (_) => _delete(saved),
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              color: Theme.of(context).colorScheme.error,
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            child: Card(
                              child: ListTile(
                                onLongPress: () => setState(() => _selectedIds.add(saved.id)),
                                onTap: () {
                                  if (_selectedIds.isNotEmpty) {
                                    setState(() => _selectedIds.contains(saved.id) ? _selectedIds.remove(saved.id) : _selectedIds.add(saved.id));
                                  } else {
                                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CardDetailScreen(saved: saved)));
                                  }
                                },
                                leading: _selectedIds.isNotEmpty
                                    ? Checkbox(value: _selectedIds.contains(saved.id), onChanged: (value) => setState(() => value == true ? _selectedIds.add(saved.id) : _selectedIds.remove(saved.id)))
                                    : const CircleAvatar(child: Icon(Icons.badge_outlined)),
                                title: Text(
                                  card.name.isEmpty
                                      ? (card.company.isEmpty
                                            ? 'Business card'
                                            : card.company)
                                      : card.name,
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text([card.company, card.phone, DateFormat.yMMMd().format(card.scannedAt), _syncLabel(saved)].where((x) => x.isNotEmpty).join(' · ')),
                                    const SizedBox(height: 5),
                                    Builder(builder: (context) {
                                      final category = categories.where((c) => c.id == card.categoryId).firstOrNull;
                                      final color = Color(category?.colorValue ?? 0xff0b765f);
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                                        child: Text(category?.name ?? 'General', style: TextStyle(color: color, fontSize: 11)),
                                      );
                                    }),
                                  ],
                                ),
                                trailing: const Icon(Icons.chevron_right),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _syncLabel(SavedCard s) => s.syncStatus == CardSyncStatus.synced
      ? 'Synced'
      : s.syncStatus == CardSyncStatus.pending
      ? 'Pending'
      : 'Local only';

  Future<void> _moveSelected(BuildContext context, WidgetRef ref) async {
    final categories = ref.read(categoriesProvider).asData?.value ?? const <CardCategory>[];
    if (categories.isEmpty) return;
    final destination = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      title: const Text('Move selected cards to'),
      children: [for (final category in categories)
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, category.id), child: Text(category.name))],
    ));
    if (destination == null) return;
    final cards = await LocalDb.instance.getAll();
    final user = ref.read(authProvider).asData?.value;
    for (final saved in cards.where((item) => _selectedIds.contains(item.id) && item.card.categoryId != destination)) {
      await LocalDb.instance.update(saved.id, saved.card.copyWith(categoryId: destination), syncEmail: user?.email);
    }
    if (user != null) {
      try { await ref.read(sheetsServiceProvider).syncPendingOperations(user.email); } catch (_) {}
    }
    _selectedIds.clear();
    await ref.read(savedCardsProvider.notifier).reload();
  }
  Future<void> _openSheet(String email) async {
    try {
      final url = await ref.read(sheetsServiceProvider).spreadsheetUrl(email, categoryId: _categoryFilter ?? CardCategory.generalId);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!mounted) return;
      final note = ref.read(sheetsServiceProvider).takeNotice(email);
      if (note != null)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(note)));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<bool> _confirmDelete(SavedCard saved) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete this card?'),
          content: Text(
            saved.everSynced
                ? 'Delete from this phone and from your Google Sheet'
                : 'Delete from this phone',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _delete(SavedCard saved) async {
    final queued = await ref.read(savedCardsProvider.notifier).delete(saved);
    if (!mounted) return;
    var text = queued
        ? 'Removed here, will be removed from the sheet when you are online.'
        : 'Card deleted from this phone.';
    if (queued && saved.syncEmail != null) {
      try {
        await ref
            .read(sheetsServiceProvider)
            .syncPendingOperations(saved.syncEmail!);
        final pending = (await LocalDb.instance.getPendingOperations(
          saved.syncEmail!,
        )).any((o) => o.cardId == saved.card.cardId);
        if (!pending) text = 'Card deleted from this phone and Google Sheet.';
      } catch (_) {}
    }
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class CardDetailScreen extends ConsumerWidget {
  const CardDetailScreen({super.key, required this.saved});
  final SavedCard saved;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = saved.card;
    return Scaffold(
      appBar: AppBar(title: Text(c.name.isEmpty ? 'Business card' : c.name)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(c.company, style: Theme.of(context).textTheme.titleLarge),
          Text(DateFormat.yMMMd().add_jm().format(c.scannedAt)),
          const SizedBox(height: 20),
          _action(
            context,
            'Phone',
            c.phone,
            c.phone.isEmpty ? null : Uri(scheme: 'tel', path: c.phone),
          ),
          _action(
            context,
            'Email',
            c.email,
            c.email.isEmpty ? null : Uri(scheme: 'mailto', path: c.email),
          ),
          _action(
            context,
            'Website',
            c.website,
            c.website.isEmpty
                ? null
                : Uri.parse(
                    c.website.startsWith('http')
                        ? c.website
                        : 'https://${c.website}',
                  ),
          ),
          _action(
            context,
            'Address',
            c.address,
            c.address.isEmpty
                ? null
                : Uri.https('www.google.com', '/maps/search/', {
                    'api': '1',
                    'query': c.address,
                  }),
          ),
          _detail('Designation', c.designation),
          _detail('Notes', c.notes),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => EditCardScreen(saved: saved),
              ),
            ),
            icon: const Icon(Icons.edit),
            label: const Text('Edit'),
          ),
          OutlinedButton.icon(
            onPressed: () => _contact(context, c),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Save to phone contacts'),
          ),
          OutlinedButton.icon(
            onPressed: () => _shareVCard(c, ref.read(categoriesProvider).asData?.value ?? const <CardCategory>[]),
            icon: const Icon(Icons.share),
            label: const Text('Share as vCard (.vcf)'),
          ),
          TextButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete this card?'),
                  content: Text(
                    saved.everSynced
                        ? 'Delete from this phone and from your Google Sheet'
                        : 'Delete from this phone',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                final queued = await ref
                    .read(savedCardsProvider.notifier)
                    .delete(saved);
                var message = queued
                    ? 'Removed here, will be removed from the sheet when you are online.'
                    : 'Card deleted from this phone.';
                if (queued && saved.syncEmail != null) {
                  try {
                    await ref
                        .read(sheetsServiceProvider)
                        .syncPendingOperations(saved.syncEmail!);
                    final left = (await LocalDb.instance.getPendingOperations(
                      saved.syncEmail!,
                    )).any((o) => o.cardId == saved.card.cardId);
                    if (!left)
                      message =
                          'Card deleted from this phone and Google Sheet.';
                  } catch (_) {}
                }
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(message)));
                }
              }
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _action(BuildContext context, String label, String value, Uri? uri) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(value.isEmpty ? '—' : value),
        enabled: uri != null,
        onTap: uri == null
            ? null
            : () async {
                if (!await launchUrl(
                      uri,
                      mode: uri.scheme == 'https'
                          ? LaunchMode.externalApplication
                          : LaunchMode.platformDefault,
                    ) &&
                    context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('No app could open $label.')),
                  );
              },
      );
  Widget _detail(String label, String value) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value.isEmpty ? '—' : value),
  );
}

class EditCardScreen extends ConsumerStatefulWidget {
  const EditCardScreen({super.key, required this.saved});
  final SavedCard saved;
  @override
  ConsumerState<EditCardScreen> createState() => _EditCardScreenState();
}

class _EditCardScreenState extends ConsumerState<EditCardScreen> {
  late final Map<String, TextEditingController> fields;
  late String categoryId;
  @override
  void initState() {
    super.initState();
    final c = widget.saved.card;
    categoryId = c.categoryId;
    fields = {
      'name': TextEditingController(text: c.name),
      'designation': TextEditingController(text: c.designation),
      'company': TextEditingController(text: c.company),
      'phone': TextEditingController(text: c.phone),
      'email': TextEditingController(text: c.email),
      'website': TextEditingController(text: c.website),
      'address': TextEditingController(text: c.address),
      'notes': TextEditingController(text: c.notes),
    };
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).asData?.value ?? const <CardCategory>[];
    return Scaffold(
    appBar: AppBar(title: const Text('Edit card')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          initialValue: categories.any((item) => item.id == categoryId) ? categoryId : CardCategory.generalId,
          decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
          items: [for (final category in categories) DropdownMenuItem(value: category.id, child: Text(category.name))],
          onChanged: (value) { if (value != null) categoryId = value; },
        ),
        const SizedBox(height: 14),
        for (final e in fields.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: e.value,
              maxLines: e.key == 'address' || e.key == 'notes' ? 3 : 1,
              keyboardType: e.key == 'phone'
                  ? TextInputType.phone
                  : e.key == 'email'
                  ? TextInputType.emailAddress
                  : e.key == 'website'
                  ? TextInputType.url
                  : TextInputType.text,
              decoration: InputDecoration(
                labelText: e.key[0].toUpperCase() + e.key.substring(1),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
        FilledButton(
          onPressed: () async {
            final old = widget.saved.card;
            final card = old.copyWith(
              name: fields['name']!.text.trim(),
              designation: fields['designation']!.text.trim(),
              company: fields['company']!.text.trim(),
              phone: fields['phone']!.text.trim(),
              email: fields['email']!.text.trim(),
              website: fields['website']!.text.trim(),
              address: fields['address']!.text.trim(),
              notes: fields['notes']!.text.trim(),
              categoryId: categoryId,
            );
            final user = ref.read(authProvider).asData?.value;
            await LocalDb.instance.update(
              widget.saved.id,
              card,
              syncEmail: user?.email,
            );
            if (user != null && widget.saved.everSynced) {
              try {
                await ref
                    .read(sheetsServiceProvider)
                    .syncPendingOperations(user.email);
              } catch (_) {}
            }
            await ref.read(savedCardsProvider.notifier).reload();
            if (context.mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    widget.saved.everSynced
                        ? 'Card updated. Sheet sync will retry if needed.'
                        : 'Card updated on this phone.',
                  ),
                ),
              );
  }
          },
          child: const Text('Save changes'),
        ),
      ],
    ),
  );
  }
}

Future<void> _contact(BuildContext context, BusinessCard c) async {
  try {
    final permission = await FlutterContacts.permissions.request(
      PermissionType.readWrite,
    );
    if (permission != PermissionStatus.granted) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contacts permission was not granted.')),
        );
      return;
    }
    final parts = c.name.trim().split(RegExp(r'\s+'));
    await FlutterContacts.create(
      Contact(
        name: Name(
          first: parts.isEmpty ? '' : parts.first,
          last: parts.length > 1 ? parts.skip(1).join(' ') : '',
        ),
        phones: c.phone.isEmpty ? [] : [Phone(number: c.phone)],
        emails: c.email.isEmpty ? [] : [Email(address: c.email)],
        organizations: c.company.isEmpty
            ? []
            : [Organization(name: c.company, jobTitle: c.designation)],
        addresses: c.address.isEmpty ? [] : [Address(street: c.address)],
        websites: c.website.isEmpty ? [] : [Website(url: c.website)],
        notes: c.notes.isEmpty ? [] : [Note(note: c.notes)],
      ),
    );
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contact saved to your phone.')),
      );
  } catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save contact: $e')));
  }
}

String _v(String s) => s
    .replaceAll('\\', '\\\\')
    .replaceAll('\r\n', '\\n')
    .replaceAll('\n', '\\n')
    .replaceAll(',', '\\,')
    .replaceAll(';', '\\;');
Future<void> _shareVCard(BusinessCard c, List<CardCategory> categories) async {
  final categoryName = categories.where((item) => item.id == c.categoryId).firstOrNull?.name ?? 'General';
  final data = [
    'BEGIN:VCARD',
    'VERSION:3.0',
    'FN:${_v(c.name)}',
    'N:${_v(c.name)};;;;',
    if (c.company.isNotEmpty) 'ORG:${_v(c.company)}',
    'CATEGORIES:${_v(categoryName)}',
    if (c.designation.isNotEmpty) 'TITLE:${_v(c.designation)}',
    if (c.phone.isNotEmpty) 'TEL;TYPE=CELL:${_v(c.phone)}',
    if (c.email.isNotEmpty) 'EMAIL:${_v(c.email)}',
    if (c.website.isNotEmpty) 'URL:${_v(c.website)}',
    if (c.address.isNotEmpty) 'ADR;TYPE=WORK:;;${_v(c.address)};;;;',
    if (c.notes.isNotEmpty) 'NOTE:${_v(c.notes)}',
    'END:VCARD',
  ].join('\r\n');
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/cardscan_contact.vcf');
  await file.writeAsString(data);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path)], title: 'Business card'),
  );
}
