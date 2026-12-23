import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/local_db.dart';
import '../auth/auth_provider.dart';
import '../sync/sync_providers.dart';
import '../privacy/privacy_screen.dart';
import 'preprocessing_provider.dart';
import '../categories/manage_categories_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    final preprocessing = ref.watch(ocrPreprocessingProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(user?.name ?? 'Not signed in'),
            subtitle: Text(user?.email ?? 'Local device storage only'),
          ),
          if (kDebugMode)
            SwitchListTile(
              secondary: const Icon(Icons.tune),
              title: const Text('Pre-process photos before OCR'),
              subtitle: const Text(
                'Debug comparison setting; turn off to compare with the original image.',
              ),
              value: preprocessing.asData?.value ?? true,
              onChanged: (value) =>
                  ref.read(ocrPreprocessingProvider.notifier).setEnabled(value),
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Delete stored photos'),
            subtitle: const Text('Keeps saved card text and details.'),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete stored card photos?'),
                  content: const Text(
                    'This removes the saved photos from this phone. Card text and details stay in history.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete photos'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                final count = await LocalDb.instance.deleteStoredPhotos();
                if (context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '$count stored photo(s) deleted. Card details were kept.',
                      ),
                    ),
                  );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: const Text('Manage categories'),
            subtitle: const Text('Create, rename, reorder and remove categories.'),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ManageCategoriesScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
            ),
          ),
          if (user != null)
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () => ref.read(authProvider.notifier).signOut(),
            ),
          if (user != null)
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: const Text('Open my Google Sheet'),
              onTap: () async {
                try {
                  final url = await ref
                      .read(sheetsServiceProvider)
                      .spreadsheetUrl(user.email);
                  await launchUrl(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                  );
                } catch (e) {
                  if (context.mounted)
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('$e')));
                }
              },
            ),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Export all as CSV'),
            onTap: () => _exportCsv(context),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_forever_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            title: const Text('Delete my data'),
            subtitle: const Text(
              'Remove local data, sign out, and get Google deletion instructions.',
            ),
            onTap: () => _showDeleteMyData(context, ref, user != null),
          ),
        ],
      ),
    );
  }
}

Future<void> _showDeleteMyData(
  BuildContext context,
  WidgetRef ref,
  bool signedIn,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete my data'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Deleting local data removes cards, pending operations and photos from this phone, but it does not delete your Google Sheet. To remove the cloud copy, open Google Drive and delete “CardScan - My Business Cards”. To revoke CardScan access, open Google Account → Security → Your connections to third-party apps and services → CardScan → Delete all connections you have with CardScan.',
            ),
            const SizedBox(height: 12),
            if (signedIn)
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await ref.read(authProvider.notifier).signOut();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse('https://myaccount.google.com/connections'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.manage_accounts_outlined),
              label: const Text('Google access settings'),
            ),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse('https://drive.google.com/drive/my-drive'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.cloud_outlined),
              label: const Text('Open Google Drive'),
            ),
            FilledButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final sure = await showDialog<bool>(
                  context: context,
                  builder: (confirm) => AlertDialog(
                    title: const Text('Delete local data?'),
                    content: const Text(
                      'Cards, photos and pending sheet operations will be removed from this phone. The Google Sheet stays in Drive.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(confirm, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(confirm, true),
                        child: const Text('Delete local data'),
                      ),
                    ],
                  ),
                );
                if (sure == true) {
                  await LocalDb.instance.deleteAllLocalData();
                  if (context.mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Local cards and photos deleted. Delete the spreadsheet separately in Google Drive if desired.',
                        ),
                      ),
                    );
                }
              },
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('Delete local data'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';
Future<void> _exportCsv(BuildContext context) async {
  try {
    final db = LocalDb.instance;
    final categories = await db.getCategories();
    var selected = 'all';
    if (context.mounted) {
      selected = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
        title: const Text('Export CSV'),
        children: [SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'all'), child: const Text('All categories')),
          for (final category in categories) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, category.id), child: Text(category.name))],
      )) ?? 'cancel';
    }
    if (selected == 'cancel') return;
    final cards = (await db.getAll()).where((saved) => selected == 'all' || saved.card.categoryId == selected).toList();
    const headers = [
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
      'Category',
    ];
    final lines = <String>[headers.map(_csvCell).join(',')];
    for (final s in cards) {
      final c = s.card;
      lines.add(
        [
          c.name,
          c.designation,
          c.company,
          c.phone,
          c.email,
          c.website,
          c.address,
          c.notes,
          c.scannedAt.toIso8601String(),
          c.cardId,
          categories.where((item) => item.id == c.categoryId).firstOrNull?.name ?? 'General',
        ].map(_csvCell).join(','),
      );
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/cardscan_export.csv');
    await file.writeAsString('\uFEFF${lines.join('\r\n')}');
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], title: 'CardScan contacts CSV'),
    );
  } catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV export failed: $e')));
  }
}
