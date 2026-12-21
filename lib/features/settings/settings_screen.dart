import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/local_db.dart';
import '../auth/auth_provider.dart';
import '../sync/sync_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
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
            title: const Text('Delete all local data'),
            subtitle: const Text('This does not delete your Google Sheet.'),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete local data?'),
                  content: const Text(
                    'All cards and pending sync operations on this phone will be removed. Your Google Sheet will not be deleted.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete local data'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await LocalDb.instance.deleteAllLocalData();
                if (context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Local data deleted. Your Google Sheet is unchanged.',
                      ),
                    ),
                  );
              }
            },
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.privacy_tip_outlined),
            title: Text('Privacy'),
            subtitle: Text(
              'Your card data is stored on this device and, when you sign in, in your own Google Drive. CardScan does not run a backend server or store your card data.',
            ),
          ),
        ],
      ),
    );
  }
}

String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';
Future<void> _exportCsv(BuildContext context) async {
  try {
    final cards = await LocalDb.instance.getAll();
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
